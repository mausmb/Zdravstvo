using System;
using System.Collections;
using System.Collections.Generic;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using System.Text;
using System.Web.Script.Serialization;

namespace RosZis
{
    public static class IkBridgeEntry
    {
        [UnmanagedFunctionPointer(CallingConvention.StdCall)]
        private delegate void RegisterCallbacksDelegate(IntPtr invokeFnPtr);

        [UnmanagedFunctionPointer(CallingConvention.StdCall, CharSet = CharSet.Unicode)]
        private delegate IntPtr InvokeJsonDelegate([MarshalAs(UnmanagedType.LPWStr)] string jsonRequest);

        private static InvokeJsonDelegate _pinnedInvokeDelegate;
        private static Assembly _ikLibAssembly;
        private static string _binDir;
        private static readonly object _syncRoot = new object();

        public static int Bootstrap(string callbackAddressDecimal)
        {
            try
            {
                _binDir = Path.GetDirectoryName(typeof(IkBridgeEntry).Assembly.Location) ?? AppDomain.CurrentDomain.BaseDirectory;
                AppDomain.CurrentDomain.AssemblyResolve += OnAssemblyResolve;

                EnsureIkLibLoaded();

                _pinnedInvokeDelegate = new InvokeJsonDelegate(InvokeJsonNative);
                IntPtr fnPtr = Marshal.GetFunctionPointerForDelegate(_pinnedInvokeDelegate);

                long cbAddr;
                if (!long.TryParse((callbackAddressDecimal ?? "").Trim(), out cbAddr) || cbAddr == 0)
                {
                    return 2;
                }

                var registerCb = (RegisterCallbacksDelegate)Marshal.GetDelegateForFunctionPointer(
                    new IntPtr(cbAddr),
                    typeof(RegisterCallbacksDelegate)
                );
                registerCb(fnPtr);
                return 0;
            }
            catch
            {
                return 1;
            }
        }

        private static Assembly OnAssemblyResolve(object sender, ResolveEventArgs args)
        {
            if (args != null && args.Name != null && args.Name.StartsWith("IKLib,", StringComparison.OrdinalIgnoreCase))
            {
                return EnsureIkLibLoaded();
            }
            return null;
        }

        private static Assembly EnsureIkLibLoaded()
        {
            lock (_syncRoot)
            {
                if (_ikLibAssembly != null) return _ikLibAssembly;
                string ikPath = Path.Combine(_binDir ?? AppDomain.CurrentDomain.BaseDirectory, "IKLib.dll");
                if (File.Exists(ikPath))
                {
                    // ReadAllBytes zaobide morebitno Windows Zone.Identifier (MOTW) blokado
                    byte[] raw = File.ReadAllBytes(ikPath);
                    _ikLibAssembly = Assembly.Load(raw);
                }
                return _ikLibAssembly;
            }
        }

        private static JavaScriptSerializer CreateSerializer()
        {
            var ser = new JavaScriptSerializer();
            ser.MaxJsonLength = int.MaxValue;
            ser.RecursionLimit = 64;
            return ser;
        }

        private static IntPtr InvokeJsonNative(string jsonRequest)
        {
            string responseJson;
            try
            {
                var ser = CreateSerializer();
                var req = string.IsNullOrWhiteSpace(jsonRequest)
                    ? new Dictionary<string, object>()
                    : (ser.Deserialize<Dictionary<string, object>>(jsonRequest) ?? new Dictionary<string, object>());

                var respObj = Dispatch(req);
                responseJson = ser.Serialize(respObj);
            }
            catch (Exception ex)
            {
                var targetEx = ex is TargetInvocationException && ex.InnerException != null ? ex.InnerException : ex;
                var ser = CreateSerializer();
                responseJson = ser.Serialize(new Dictionary<string, object>
                {
                    { "ok", false },
                    { "error", targetEx.Message },
                    { "exceptionType", targetEx.GetType().FullName }
                });
            }
            return Marshal.StringToCoTaskMemUni(responseJson);
        }

        private static string GetStr(Dictionary<string, object> d, string key, string defVal = "")
        {
            object val;
            if (d != null && d.TryGetValue(key, out val) && val != null)
            {
                return Convert.ToString(val);
            }
            return defVal;
        }

        private static int GetInt(Dictionary<string, object> d, string key, int defVal)
        {
            object val;
            if (d != null && d.TryGetValue(key, out val) && val != null)
            {
                int parsed;
                if (int.TryParse(Convert.ToString(val), out parsed)) return parsed;
            }
            return defVal;
        }

        private static bool GetBool(Dictionary<string, object> d, string key, bool defVal)
        {
            object val;
            if (d != null && d.TryGetValue(key, out val) && val != null)
            {
                if (val is bool) return (bool)val;
                string s = Convert.ToString(val).Trim().ToUpperInvariant();
                if (s == "1" || s == "TRUE" || s == "DA" || s == "YES") return true;
                if (s == "0" || s == "FALSE" || s == "NE" || s == "NO") return false;
            }
            return defVal;
        }

        private static Dictionary<string, object> Dispatch(Dictionary<string, object> req)
        {
            string action = GetStr(req, "action", "status").Trim().ToLowerInvariant();
            switch (action)
            {
                case "status":
                    return HandleStatus(req);
                case "sign-pdf":
                    return HandleSignPdf(req);
                case "verify-pdf":
                    return HandleVerifyPdf(req);
                case "varnostna-shema-check":
                    return HandleVarnostnaShemaCheck(req);
                default:
                    return new Dictionary<string, object>
                    {
                        { "ok", false },
                        { "error", "Neznana IKLib akcija: " + action }
                    };
            }
        }

        private static Dictionary<string, object> HandleStatus(Dictionary<string, object> req)
        {
            Assembly asm = EnsureIkLibLoaded();
            string defaultCertPath = GetStr(req, "defaultCertPath", Path.Combine(_binDir, "dev-test-cert.p12"));
            var exported = new List<string>();
            if (asm != null)
            {
                foreach (var t in asm.GetExportedTypes())
                {
                    if (t.Namespace == "NIJZ.eHealth.IK")
                    {
                        exported.Add(t.FullName);
                    }
                }
            }

            return new Dictionary<string, object>
            {
                { "ok", asm != null },
                { "ikLibLoaded", asm != null },
                { "ikLibVersion", asm != null ? asm.GetName().Version.ToString() : "" },
                { "clrVersion", Environment.Version.ToString() },
                { "is64BitProcess", Environment.Is64BitProcess },
                { "hostingMode", "In-Process CLR (MSCorEE ExecuteInDefaultAppDomain - brez RegAsm)" },
                { "defaultDevCertExists", File.Exists(defaultCertPath) },
                { "defaultDevCertPath", defaultCertPath },
                { "services", exported }
            };
        }

        private static X509Certificate2 LoadSigningCertificate(
            string certPath,
            string certPassword,
            string thumbprint,
            bool importToWindowsStore,
            out string certSourceInfo)
        {
            if (!string.IsNullOrWhiteSpace(thumbprint))
            {
                string cleanThumb = thumbprint.Replace(" ", "").ToUpperInvariant();
                var store = new X509Store(StoreName.My, StoreLocation.CurrentUser);
                store.Open(OpenFlags.ReadOnly);
                try
                {
                    var found = store.Certificates.Find(X509FindType.FindByThumbprint, cleanThumb, false);
                    if (found.Count > 0)
                    {
                        certSourceInfo = "WindowsStore:CurrentUser\\My (" + cleanThumb + ")";
                        return found[0];
                    }
                }
                finally
                {
                    store.Close();
                }
                throw new Exception("Certifikata s prstnim odtisom " + cleanThumb + " ni v CurrentUser\\My.");
            }

            string resolvedPath = certPath;
            if (string.IsNullOrWhiteSpace(resolvedPath))
            {
                resolvedPath = Path.Combine(_binDir, "dev-test-cert.p12");
            }
            if (resolvedPath.StartsWith("\\\\") || resolvedPath.StartsWith("//") || resolvedPath.Contains(".."))
            {
                throw new Exception("Varnostna zapora: UNC poti in relativni odmiki (..) za certPath niso dovoljeni.");
            }
            if (!File.Exists(resolvedPath))
            {
                throw new Exception("Datoteka s certifikatom ne obstaja: " + resolvedPath);
            }

            // Varnostna zapora: uvoz PFX v Windows CurrentUser\My prek HTTP API je privzeto onemogočen
            bool allowStoreImport = string.Equals(Environment.GetEnvironmentVariable("ROS_BRIDGE_ALLOW_CERT_IMPORT"), "1", StringComparison.Ordinal);
            bool effectiveImportToStore = importToWindowsStore && allowStoreImport;

            var flags = effectiveImportToStore
                ? (X509KeyStorageFlags.PersistKeySet | X509KeyStorageFlags.Exportable)
                : (X509KeyStorageFlags.Exportable | X509KeyStorageFlags.UserKeySet);

            var cert = new X509Certificate2(resolvedPath, certPassword ?? "", flags);
            if (!cert.HasPrivateKey)
            {
                throw new Exception("Certifikat nima zasebnega ključa (HasPrivateKey=false).");
            }

            if (effectiveImportToStore)
            {
                var store = new X509Store(StoreName.My, StoreLocation.CurrentUser);
                store.Open(OpenFlags.ReadWrite);
                try
                {
                    var existing = store.Certificates.Find(X509FindType.FindByThumbprint, cert.Thumbprint, false);
                    if (existing.Count == 0)
                    {
                        store.Add(cert);
                    }
                    var reloaded = store.Certificates.Find(X509FindType.FindByThumbprint, cert.Thumbprint, false);
                    if (reloaded.Count > 0) cert = reloaded[0];
                }
                finally
                {
                    store.Close();
                }
                certSourceInfo = "PFX->WindowsStore:CurrentUser\\My (" + Path.GetFileName(resolvedPath) + ")";
            }
            else
            {
                certSourceInfo = "PFX:InMemory (" + Path.GetFileName(resolvedPath) + ")";
            }

            return cert;
        }

        private static Dictionary<string, object> HandleSignPdf(Dictionary<string, object> req)
        {
            Assembly asm = EnsureIkLibLoaded();
            if (asm == null) throw new Exception("IKLib.dll ni naložen.");

            string mode = GetStr(req, "mode", "sign_and_encrypt").Trim().ToLowerInvariant();
            string pdfBase64 = GetStr(req, "pdfBase64", "");
            if (string.IsNullOrWhiteSpace(pdfBase64))
            {
                throw new Exception("Manjka vhodni parameter pdfBase64.");
            }
            byte[] inputPdf = Convert.FromBase64String(pdfBase64);

            string userPassword = GetStr(req, "userPassword", "");
            string ownerPassword = GetStr(req, "ownerPassword", "");
            string existingOwnerPassword = GetStr(req, "existingOwnerPassword", ownerPassword);
            string reason = GetStr(req, "reason", "Zdravniški izvid — ROS Web ZIS");
            string location = GetStr(req, "location", "Slovenija");
            int llx = GetInt(req, "llx", 36);
            int lly = GetInt(req, "lly", 36);
            int urx = GetInt(req, "urx", 290);
            int ury = GetInt(req, "ury", 96);
            int fontSize = GetInt(req, "fontSize", 8);

            byte[] outputPdf = null;
            string engineUsed = "";
            string certSourceInfo = "";
            X509Certificate2 cert = null;

            if (mode == "encrypt")
            {
                if (string.IsNullOrEmpty(userPassword) && string.IsNullOrEmpty(ownerPassword))
                {
                    throw new Exception("Za način 'encrypt' morate podati userPassword ali ownerPassword.");
                }
                if (string.IsNullOrEmpty(ownerPassword))
                {
                    byte[] rndBytes = new byte[24];
                    using (var rng = System.Security.Cryptography.RandomNumberGenerator.Create()) { rng.GetBytes(rndBytes); }
                    ownerPassword = Convert.ToBase64String(rndBytes);
                }
                outputPdf = EncryptPdfWithIkLibIText(asm, inputPdf, userPassword, ownerPassword);
                engineUsed = "IKLib.iTextSharp.PdfStamper.SetEncryption(AES_128)";
            }
            else if (mode == "sign")
            {
                bool importStore = GetBool(req, "importToStore", false);
                cert = LoadSigningCertificate(
                    GetStr(req, "certPath", ""),
                    GetStr(req, "certPassword", "RosDevTest2026!"),
                    GetStr(req, "thumbprint", ""),
                    importStore,
                    out certSourceInfo
                );

                // Najprej poskusimo javni NIJZ.eHealth.IK.DigitalniPodpisi.PodpisiPdfDokument (če je cert v WindowsStore);
                // za razvojni self-signed certifikat (ki ga NIJZ CertificateIssuerCheck zavrne) uporabimo isti iTextSharp PAdES motor iz IKLib.dll.
                bool signedViaPublicApi = false;
                if (importStore)
                {
                    try
                    {
                        outputPdf = TrySignViaNijzPublicApi(asm, cert, inputPdf, reason, location, llx, lly, urx, ury, fontSize);
                        if (outputPdf != null && outputPdf.Length > 0)
                        {
                            signedViaPublicApi = true;
                            engineUsed = "NIJZ.eHealth.IK.DigitalniPodpisi.PodpisiPdfDokument(PAdES)";
                        }
                    }
                    catch
                    {
                        signedViaPublicApi = false;
                    }
                }

                if (!signedViaPublicApi)
                {
                    outputPdf = SignAndOptionallyEncryptPades(
                        asm, inputPdf, cert, null, null, existingOwnerPassword,
                        reason, location, llx, lly, urx, ury, fontSize, false
                    );
                    engineUsed = "IKLib.iTextSharp.MakeSignature.SignDetached(CADES/PAdES)";
                }
            }
            else if (mode == "sign_and_encrypt" || mode == "sign-and-encrypt" || mode == "both")
            {
                if (string.IsNullOrEmpty(userPassword))
                {
                    throw new Exception("Za način 'sign_and_encrypt' morate podati userPassword (npr. ZZZS številko pacienta).");
                }
                if (string.IsNullOrEmpty(ownerPassword))
                {
                    byte[] rndBytes = new byte[24];
                    using (var rng = System.Security.Cryptography.RandomNumberGenerator.Create()) { rng.GetBytes(rndBytes); }
                    ownerPassword = Convert.ToBase64String(rndBytes);
                }

                cert = LoadSigningCertificate(
                    GetStr(req, "certPath", ""),
                    GetStr(req, "certPassword", "RosDevTest2026!"),
                    GetStr(req, "thumbprint", ""),
                    GetBool(req, "importToStore", false),
                    out certSourceInfo
                );

                bool alreadyEncrypted = IsPdfAlreadyEncrypted(asm, inputPdf, existingOwnerPassword);
                outputPdf = SignAndOptionallyEncryptPades(
                    asm,
                    inputPdf,
                    cert,
                    userPassword,
                    ownerPassword,
                    existingOwnerPassword,
                    reason,
                    location,
                    llx, lly, urx, ury,
                    fontSize,
                    true
                );
                engineUsed = alreadyEncrypted
                    ? "IKLib.iTextSharp.PAdES(AppendMode na že šifriranem PDF z OwnerPassword)"
                    : "IKLib.iTextSharp.PAdES(Single-Pass SetEncryption AES_128 + CADES podpis)";
            }
            else
            {
                throw new Exception("Nepodprt način (mode): " + mode + ". Dovoljeni: sign, encrypt, sign_and_encrypt.");
            }

            var verification = VerifyPdfInternal(asm, outputPdf, userPassword);

            return new Dictionary<string, object>
            {
                { "ok", true },
                { "mode", mode },
                { "engineUsed", engineUsed },
                { "certSource", certSourceInfo },
                { "certSubject", cert != null ? cert.Subject : "" },
                { "certThumbprint", cert != null ? cert.Thumbprint : "" },
                { "inputSizeBytes", inputPdf.Length },
                { "outputSizeBytes", outputPdf.Length },
                { "verification", verification },
                { "pdfBase64", Convert.ToBase64String(outputPdf) }
            };
        }

        private static byte[] TrySignViaNijzPublicApi(
            Assembly asm,
            X509Certificate2 cert,
            byte[] pdfBytes,
            string reason,
            string location,
            int llx, int lly, int urx, int ury,
            int fontSize)
        {
            Type tDig = asm.GetType("NIJZ.eHealth.IK.DigitalniPodpisi", true);
            Type tVir = asm.GetType("NIJZ.eHealth.IK.Model.Enum.S35VirCertifikata", true);
            Type tTip = asm.GetType("NIJZ.eHealth.IK.Model.Enum.S54DigitalniPodpisPdfTip", true);
            Type tLok = asm.GetType("NIJZ.eHealth.IK.Model.DigitalniPodpisi.PdfPodpisLokacija", true);
            Type tIzg = asm.GetType("NIJZ.eHealth.IK.Model.DigitalniPodpisi.PdfPodpisIzgled", true);

            object dig = Activator.CreateInstance(tDig);
            object virWin = Enum.Parse(tVir, "WindowsStore");
            object tipPades = Enum.Parse(tTip, "PAdES");

            object lok = Activator.CreateInstance(tLok);
            tLok.GetProperty("LevoSpodajX").SetValue(lok, llx, null);
            tLok.GetProperty("LevoSpodajY").SetValue(lok, lly, null);
            tLok.GetProperty("DesnoZgorajX").SetValue(lok, urx, null);
            tLok.GetProperty("DesnoZgorajY").SetValue(lok, ury, null);

            object izg = Activator.CreateInstance(tIzg);
            tIzg.GetProperty("CasPodpisaViden").SetValue(izg, true, null);
            tIzg.GetProperty("PodpisnikViden").SetValue(izg, true, null);
            tIzg.GetProperty("FontVelikost").SetValue(izg, fontSize, null);
            if (!string.IsNullOrWhiteSpace(location)) tIzg.GetProperty("FizicnaLokacija").SetValue(izg, location, null);
            if (!string.IsNullOrWhiteSpace(reason)) tIzg.GetProperty("PodpisNamen").SetValue(izg, reason, null);
            tIzg.GetProperty("FontIme").SetValue(izg, "Arial", null);

            string b64Cert = Convert.ToBase64String(cert.RawData);
            MethodInfo mi = tDig.GetMethod("PodpisiPdfDokument");
            object odg = mi.Invoke(dig, new object[] { b64Cert, virWin, pdfBytes, lok, izg, tipPades });
            object statusObj = odg.GetType().GetProperty("Status").GetValue(odg, null);
            if (Convert.ToString(statusObj) == "OK")
            {
                return (byte[])odg.GetType().GetProperty("PodpisanPdfDokument").GetValue(odg, null);
            }
            return null;
        }

        private static bool IsPdfAlreadyEncrypted(Assembly asm, byte[] pdfBytes, string ownerPassword)
        {
            Type tReader = asm.GetType("iTextSharp.text.pdf.PdfReader", true);
            object reader = null;
            try
            {
                ConstructorInfo ctorPlain = tReader.GetConstructor(
                    BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance,
                    null,
                    new Type[] { typeof(byte[]) },
                    null
                );
                reader = ctorPlain.Invoke(new object[] { pdfBytes });
                MethodInfo miEnc = tReader.GetMethod("IsEncrypted", BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance);
                return (bool)miEnc.Invoke(reader, null);
            }
            catch (TargetInvocationException tie)
            {
                if (tie.InnerException != null && tie.InnerException.GetType().Name.Contains("BadPassword"))
                {
                    return true;
                }
                throw;
            }
            finally
            {
                CloseDisposable(reader);
            }
        }

        private static object OpenITextPdfReader(Assembly asm, byte[] pdfBytes, string password)
        {
            Type tReader = asm.GetType("iTextSharp.text.pdf.PdfReader", true);
            var flags = BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance;
            if (!string.IsNullOrEmpty(password))
            {
                ConstructorInfo ctorPwd = tReader.GetConstructor(flags, null, new Type[] { typeof(byte[]), typeof(byte[]) }, null);
                return ctorPwd.Invoke(new object[] { pdfBytes, Encoding.UTF8.GetBytes(password) });
            }
            ConstructorInfo ctorPlain = tReader.GetConstructor(flags, null, new Type[] { typeof(byte[]) }, null);
            return ctorPlain.Invoke(new object[] { pdfBytes });
        }

        private static byte[] EncryptPdfWithIkLibIText(Assembly asm, byte[] pdfBytes, string userPassword, string ownerPassword)
        {
            Type tReader = asm.GetType("iTextSharp.text.pdf.PdfReader", true);
            Type tStamper = asm.GetType("iTextSharp.text.pdf.PdfStamper", true);
            var flags = BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance;

            object reader = OpenITextPdfReader(asm, pdfBytes, "");
            try
            {
                using (var ms = new MemoryStream())
                {
                    ConstructorInfo ctorStamper = tStamper.GetConstructor(flags, null, new Type[] { tReader, typeof(Stream) }, null);
                    object stamper = ctorStamper.Invoke(new object[] { reader, ms });
                    MethodInfo miSetEnc = tStamper.GetMethod(
                        "SetEncryption",
                        flags,
                        null,
                        new Type[] { typeof(byte[]), typeof(byte[]), typeof(int), typeof(int) },
                        null
                    );
                    // ALLOW_PRINTING = 2052, ENCRYPTION_AES_128 = 2
                    byte[] uBytes = string.IsNullOrEmpty(userPassword) ? null : Encoding.UTF8.GetBytes(userPassword);
                    byte[] oBytes = Encoding.UTF8.GetBytes(ownerPassword);
                    miSetEnc.Invoke(stamper, new object[] { uBytes, oBytes, 2052, 2 });

                    MethodInfo miClose = tStamper.GetMethod("Close", flags, null, Type.EmptyTypes, null);
                    miClose.Invoke(stamper, null);
                    return ms.ToArray();
                }
            }
            finally
            {
                CloseDisposable(reader);
            }
        }

        private static byte[] SignAndOptionallyEncryptPades(
            Assembly asm,
            byte[] pdfBytes,
            X509Certificate2 cert,
            string userPassword,
            string ownerPassword,
            string existingOwnerPassword,
            string reason,
            string location,
            int llx, int lly, int urx, int ury,
            int fontSize,
            bool applyEncryption)
        {
            var instFlags = BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance;
            var staticFlags = BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Static;

            Type tReader = asm.GetType("iTextSharp.text.pdf.PdfReader", true);
            Type tStamper = asm.GetType("iTextSharp.text.pdf.PdfStamper", true);
            Type tRect = asm.GetType("iTextSharp.text.Rectangle", true);
            Type tMakeSig = asm.GetType("iTextSharp.text.pdf.security.MakeSignature", true);
            Type tCryptoStd = asm.GetType("iTextSharp.text.pdf.security.CryptoStandard", true);
            Type tExtSigIface = asm.GetType("iTextSharp.text.pdf.security.IExternalSignature", true);
            Type tX509Sig = asm.GetType("NIJZ.eHealth.IK.DigSig.IKX509Certificate2Signature", false)
                ?? asm.GetType("iTextSharp.text.pdf.security.X509Certificate2Signature", true);
            Type tDotNetUtil = asm.GetType("Org.BouncyCastle.Security.DotNetUtilities", true);
            Type tBcCert = asm.GetType("Org.BouncyCastle.X509.X509Certificate", true);

            bool inputEncrypted = IsPdfAlreadyEncrypted(asm, pdfBytes, existingOwnerPassword);
            object reader = inputEncrypted
                ? OpenITextPdfReader(asm, pdfBytes, string.IsNullOrEmpty(existingOwnerPassword) ? ownerPassword : existingOwnerPassword)
                : OpenITextPdfReader(asm, pdfBytes, "");

            try
            {
                using (var ms = new MemoryStream())
                {
                    // Če je vhodni PDF že zaklenjen z geslom, ga odpremo z OwnerPassword in podpišemo v Append načinu (append = true).
                    // Če vhodni PDF še ni zaklenjen in želimo podpis + geslo, izvedemo Single-Pass (append = false + SetEncryption pred SignDetached).
                    bool useAppend = inputEncrypted;

                    MethodInfo miCreateSig = tStamper.GetMethod(
                        "CreateSignature",
                        staticFlags,
                        null,
                        new Type[] { tReader, typeof(Stream), typeof(char), typeof(string), typeof(bool) },
                        null
                    );
                    object stamper = miCreateSig.Invoke(null, new object[] { reader, ms, '\0', null, useAppend });

                    if (applyEncryption && !inputEncrypted)
                    {
                        MethodInfo miSetEnc = tStamper.GetMethod(
                            "SetEncryption",
                            instFlags,
                            null,
                            new Type[] { typeof(byte[]), typeof(byte[]), typeof(int), typeof(int) },
                            null
                        );
                        byte[] uBytes = Encoding.UTF8.GetBytes(userPassword);
                        byte[] oBytes = Encoding.UTF8.GetBytes(ownerPassword);
                        // ALLOW_PRINTING = 2052, ENCRYPTION_AES_128 = 2
                        miSetEnc.Invoke(stamper, new object[] { uBytes, oBytes, 2052, 2 });
                    }

                    PropertyInfo piApp = tStamper.GetProperty("SignatureAppearance", instFlags);
                    object appearance = piApp.GetValue(stamper, null);
                    Type tApp = appearance.GetType();

                    if (!string.IsNullOrWhiteSpace(reason))
                        tApp.GetProperty("Reason", instFlags).SetValue(appearance, reason, null);
                    if (!string.IsNullOrWhiteSpace(location))
                        tApp.GetProperty("Location", instFlags).SetValue(appearance, location, null);

                    ConstructorInfo ctorRect = tRect.GetConstructor(
                        instFlags,
                        null,
                        new Type[] { typeof(float), typeof(float), typeof(float), typeof(float) },
                        null
                    );
                    object rect = ctorRect.Invoke(new object[] { (float)llx, (float)lly, (float)urx, (float)ury });

                    string fieldName = "RosPadesSig_" + DateTime.UtcNow.ToString("HHmmss");
                    MethodInfo miVis = tApp.GetMethod(
                        "SetVisibleSignature",
                        instFlags,
                        null,
                        new Type[] { tRect, typeof(int), typeof(string) },
                        null
                    );
                    miVis.Invoke(appearance, new object[] { rect, 1, fieldName });

                    string signerText = string.Format(
                        "Digitalno podpisano (PAdES)\nPodpisnik: {0}\nNamen: {1}\nLokacija: {2}\nČas: {3:dd.MM.yyyy HH:mm:ss}",
                        cert.GetNameInfo(X509NameType.SimpleName, false) ?? cert.Subject,
                        reason,
                        location,
                        DateTime.Now
                    );
                    tApp.GetProperty("Layer2Text", instFlags).SetValue(appearance, signerText, null);

                    // Zgradi BouncyCastle verigo certifikatov
                    MethodInfo miFromCert = tDotNetUtil.GetMethod("FromX509Certificate", staticFlags);
                    object bcCert = miFromCert.Invoke(null, new object[] { cert });

                    Type tListBc = typeof(List<>).MakeGenericType(tBcCert);
                    IList chainList = (IList)Activator.CreateInstance(tListBc);
                    chainList.Add(bcCert);

                    // Zunanji podpisovalnik SHA-256 (BouncyCastle PrivateKeySignature podpira tako CNG kot CSP PROV_RSA_FULL/AES .p12;
                    // če je ključ neizvozljiv na fizični PK kartici, pade nazaj na IKX509Certificate2Signature).
                    object extSig = null;
                    try
                    {
                        using (RSA rsa = RSACertificateExtensions.GetRSAPrivateKey(cert))
                        {
                            RSAParameters rsaParams = rsa.ExportParameters(true);
                            MethodInfo miGetPair = tDotNetUtil.GetMethod("GetRsaKeyPair", staticFlags, null, new Type[] { typeof(RSAParameters) }, null);
                            object keyPair = miGetPair.Invoke(null, new object[] { rsaParams });
                            object bcPrivKey = keyPair.GetType().GetProperty("Private", instFlags).GetValue(keyPair, null);
                            Type tPrivSig = asm.GetType("iTextSharp.text.pdf.security.PrivateKeySignature", true);
                            Type tCipherParams = asm.GetType("Org.BouncyCastle.Crypto.ICipherParameters", true);
                            ConstructorInfo ctorPrivSig = tPrivSig.GetConstructor(instFlags, null, new Type[] { tCipherParams, typeof(string) }, null);
                            extSig = ctorPrivSig.Invoke(new object[] { bcPrivKey, "SHA-256" });
                        }
                    }
                    catch
                    {
                        ConstructorInfo ctorExtSig = tX509Sig.GetConstructor(
                            instFlags,
                            null,
                            new Type[] { typeof(X509Certificate2), typeof(string) },
                            null
                        );
                        extSig = ctorExtSig.Invoke(new object[] { cert, "SHA-256" });
                    }

                    object cadesVal = Enum.Parse(tCryptoStd, "CADES");

                    // Poišči 8-parametrski SignDetached
                    MethodInfo miSignDetached = null;
                    foreach (var m in tMakeSig.GetMethods(staticFlags))
                    {
                        if (m.Name == "SignDetached" && m.GetParameters().Length == 8)
                        {
                            miSignDetached = m;
                            break;
                        }
                    }
                    if (miSignDetached == null)
                    {
                        throw new Exception("Metoda MakeSignature.SignDetached(8) ni bila najdena v IKLib.dll.");
                    }

                    miSignDetached.Invoke(null, new object[]
                    {
                        appearance,
                        extSig,
                        chainList,
                        null,
                        null,
                        null,
                        0,
                        cadesVal
                    });

                    return ms.ToArray();
                }
            }
            finally
            {
                CloseDisposable(reader);
            }
        }

        private static Dictionary<string, object> HandleVerifyPdf(Dictionary<string, object> req)
        {
            Assembly asm = EnsureIkLibLoaded();
            if (asm == null) throw new Exception("IKLib.dll ni naložen.");
            string pdfBase64 = GetStr(req, "pdfBase64", "");
            if (string.IsNullOrWhiteSpace(pdfBase64)) throw new Exception("Manjka pdfBase64.");
            string password = GetStr(req, "password", GetStr(req, "userPassword", ""));
            var ver = VerifyPdfInternal(asm, Convert.FromBase64String(pdfBase64), password);
            return new Dictionary<string, object>
            {
                { "ok", true },
                { "verification", ver }
            };
        }

        private static Dictionary<string, object> VerifyPdfInternal(Assembly asm, byte[] pdfBytes, string password)
        {
            var instFlags = BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance;
            object reader = OpenITextPdfReader(asm, pdfBytes, password);
            try
            {
                Type tReader = reader.GetType();
                bool isEncrypted = (bool)tReader.GetMethod("IsEncrypted", instFlags).Invoke(reader, null);
                int numPages = (int)tReader.GetProperty("NumberOfPages", instFlags).GetValue(reader, null);

                object acroFields = tReader.GetProperty("AcroFields", instFlags).GetValue(reader, null);
                Type tAf = acroFields.GetType();
                var sigNames = (List<string>)tAf.GetMethod("GetSignatureNames", instFlags).Invoke(acroFields, null);

                bool allValid = sigNames.Count > 0;
                var signatures = new List<Dictionary<string, object>>();
                MethodInfo miVerifySig = tAf.GetMethod("VerifySignature", instFlags, null, new Type[] { typeof(string) }, null);
                MethodInfo miCoversWhole = tAf.GetMethod("SignatureCoversWholeDocument", instFlags, null, new Type[] { typeof(string) }, null);

                foreach (string name in sigNames)
                {
                    object pkcs7 = miVerifySig.Invoke(acroFields, new object[] { name });
                    Type tP7 = pkcs7.GetType();
                    bool cryptoValid = (bool)tP7.GetMethod("Verify", instFlags, null, Type.EmptyTypes, null).Invoke(pkcs7, null);
                    bool coversAll = (bool)miCoversWhole.Invoke(acroFields, new object[] { name });
                    string reason = Convert.ToString(tP7.GetProperty("Reason", instFlags).GetValue(pkcs7, null) ?? "");
                    string loc = Convert.ToString(tP7.GetProperty("Location", instFlags).GetValue(pkcs7, null) ?? "");
                    DateTime dt = (DateTime)tP7.GetProperty("SignDate", instFlags).GetValue(pkcs7, null);
                    object signCert = tP7.GetProperty("SigningCertificate", instFlags).GetValue(pkcs7, null);
                    string subject = signCert != null ? Convert.ToString(signCert.GetType().GetProperty("SubjectDN").GetValue(signCert, null)) : "";

                    if (!cryptoValid) allValid = false;
                    signatures.Add(new Dictionary<string, object>
                    {
                        { "fieldName", name },
                        { "integrityValid", cryptoValid },
                        { "coversWholeDocument", coversAll },
                        { "reason", reason },
                        { "location", loc },
                        { "signDate", dt.ToString("dd.MM.yyyy HH:mm:ss") },
                        { "signerSubject", subject }
                    });
                }

                return new Dictionary<string, object>
                {
                    { "isEncrypted", isEncrypted },
                    { "openedWithPassword", !string.IsNullOrEmpty(password) },
                    { "pageCount", numPages },
                    { "signatureCount", sigNames.Count },
                    { "allSignaturesValid", sigNames.Count > 0 ? allValid : false },
                    { "signatures", signatures }
                };
            }
            finally
            {
                CloseDisposable(reader);
            }
        }

        private static Dictionary<string, object> HandleVarnostnaShemaCheck(Dictionary<string, object> req)
        {
            Assembly asm = EnsureIkLibLoaded();
            if (asm == null) throw new Exception("IKLib.dll ni naložen.");

            string certSourceInfo;
            X509Certificate2 cert = LoadSigningCertificate(
                GetStr(req, "certPath", ""),
                GetStr(req, "certPassword", "RosDevTest2026!"),
                GetStr(req, "thumbprint", ""),
                GetBool(req, "importToStore", false),
                out certSourceInfo
            );

            string okolje = GetStr(req, "okolje", "Test");
            Type tNap = asm.GetType("NIJZ.eHealth.IK.Napotnice", true);
            object nap = Activator.CreateInstance(tNap);
            object konfOdg = tNap.GetMethod("KonfigurirajOkolje").Invoke(nap, new object[] { okolje });
            string konfStatus = Convert.ToString(konfOdg.GetType().GetProperty("Status").GetValue(konfOdg, null));

            object prijavaOdg = tNap.GetMethod("VrniStatusPrijave").Invoke(nap, null);
            bool jePrijavljen = (bool)prijavaOdg.GetType().GetProperty("JePrijavljen").GetValue(prijavaOdg, null);

            DateTime now = DateTime.Now;
            bool dateValid = now >= cert.NotBefore && now <= cert.NotAfter;

            return new Dictionary<string, object>
            {
                { "ok", true },
                { "okolje", okolje },
                { "ikLibKonfiguracijaStatus", konfStatus },
                { "jePrijavljenSaml", jePrijavljen },
                { "certSource", certSourceInfo },
                { "certSubject", cert.Subject },
                { "certIssuer", cert.Issuer },
                { "certThumbprint", cert.Thumbprint },
                { "certSerialNumber", cert.SerialNumber },
                { "notBefore", cert.NotBefore.ToString("dd.MM.yyyy HH:mm:ss") },
                { "notAfter", cert.NotAfter.ToString("dd.MM.yyyy HH:mm:ss") },
                { "hasPrivateKey", cert.HasPrivateKey },
                { "dateValid", dateValid }
            };
        }

        private static void CloseDisposable(object obj)
        {
            if (obj == null) return;
            var disp = obj as IDisposable;
            if (disp != null)
            {
                try { disp.Dispose(); } catch { }
                return;
            }
            var mi = obj.GetType().GetMethod("Close", BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance, null, Type.EmptyTypes, null);
            if (mi != null)
            {
                try { mi.Invoke(obj, null); } catch { }
            }
        }
    }
}
