# Tehnična analiza `IKLib.dll` vs. `ROS40` C# in popolna preslikava metod za Delphi / ROS Web ZIS

> **Analizirani viri:**
> - **Originalni NIJZ paket:** [C:\GeminiCli\Zdravstvo\IKLIB\IKLib_original](file:///C:/GeminiCli/Zdravstvo/IKLIB/IKLib_original) (`IKLib.dll` **ver. `3.4.4.0` z dne 06. 10. 2025**, `ReleaseNotes.txt`, `NIJZ_Specifikacija_IK_20250201.docx`, `NIJZ_Specifikacija_IK_SiNCP_20250611.docx`, `IK - Napotnice COS v3 - Opis vmesnika.txt`, `IKServer\IKServer.exe`).
> - **C# izvorna koda `ROS40`:** [C:\GeminiCli\Zdravstvo\IKLIB\ROS40\ROS40v3](file:///C:/GeminiCli/Zdravstvo/IKLIB/ROS40/ROS40v3) (`ROS40.sln` / `ROS40v3.csproj`, vseh 28 produkcijskih `.cs` datotek + `Tipi\*.cs` + `IhAdapter.wsdl`).
> - **Delphi ZIS klici (`ComMclient`):** `DelphiZIS_DiskD\delphap3\zdravstvo` in `delphap3\ros40` (11 produkcijskih `.pas` enot).
> - **Povezani krovni načrt:** [ZISWWEB.MD](file:///C:/GeminiCli/RosWebApps/docs/ZISWWEB.MD).

---

## 1. Analiza originalnega `IKLib.dll` (`v3.4.4.0`) in C# kode `ROS40` (ToDo #1)

### 1.1. Kaj je in kaj vsebuje originalni NIJZ `IKLib.dll` (`ver. 3.4.4.0`)
Pregled binarne `.NET` sestave (Reflection) in uradne NIJZ specifikacije pokaže:
- **Tehnični profil:** `IKLib, Version=3.4.4.0, Culture=neutral, PublicKeyToken=null`, preveden za `.NET Framework 4.5.1+` (`v4.0.30319`) kot **`ILOnly` (`AnyCPU` / čisti MSIL)**.
  - **Pomembna posledica:** `IKLib.dll` **NI** omejen na 32-bit! V 64-bitnem `.NET` strežniškem procesu teče nativno 64-bitno. V `ROS40v3.csproj` je bil `PlatformTarget` nastavljen na `x86` izključno zato, ker je 32-bitni Delphi `Zdravstvo.exe` nalagal `ROS40.dll` kot *in-process* COM objekt.
- **5 glavnih javnih servisnih razredov v `NIJZ.eHealth.IK`:**
  1. **`NIJZ.eHealth.IK.Recepti` (`IRecepti`) + `Recepti_SiNCP` (`IRecepti_SiNCP`):** eRecept (priprava, vizualizacija, oddaja, razveljavitev, zavrnitev, iskanje `IsciRecepte` / `IsciRecepte2`, šifranti `NaloziSifrant`, konzultacije/sporočila, revizijska sled, `ZagotoviSamlZeton`, čezmejni eHDSI `SiNCP`).
  2. **`NIJZ.eHealth.IK.Napotnice` (`INapotnice`) + podobjekt `Napotnice.COSv3` (`INapotnice_COSv3`):** eNapotnica, eDelovni nalog in eNaročanje (COS v2 in aktualni **COS v3** po WS spec 3.59: izdaja/popravek/razveljavitev eNapotnice in eDN, priloge, prosti blok termini, rezervacije/spremembe/preklici terminov, sprejem pacienta, realizacija termina, časovnica, komunikacijska opravila, prekinitve napotnice, PDF izpis, `ZagotoviSamlZeton`).
  3. **`NIJZ.eHealth.IK.DigitalniPodpisi` + `NIJZ.eHealth.IK.DigSig.XadesHelper` + `NIJZ.eHealth.IK.Helpers.DigSigHelper`:**
     - **PAdES podpisovanje PDF dokumentov (`PodpisiPdfDokument`, `PodpisiPdfDokumentB64`)** z določitvijo pravokotnika (`PdfPodpisLokacija`) in izgleda žiga (`PdfPodpisIzgled`) — **že vgrajeno v originalni `IKLib.dll`!**
     - **XAdES podpisovanje (`XadesHelper.Sign`)** za IHE XDS.b dokumente.
     - Iskanje in preverjanje certifikatov v `WindowsStore`, `KDP` (PK kartica) ali `NDP` (`PoisciCertifikatPoPrstnemOdtisu`, `PoisciCertifikatPoSerijskojStevilki`, `PreveriCertifikat`).
  4. **`NIJZ.eHealth.IK.Interakcije` (`IInterakcije`):** preverjanje medsebojnega delovanja zdravil, **Kontraindikacije 2024 (`AnalizaKontraindikacijZdravil2024`, `InterpretacijaKontraindikacijZdravil2024` s PDF poročilom)**, WADA in SLOADO analize.
  5. **`NIJZ.eHealth.IK.ZVemConnect` (`IZVemConnect`):** EUeZ X.509 → JWT avtentikacija (`ZagotoviJwtZeton`) in prevzem **Osebnega kartona zdravil (`VrniPotrjenOkz`)**.
- **Spremljajoči orodji NIJZ / ZZZS:**
  - **`IKServer.exe`:** uradni NIJZ pomožni servis za podpisovanje s fizično PK kartico čez Remote Desktop / Citrix (`C:\IKLib` ↔ `\\tsclient\C\IKLib`).
  - **ZZZS `PinManager`:** `IKLib.dll` se samodejno poveže z ZZZS `PinManager`-jem za predpomnjenje PIN kode PK kartice (deljeno z `IHIS2.dll`).

---

### 1.2. Ključno odkritje analize C# kode `ROS40` (`ROS40v3`)
Pregled C# kode v `C:\GeminiCli\Zdravstvo\IKLIB\ROS40\ROS40v3` razkrije **najpomembnejše arhitekturno dejstvo za prenovo**:

> [!IMPORTANT]
> **`ROS40.dll` NI zgolj COM ovojnik okoli `IKLib.dll`!** Vsebuje dva popolnoma različna dela:
> 1. **~65 % kode je zgolj COM prilagoditveni sloj za Delphi** (pretvorbe tipov, `*_Count`/`*_Get` polja in vgrajena WinForms okna), ki pri prehodu na Web / `.NET` **v celoti ODPADE**, ker kličemo originalni `IKLib.dll` neposredno.
> 2. **~35 % kode pa so 3 LASTNE C# INTEGRACIJE PODJETJA ROS, ki jih v originalnem NIJZ `IKLib.dll` SPLOH NI!** Če bi `ROS40` zavrgli brez prenosa teh 3 C# modulov, bi izgubili delovanje CRPP, zVEM kontaktov in RDSP imenika!

#### Kaj je v `ROS40v3` napisano posebej (izven `IKLib.dll`):
1. **CRPP — Centralni register podatkov o pacientih ([Crpp.cs](file:///C:/GeminiCli/Zdravstvo/IKLIB/ROS40/ROS40v3/Crpp.cs), [IhAdapter.wsdl](file:///C:/GeminiCli/Zdravstvo/IKLIB/ROS40/ROS40v3/IhAdapter.wsdl), [VarnostnaShema.cs](file:///C:/GeminiCli/Zdravstvo/IKLIB/ROS40/ROS40v3/VarnostnaShema.cs), [MessageInspector.cs](file:///C:/GeminiCli/Zdravstvo/IKLIB/ROS40/ROS40v3/MessageInspector.cs)):**
   - Originalni `IKLib.dll` **ne vsebuje** WCF klienta za CRPP (`IhAdapter`)!
   - `Crpp.cs` sam vzpostavi WCF SOAP povezavo na `https://ihadapter.ih.ezdrav.si/IhAdapter` (s klijentskim certifikatom `CertIhAdFile` / `IhAd.p12` in SAML žetonom iz `VarnostnaShema.cs`) ter izvaja:
     - `storePatientConsent`, `listPatientConsents`
     - `storeDocument`, `storeSignedDocument` (za XAdES podpis uporabi `NIJZ.eHealth.IK.DigSig.XadesHelper.Sign` iz `IKLib.dll`!)
     - `replaceDocument`, `replaceWithSignedDocument`, `appendDocument`, `revokeDocument`
     - `queryDocuments`, `queryDocumentsNextPage`, `retrieveDocument`, `getCatalogCodes`
     - `OdpriPregledovalnik` — `POST` SAML Assertion na `https://abac.ih.ezdrav.si/broker/realms/crpp/embedded-context`, ki vrne `HTTP 302 Redirect` URL za odprtje uradnega spletnega **CRPP Viewerja**! *(Na Webu ta `Location` URL preprosto vrnemo brskalniku za `window.open(...)`!)*
2. **zVEM Kontaktni podatki pacienta in zdravnika ([v3IkLib_ZvemC.cs](file:///C:/GeminiCli/Zdravstvo/IKLIB/ROS40/ROS40v3/v3IkLib_ZvemC.cs)):**
   - Originalni `IKLib.dll` (`ZVemConnect`) ima le `ZagotoviJwtZeton` in `VrniPotrjenOkz` (OKZ), nima pa REST klicev na `UrlZvemApi` (`/patient/zzzsid/{id}/contacts-all`, `/contacts/add|update|delete|activate|confirm|resend-confirmation` in `/healthcare/.../contacts`) niti samodejnega polnjenja telefona/e-pošte na eNapotnico in eDN (`DopolniNapotnicoZvem`, `DopolniDelovniNalogZvem`).
3. **RDSP FHIR imenik izvajalcev, vlog in pacientov ([v3IkLib_RDSP.cs](file:///C:/GeminiCli/Zdravstvo/IKLIB/ROS40/ROS40v3/v3IkLib_RDSP.cs)):**
   - Lastni REST/FHIR klici na `UrlAbac` + `UrlRdspApi` (`/Patient`, `/Practitioner`, `/PractitionerRole`, `/Organization`) za samodejno dopolnjevanje podatkov na eDelovnem nalogu (`RdspDopolniDelovniNalog`, `RdspXmlPatient`).
4. **Tihi uvoz `.pfx` certifikata v Windows Store pred PAdES podpisom ([v3IkLib_Common.cs](file:///C:/GeminiCli/Zdravstvo/IKLIB/ROS40/ROS40v3/v3IkLib_Common.cs#L174-L284) → `Podpisi`):**
   - Pred klicem `IKLib`-ove metode `DigPodpisi.PodpisiPdfDokument(...)` preveri, ali je `CertPdfFile` (`Thumbprint`) že v `X509Store(StoreName.My, StoreLocation.CurrentUser)`, in ga po potrebi tiho doda z `X509KeyStorageFlags.PersistKeySet`.

---

## 2. Analiza *Preferred Solution*: Neposredna uporaba originalnega `IKLib.dll` (ToDo #2)

### Zaključek: **DA — originalni `IKLib.dll` (`v3.4.4.0`) se lahko in MORA uporabiti neposredno (brez `ROS40.dll` COM sloja)!**

#### Arhitektura priporočene rešitve (`RosEzdravjeApi` — čisti `.NET` REST mikroservis)
Namesto starega `ROS40.dll` + `RegAsm /tlb` ustvarimo tanek Windows `.NET` Web API mikroservis **`RosEzdravjeApi`**, ki:
1. **Direktno referencira originalni `IKLib.dll` (`v3.4.4.0`)** kot navadno `.NET` knjižnico (brez COM, brez `.tlb`, brez 45 podvojenih `Ik*Tp` COM razredov v `Tipi\*.cs` in brez 32-bitne omejitve, saj je `IKLib.dll` `AnyCPU`).
2. **Vključi očiščene 3 lastne C# servise iz `ROS40v3`**, ki jih v `IKLib.dll` ni:
   - `CrppService.cs` (prenesen iz `Crpp.cs` + `IhAdapter.wsdl` + `MessageInspector.cs`),
   - `ZvemContactsService.cs` (prenesen iz `v3IkLib_ZvemC.cs`, pri čemer lahko za JWT uporabi kar uradni `ZVemConnect.ZagotoviJwtZeton` iz `IKLib 3.4.4.0`),
   - `RdspFhirService.cs` (prenesen iz `v3IkLib_RDSP.cs`, pri čemer lahko za SAML uporabi novi uradni `Napotnice.ZagotoviSamlZeton` iz `IKLib 3.4.4.0`),
   - `PdfCryptoService.cs` (tihi uvoz `.pfx` v Windows Store + `DigPodpisi.PodpisiPdfDokument` iz `IKLib.dll` + AES-256 zaklepanje PDF z geslom pred PAdES podpisom).

#### Kritične prilagoditve za Web (kaj je treba pri prenosu iz `ROS40` obvezno odstraniti!):
> [!WARNING]
> V `ROS40v3` in v samem `IKLib.dll` obstaja **5 GUI klicev za namizje**, ki bi na spletnem strežniku zablokirali nit (ker strežniški proces nima uporabnikovega zaslona):
> 1. **`MessageBox.Show(ex.Message)` v `Crpp.cs`:** zamenjati z vračanjem strukturirane JSON napake v HTTP odgovoru!
> 2. **`System.Diagnostics.Process.Start(...)` v `Crpp.OdpriPregledovalnik` in `Crpp.OdpriDokument`:** namesto odpiranja brskalnika/datoteke na strežniku mora API v ZIS Web vrniti **redirect URL** (za CRPP Viewer) oziroma **binarni tok `application/pdf` / HTML** (za ogled dokumenta v brskalniku zdravnika)!
> 3. **WinForms okna v `ROS40` (`FrmCrppDocs`, `FrmPaketReceptov`, `FrmNapotnica`, `FrmBrowser`):** v celoti odpadejo — sezname dokumentov (`_ihAd.queryDocuments`), receptov (`Recepti.IsciRecepte2`) in HTML vizualizacije (`Recepti.VizualizacijaPaketaReceptov`, `Napotnice.VizualizacijaNapotnice`) vrnemo kot čist JSON/HTML v ZIS Web UI (`ros-grid-filter.js`!).
> 4. **`DigSigHelper.SelectCertificateGUI(...)` in `Recepti.IzbiraCertifikata()`:** pri strežniškem delu nikoli ne kličemo GUI izbire certifikata, temveč podamo `b64EncodedCertPublicKey` certifikata, ki smo ga po `Thumbprint`-u tiho uvozili v Windows Store (`CertAskSelection = 0` privzeto).
> 5. **Modalno podpisno okno `IKLib` (`SignatureForm`) pri `OddajPaketReceptov(paket, podpis: null)` in `OddajNovoNapotnico(..., podpis: null)`:** po NIJZ specifikaciji (str. 52) `IKLib.dll` ob `podpis == null` sam odpre modalno WPF/WinForms okno za predogled in podpis! Pri osebnem podpisu zdravnika s PK kartico predogled prikažemo v ZIS Web brskalniku, podpis XML-ja izvedemo prek lokalnega `RosZisBridge` (ali certifikata) in v `Oddaj*` pošljemo že izračunan `podpis` XML niz (`podpis != null`).

---

## 3. Popolna preslikava: `ROS40` metode ↔ Originalni `IKLib.dll` (oz. lastna C# koda) ↔ Delphi ZIS (ToDo #3)

Spodnje tabele služijo kot **1:1 referenčni slovar** za razumevanje vsake vrstice v obstoječi Delphi ZIS kodi (`ComMclient.*`) in njeno direktno zamenjavo z originalnim `IKLib.dll` (`v3.4.4.0`) oz. čistim strežniškim C# servisom.

### 3.1. Splošno, Konfiguracija, Prijava in PAdES PDF Podpis (`v3IkLib_Common.cs`)

| `ROS40` metoda / lastnost (`ComMclient.*`) | Kaj kliče v originalnem `IKLib.dll` (ali lastni C# kodi) | Uporaba v Delphi ZIS (`.pas`) | Opomba za Web / `RosEzdravjeApi` |
| :--- | :--- | :--- | :--- |
| `Okolje`, `ApiKey`, `BpiId`, `SifraDejavnosti1/2`, `UrlNapotnice`, `UrlVarnostnaShema`, `SamlAvtZetonRazlicica`, `NivoLogiranja`, `NamestiKorenskoPotrdilo`, `WebServicesVersion` | Polnijo XML objekt `NIJZ.eHealth.IK.Konfiguracija.Konfiguracija` → `Napotnice.KonfigurirajOkolje(Okolje)` + `Napotnice.Konfiguriraj(xml)` | `MAIN.PAS`, `FormNapotnica.pas`, `FormRecept.pas`, `FormCOVID.pas` | Konfiguracija v `IKLib.dll` je globalna; `SamlAvtZetonRazlicica` v `3.4.4.0` privzeto `"3.0"`. |
| `LokalnaMapa`, `OddaljenaMapa`, `CakajNaOdgovor`, `IzbrisiDatotekoPoBranju`, `OmogociOddaljenoDelo` | Polja za RDP način dela z NIJZ `IKServer.exe` v `Konfiguracija` XML | `MAIN.PAS`, `FormNapotnica.pas`, `FormRecept.pas`, `FormCOVID.pas` | Na Webu nadomesti arhitektura `RosEzdravjeApi` + lokalni `RosZisBridge`. |
| `VirCertifikata` (`"WIN"`, `"KDP"`, `"NDP"`), `CertBase64` | `NIJZ.eHealth.IK.Model.Enum.S35VirCertifikata` (`WindowsStore`, `KDP`, `NDP`) + javni ključ certifikata v Base64 | `MAIN.PAS`, `FormNapotnica.pas`, `FormRecept.pas` | Za tiho delo vedno podaj `CertBase64` (iz `Thumbprint`-a), da `IKLib` ne kliče `IzbiraCertifikata()` GUI! |
| `KonfigurirajNapotnice()` | `Napotnice.KonfigurirajOkolje(Okolje)` + `Napotnice.Konfiguriraj(xml)` | `MAIN.PAS` | Direktno `IKLib.Napotnice`. |
| `Login()` | `(opcijsko Napotnice.IzbiraCertifikata())` → **`Napotnice.Login(CertBase64, virCert, new Institucija { IdBPI, SifraDejavnosti1, SifraDejavnosti2 })`** + `Napotnice.VrniStatusPrijave()` | `MAIN.PAS`, `FormNapotnica.pas`, `FormCOVID.pas`, `UnitRos20.pas` | Direktno `IKLib.Napotnice.Login(...)`. |
| `VrniStatusPrijave()` | **`Napotnice.VrniStatusPrijave()`** (v `3.4.4.0` na voljo tudi **`Napotnice.ZagotoviSamlZeton(rezervaSek)`**) | `MAIN.PAS`, `FormNapotnica.pas`, `FormRecept.pas`, `FormCOVID.pas` | Direktno `IKLib.Napotnice`. |
| `Logout()` | **`Napotnice.Logout()`** + **`Recepti.Logout()`** | `MAIN.PAS`, `FormCOVID.pas`, `UnitRos20.pas` | Direktno `IKLib`. |
| **`Podpisi(potNepodpisan, potPodpisan, namen, lokacija, dZX, dZY, lSX, lSY, fontVel, fontIme)`** + `CertPdfFile`, `CertPdfPass` | 1) Lastnih 15 vrstic C#: preveri/uvozi `.pfx` po `Thumbprint`-u v `X509Store(My, CurrentUser)`<br/>2) **`NIJZ.eHealth.IK.DigitalniPodpisi.PodpisiPdfDokument(base64raw, WindowsStore, pdfBytes, PdfPodpisLokacija, PdfPodpisIzgled, S54DigitalniPodpisPdfTip.PAdES)`** | `FormPrilogeObravnav.pas`, `DialogPredlogIzbranemuZdravniku.pas` | **Pozor: `IKLib` metoda NIMA parametra za geslo PDF!** Za PDF brez gesla (CRPP) deluje direktno, za **PDF z geslom** pa je obvezen lasten C# podpisovalnik (glej poglavje 5 spodaj)! |
| `SetR16(url, kljuc)`, `LogMsg(...)` | Interni ROS SOAP monitoring (`SRos.cs` → `service1.asmx/MonitorWrite`) | Diagnostika | V `IKLib.dll` ne obstaja (nadomesti standardni `@ros/core` log / `KRONOLOGIJA`). |

---

### 3.2. CRPP — Centralni register podatkov o pacientih (`v3IkLib_Crpp.cs` + `Crpp.cs` + `IhAdapter.wsdl`)

> **Opomba:** Nobena od spodnjih WCF metod (`_ihAd.*`) **NI del `IKLib.dll`** — vse so lastna C# koda v `ROS40\ROS40v3\Crpp.cs` nad `IhAdapter.wsdl` (`https://ihadapter.ih.ezdrav.si/IhAdapter`), pri čemer za XAdES podpis kličejo `IKLib`-ov `XadesHelper.Sign`!

| `ROS40` metoda (`ComMclient.*`) | Dejanska C# izvedba v `Crpp.cs` + uporabljeni deli `IKLib.dll` | Uporaba v Delphi ZIS (`.pas`) | Prenos v Web (`RosEzdravjeApi`) |
| :--- | :--- | :--- | :--- |
| `AuthenticateCrpp()` (`UrlZaSaml`, `CertIhAdFile/Pass`, `CrppUserIdBpi`, `CrppUserName`) | `DigSigHelper.SelectCertificateGUI` (`IKLib`) + `VarnostnaShema.Authenticate` (WS-Trust SAML STS) + `InitIhAd()` | `MAIN.PAS`, `FormCRPP.pas` | Prenesti `Crpp.cs` brez GUI izbire certifikata (tihi certifikat iz Windows Store / `.p12`). |
| `OdpriPregledovalnik(PacientZZZSId)` | `POST` SAML `<saml:Assertion>` na `https://abac.ih.ezdrav.si/broker/realms/crpp/embedded-context?...` → v `ROS40` naredi `Process.Start(redirectUrl)` | `FormCRPP.pas` | Vrniti `redirectUrl` v ZIS Web brskalnik (`window.open(redirectUrl, '_blank')`). |
| `OdpriSeznamDokumentovCrpp(PacientZZZSId, formatCodes)` | `_ihAd.queryDocuments(...)` + `_ihAd.queryDocumentsNextPage(...)` → v `ROS40` odpre WinForms okno `FrmCrppDocs` | `FormCRPP.pas` | Odstraniti `FrmCrppDocs`; vrniti JSON polje `xdsDocumentMetadata[]` v ZIS Web tabelo! |
| `OdpriDocumentCrpp(PacientZZZSId, HomeCommId, Id, RepoUniqueId, UniqueId)` | `_ihAd.retrieveDocument(...)` (+ za XML napotnice kliče `IKLib` `Napotnice.VizualizacijaNapotniceXML`) → `Process.Start(tempFile)` | `FormPrilogeObravnav.pas`, `DialogPredlogIzbranemuZdravniku.pas` | Vrniti `b.content` + `b.mimetype` direktno kot HTTP stream v brskalnik zdravnika! |
| `StorePatientConsentCrpp(PacientZZZSId, Ime1, Priimek1, AuthorPerson, FilePath, Title, Start, Stop)` | `_ihAd.storePatientConsent(reqCtx, pat, doc)` (`classCode="57016-8"`, `typeCode="64292-6"`, `crpp:opt-in`) | `FormCRPP.pas` | Prenesti 1:1 iz `Crpp.cs` (brez `MessageBox.Show`). |
| `StoreDocumentCrpp(...)` | `_ihAd.storeDocument(reqCtx, pat, doc)` (brez XAdES podpisa) | `MAIN.PAS`, `FormPrilogeObravnav.pas` | Prenesti 1:1 iz `Crpp.cs`. |
| **`StoreSignedDocumentCrpp(..., LegalAuthenticator, Start, Stop)`** | 1) Generira OID `documentId`<br/>2) **`NIJZ.eHealth.IK.DigSig.XadesHelper.Sign(pdfBytes, "Signature", documentId, certXades, null, false, true)` (`IKLib.dll`!)**<br/>3) `_ihAd.storeSignedDocument(reqCtx, pat, signedDoc)` | **`FormPrilogeObravnav.pas`** *(glavna produkcijska oddaja izvidov/odpustnic!)* | **Ključna metoda za Web Izvide!** Prenesti `Crpp.StoreSignedDocument` + `IKLib` `XadesHelper.Sign`. |
| `ReplaceDocumentCrpp(..., Reason, HomeCommId, Id, RepoId, UniqueId, ...)` | `_ihAd.replaceDocument(reqCtx, patId, doc, handle, reason)` | `FormPrilogeObravnav.pas` | Prenesti 1:1 iz `Crpp.cs`. |
| **`ReplaceWithSignedDocumentCrpp(..., Reason, HomeCommId, Id, RepoId, UniqueId, ...)`** | **`IKLib` `XadesHelper.Sign(...)`** + `_ihAd.replaceWithSignedDocument(reqCtx, patId, signedDoc, handle, reason)` | **`FormPrilogeObravnav.pas`** *(glavna produkcijska zamenjava/popravek izvida!)* | Prenesti `Crpp.ReplaceWithSignedDocument` + `IKLib` `XadesHelper.Sign`. |
| `AppendDocumentCrpp(...)` | `_ihAd.appendDocument(reqCtx, patId, doc, handle)` | *(Rezervirano v `ROS40`)* | Prenesti 1:1 iz `Crpp.cs`. |
| `RevokeDocumentCrpp(PacientZZZSId, Reason, HomeCommId, Id, RepoId, UniqueId)` | `_ihAd.revokeDocument(reqCtx, patId, handle, reason)` | `FormPrilogeObravnav.pas` *(umik izvida iz CRPP)* | Prenesti 1:1 iz `Crpp.cs`. |
| `GetCatalogCodes(codeType)` | `_ihAd.getCatalogCodes(reqCtx, codeType)` | Šifranti CRPP | Prenesti 1:1 iz `Crpp.cs`. |

---

### 3.3. eNapotnica, eDelovni nalog, eNaročanje in Opravila (`v3IkLib_Napotnice.cs` → `IKLib.Napotnice` & `Napotnice.COSv3`)

Vse spodnje metode so **100 % pokrite neposredno z originalnim `IKLib.dll`**!

| `ROS40` metoda (`ComMclient.*`) | Direktna metoda v originalnem `IKLib.dll` (`NIJZ.eHealth.IK`) | Uporaba v Delphi ZIS (`.pas`) | Opomba (razlika `ROS40` vs. `IKLib`) |
| :--- | :--- | :--- | :--- |
| `OddajNovoNapotnico(Napotnica, ...)` | `Napotnice.COSv3.PreveriSmerniceZaVzs(sifra)` + **`Napotnice.COSv3.OddajNovoNapotnico(napotnica, podpis, ...)`** *(pred tem `ROS40` pokliče še `DopolniNapotnicoZvem`)* | `FormNapotnica.pas` | `ROS40` sam dopolni e-pošto/GSM iz zVEM in preveri VZS smernice. Ob `podpis == null` `IKLib` odpre `SignatureForm`! |
| `OddajPopravekNapotnice(Napotnica, Razlog, ...)` | `Napotnice.COSv3.PreveriSmerniceZaVzs(sifra)` + **`Napotnice.COSv3.OddajPopravekNapotnice(...)`** | `FormNapotnica.pas` | Direktno `Napotnice.COSv3`. |
| `OddajRazveljavitevNapotnice(Napotnica, Razveljavitelj)` | **`Napotnice.COSv3.OddajRazveljavitevNapotnice(napotnica, razveljavitelj, podpis)`** | `FormNapotnica.pas` | Direktno `Napotnice.COSv3`. |
| `OddajNovDelovniNalog(DelovniNalog, ...)` | **`Napotnice.COSv3.OddajNovDelovniNalog(dn, podpis, ...)`** *(pred tem `DopolniDelovniNalogRdsp`)* | `FormNapotnica.pas` | `ROS40` pred oddajo dopolni podatke iz RDSP FHIR! |
| `OddajPopravekDelovnegaNaloga(DelovniNalog, ...)` | **`Napotnice.COSv3.OddajPopravekDelovnegaNaloga(...)`** | `FormNapotnica.pas` | Direktno `Napotnice.COSv3`. |
| `OddajRazveljavitevDelovnegaNaloga(DelovniNalog, ...)` | **`Napotnice.COSv3.OddajRazveljavitevDelovnegaNaloga(...)`** | `FormNapotnica.pas` | Direktno `Napotnice.COSv3`. |
| `VrniNapotnico(NapotnicaId, PacientZzzsId)` | **`Napotnice.COSv3.VrniNapotnico(napotnicaId, pacientZzzsId, vrniPodpis: false)`** | `FormNapotnica.pas` | Direktno `Napotnice.COSv3`. |
| `VrniNapotnicoPdf(NapotnicaId, PacientZzzsId)` | **`Napotnice.COSv3.VrniNapotnicoPdf(napotnicaId, pacientZzzsId)`** (vrne `byte[]` PDF) | Izpis potrdila eNapotnice | Direktno `Napotnice.COSv3` (idealno za Web prenos PDF!). |
| `VrniSeznamNapotnic(PacientZZZSId, NapotnicaId, Filter, Pacient)` | **`Napotnice.COSv3.VrniSeznamNapotnic(...)`** (v `ROS40` z WinForms oknom `FrmNapotnica`) | `FormNapotnica.pas` | Na Webu kličemo `Napotnice.COSv3.VrniSeznamNapotnic` direktno brez WinForms okna! |
| `VizualizacijaNoveNapotnice(PacientZZZSId, NapotnicaId)` | `Napotnice.COSv3.VrniNapotnico(...)` + **`Napotnice.COSv3.VizualizacijaNapotnegaDokumenta(...)`** (vrne HTML) | `FormNapotnica.pas` | Vrne čist HTML niz za prikaz v Web modalu! |
| `PridobiNoviIdNapotnice(NapotnicaId)` | **`Napotnice.COSv3.PridobiNoviIdNapotnice(napotnicaId)`** | Prehod starih ID napotnic | Direktno `Napotnice.COSv3`. |
| `PopraviVeljavnostNapotnice(napotnicaId, zzzsId, velj)` | **`Napotnice.COSv3.PopraviVeljavnostNapotnice(napotnicaId, zzzsId, veljavnost)`** | Podaljšanje veljavnosti | Direktno `Napotnice.COSv3`. |
| `PopraviStopnjoNujnostiNapotnice(napId, zzzsId, nuj, razlog)` | **`Napotnice.COSv3.PopraviStopnjoNujnostiNapotnice(napId, zzzsId, S22StopnjaNujnosti, razlog)`** | `FormOpravila.pas` (triaža!) | Direktno `Napotnice.COSv3`. |
| `PrekinitevNapotniceOpozorila(NapId, TermId, Akcija)` / `PrekinitevNapotnice(NapId)` | **`Napotnice.COSv3.PrekinitevNapotniceOpozorila(...)`** / **`Napotnice.COSv3.PrekinitevNapotnice(napId)`** | `MAIN.PAS` | Direktno `Napotnice.COSv3`. |
| `UstvariTermin(RezerviranTerminV3, zdravnikBpi)` | **`Napotnice.COSv3.UstvariTermine(RezerviranTerminV3[], zdravnikBpi)`** | `FormNapotnica.pas` | Direktno `Napotnice.COSv3` (množina `RezerviranTerminV3[]`). |
| `SpremeniTermin(SpremenjenTerminV3)` | **`Napotnice.COSv3.SpremeniTermine(SpremenjenTerminV3[])`** | `FormNapotnica.pas` | Direktno `Napotnice.COSv3`. |
| `RazveljaviTermin(RazveljavljenTerminV3)` | **`Napotnice.COSv3.RazveljaviTermine(RazveljavljenTerminV3[])`** | `FormNapotnica.pas` | Direktno `Napotnice.COSv3`. |
| `VrniRezerviranTermin(PacientZZZSId, TerminId)` | **`Napotnice.COSv3.VrniRezerviranTermin(pacientZzzsId, terminId)`** | `FormNapotnica.pas` | Direktno `Napotnice.COSv3`. |
| `VrniRezerviraneTerminePacienta(ZzzsId, Vzs, NapId)` | **`Napotnice.COSv3.VrniRezerviraneTerminePacienta(zzzsId, vzs, napId, filter)`** | `FormNapotnica.pas` | Direktno `Napotnice.COSv3`. |
| `SprejemPacienta(NapId, TermId, Datum, Izvajalec)` / `RazveljaviSprejemPacienta(...)` | **`Napotnice.COSv3.SprejemPacienta(...)`** / **`Napotnice.COSv3.RazveljaviSprejemPacienta(...)`** | Sprejem na napotnico | Direktno `Napotnice.COSv3`. |
| `TerminIzveden(NapId, TermId, IzvId, Datum, Vzs, ...)` / `RazveljaviIzvedboTermina(...)` | **`Napotnice.COSv3.TerminIzveden(...)`** / **`Napotnice.COSv3.RazveljaviIzvedboTermina(...)`** | Realizacija obiska | Direktno `Napotnice.COSv3`. |
| `VrniSeznamTerminovZaAvtomatskiZakljucek()` / `VrniSeznamTerminovKandidatovZaPrenarocanje(...)` | **`Napotnice.COSv3.VrniSeznamTerminovZaAvtomatskiZakljucek()`** / **`VrniSeznamTerminovKandidatovZaPrenarocanje(...)`** | `MAIN.PAS` | Direktno `Napotnice.COSv3`. |
| `OddajPrilogoNapotnice` / `PopraviPrilogoNapotnice` / `OdpriPrilogoNapotnice` / `BrisiPrilogoNapotnice` | **`Napotnice.OddajPrilogoNapotnice`** / **`PopraviPrilogoNapotnice`** / **`VrniPrilogoNapotnice`** / **`BrisiPrilogoNapotnice`** (v `COSv3` tudi `Napotnice.COSv3.*PrilogoNapotnice`) | `FormNapotnica.pas` | V `ROS40` `OdpriPrilogoNapotnice` kliče `Process.Start`; na Webu vrnemo bajte datoteke. |
| `NovoOpravilo` / `NovoOpraviloSporocilo` / `ZakljuciOpravilo` / `VrniSeznamOpravil` | **`Napotnice.COSv3.NovoOpravilo`** / **`NovoOpraviloSporocilo`** / **`ZakljuciOpravilo`** / **`VrniSeznamOpravil`** | `FormOpravila.pas` | Direktno `Napotnice.COSv3`. |
| `VrniCasovnicoNapotnice` / `VrniSpremembeNaNapotnici` | **`Napotnice.COSv3.VrniCasovnicoNapotnice`** / **`Napotnice.COSv3.VrniSpremembeNaNapotnici`** | `FormOpravila.pas` | Direktno `Napotnice.COSv3`. |
| *Stare COS v2 metode* (`OddajNapotnico`, `SeznamNapotnic`, `UstvariObiskNaNapotnici[V2]`, `RazveljaviObiskNaNapotnici[V2]`, `PrestaviTermin`) | `Napotnice.*` (COS v2 razred) | Stare veje v `FormNapotnica.pas` / `UnitRos20.pas` | Za nove Web klice uporabljati izključno **`Napotnice.COSv3.*`**! |

---

### 3.4. eRecepti (`v3IkLib_Recepti.cs` → `IKLib.Recepti`)

Vse metode za eRecepte so **100 % pokrite neposredno z originalnim `IKLib.dll` (`NIJZ.eHealth.IK.Recepti`)**!

| `ROS40` metoda (`ComMclient.*`) | Direktna metoda v originalnem `IKLib.dll` (`NIJZ.eHealth.IK.Recepti`) | Uporaba v Delphi ZIS (`.pas`) | Opomba za Web |
| :--- | :--- | :--- | :--- |
| `KonfigurirajRecepti()` | `Recepti.KonfigurirajOkolje(Okolje)` + `Recepti.Konfiguriraj(xml)` | `MAIN.PAS` | Direktno `IKLib.Recepti`. |
| `LoginRecepti()` / `VrniStatusPrijaveRecepti()` | **`Recepti.Login(CertBase64, virCert, institucija)`** / **`Recepti.VrniStatusPrijave()`** | `FormRecept.pas` | Direktno `IKLib.Recepti`. |
| `PripraviPaketReceptov(Paket)` | **`Recepti.PripraviPaketReceptov(paketReceptov)`** | `FormRecept.pas` | Določi centralne ID-je predpisov pred podpisom/oddajo. |
| `OddajPaketReceptov(Paket)` | **`Recepti.OddajPaketReceptov(paketReceptov, podpis)`** | `FormRecept.pas` | Pozor: ob `podpis == null` `IKLib` odpre modalno okno `SignatureForm`! |
| `RazveljaviPaketReceptov(IdPaketa, Razlog)` | `Recepti.VrniPaketReceptov(id, false)` → **`Recepti.RazveljaviPaketReceptov(paket, razlog, podpis)`** | `FormRecept.pas` | Direktno `IKLib.Recepti`. |
| `VrniPaketReceptov(IdPaketa)` | **`Recepti.VrniPaketReceptov(idPaketa, vrniPodpis: false)`** | Pregled paketa receptov | Direktno `IKLib.Recepti`. |
| `SeznamReceptov(PacientZZZSId, IdPaketa)` | V `ROS40` odpira WinForms okno `FrmPaketReceptov`, ki v ozadju kliče **`Recepti.IsciRecepte(filter)`** | `FormRecept.pas` | Na Webu direktno kličemo **`Recepti.IsciRecepte2(filter)`** in prikažemo JSON v Web tabeli! |
| `VizualizacijaPaketaReceptov(IdPaketa)` | `Recepti.VrniPaketReceptov(id, false)` → **`Recepti.VizualizacijaPaketaReceptov(paket)`** (vrne HTML!) | Predogled recepta | V `ROS40` odpira `FrmBrowser`; na Webu vrnemo `r.Vizualizacija` HTML direktno brskalniku! |
| `NaloziSifrant(SifrantTip, DatumZadnjeSpremembe)` | **`Recepti.NaloziSifrant(sifrantTip, datumZadnjeSpremembe)`** | Osveževanje šifrantov (npr. `MagistralniPripravki`) | Direktno `IKLib.Recepti`. |

---

### 3.5. zVEM Kontakti in RDSP FHIR Imenik (`v3IkLib_ZvemC.cs`, `v3IkLib_RDSP.cs`)

| `ROS40` metoda (`ComMclient.*`) | Vir implementacije (`IKLib.dll` vs. lastna ROS C# koda) | Uporaba v Delphi ZIS (`.pas`) | Prenos v Web (`RosEzdravjeApi`) |
| :--- | :--- | :--- | :--- |
| `ZvemPatientContacts` / `Insert` / `Update` / `Delete` / `Activate` / `Confirm` / `Resend` | **Lastna ROS C# REST koda** (`v3IkLib_ZvemC.cs` → `UrlZvemApi/patient/zzzsid/...` z EUeZ Bearer JWT žetonom) | `DialogKontaktniPodatki.pas`, interno v `OddajNovoNapotnico` | Prenesti REST klice v `RosEzdravjeApi` (ali Node.js!); za pridobitev JWT žetona lahko uporabimo kar `IKLib.ZVemConnect.ZagotoviJwtZeton(30)`. |
| `ZvemHealthcareContacts` / `Insert` / `Update` / `Delete` | **Lastna ROS C# REST koda** (`v3IkLib_ZvemC.cs` → `UrlZvemApi/healthcare/...`) | `DialogKontaktniPodatki.pas` | Enako kot zgoraj. |
| `RdspDopolniDelovniNalog(DelovniNalog)` / `RdspXmlPatient(PacientZZZSId)` | **Lastna ROS C# FHIR koda** (`v3IkLib_RDSP.cs` → `UrlAbac` + `UrlRdspApi/Patient|Practitioner|PractitionerRole|Organization`) | `FormNapotnica.pas` | Prenesti v `RosEzdravjeApi`; za SAML → ABAC žeton uporabiti novo metodo `IKLib 3.4.4.0` **`Napotnice.ZagotoviSamlZeton(30)`**. |

---

## 4. Dodatna vrednost prehoda na originalni `IKLib.dll v3.4.4.0` (nove funkcije, ki jih `ROS40` še nima!)

Z direktno uporabo originalnega `IKLib.dll` (`v3.4.4.0`) brez `ROS40` COM vmesnika v Web ZIS takoj pridobimo še že izdelane NIJZ funkcionalnosti, ki v `ROS40` sploh še niso bile ovite:
1. **`NIJZ.eHealth.IK.Interakcije` (Klinična podpora odločanju — ClinicalDecision 2024):**
   - `AnalizaInterakcijZdravilInUcinkovin2(...)` — takojšnje opozorilo zdravniku ob predpisu novega zdravila glede na pacientova obstoječa zdravila.
   - `AnalizaKontraindikacijZdravil2024(...)` in `InterpretacijaKontraindikacijZdravil2024(...)` (nosečnost, dojenje, starost, spol + uradni PDF izpis kontraindikacij).
2. **`NIJZ.eHealth.IK.ZVemConnect.VrniPotrjenOkz(pacientZzzsId)`:**
   - Vpogled v potrjen **Osebni karton zdravil (OKZ)** pacienta.
3. **`ZagotoviSamlZeton(varnostnaRezervaSekunde)` (novost v `3.4.4.0` z dne 06. 10. 2025):**
   - Samodejno osveževanje SAML v3.0 žetona brez podvojene kode `VarnostnaShema.cs`.
4. **`NIJZ.eHealth.IK.Recepti.PregledRevizijskeSlediZaPacienta` / `ZaBpi`:**
   - ZVOP-2 revizijski vpogled v dostope do eReceptov.

---

## 5. Zakaj `IKLib.PodpisiPdfDokument` odpove pri PDF-ju z geslom in kako to pravilno rešimo

### 5.1. Vzrok napake v `IKLib.dll` (preverjeno z refleksijo IL kode `PodpisiPdfDokumentPAdESInt`)
Pregled vseh javnih in privatnih metod razreda `NIJZ.eHealth.IK.DigitalniPodpisi` ter parametrov `PdfPodpisLokacija` in `PdfPodpisIzgled` v `IKLib.dll` (`v3.4.4.0`) potrdi:
1. **`IKLib.dll` NIMA nobenega parametra za geslo PDF dokumenta!**
2. Znotraj privatne metode `PodpisiPdfDokumentPAdESInt` knjižnica uporablja interno zapakiran (`internal`) `iTextSharp.text.pdf.PdfReader` in kliče konstruktor **`new PdfReader(byte[] pdfDokument)` BREZ parametra `byte[] ownerPassword`**.
3. Zato z `IKLib.PodpisiPdfDokument` odpovedo **obe zaporedji**:
   - **Najprej geslo → nato `IKLib.PodpisiPdfDokument`:** notranji `new PdfReader(pdfDokument)` vrže izjemo **`BadPasswordException: PdfReader not opened with owner password`**. *(Dodatna past v obstoječem Delphiju `FormPrilogeObravnav.pas`: klic `ProtectAndEmailPDF(..., LGeslo, '', ...)` pošlje prazen `OwnerPass = ''`, pri čemer šifrirnik nastavi naključno lastniško geslo, brez katerega kasnejši podpis sploh ni dovoljen!)*
   - **Najprej `IKLib.PodpisiPdfDokument` → nato geslo (`PdfPassword`):** naknadno šifriranje spremeni bajte PDF objektov znotraj podpisanega `ByteRange`, zato Adobe Reader ob odprtju z geslom javi **rdečo napako: *»Signature is invalid — Document has been altered or corrupted since it was signed«***.

### 5.2. Pravilna rešitev v `.NET` servisu `RosEzdravjeApi` (`RosPdfCryptoService.cs`)
- **Za PDF brez bralnega gesla (oddaja v NIJZ CRPP):** lahko še naprej uporabljamo `IKLib` `DigitalniPodpisi.PodpisiPdfDokument(...)`.
- **Za PDF z geslom (`UserPassword`, npr. `OS_ZZZSSTEV` za e-pošto pacientu, ali podpis že zaklenjenega PDF-ja):** v `RosEzdravjeApi` uporabimo neposredno odprtokodno `.NET` PDF knjižnico (npr. `iText7` + `BouncyCastle` ali `iTextSharp.LGPLv2.Core`) z istim `X509Certificate2` certifikatom iz Windows Store (`FindByThumbprint`):
  1. **Nov PDF → Šifriranje + PAdES podpis v ENEM koraku (*Single-Pass*):**
     - Na `PdfSigner` / `PdfStamper.CreateSignature` pred klicem `SignDetached(..., CryptoStandard.CADES)` nastavimo `SetStandardEncryption(userPassBytes, ownerPassBytes, ALLOW_PRINTING, ENCRYPTION_AES_128 / AES_256)` (kjer je `ownerPassBytes` vedno eksplicitno določen, nikoli prazen!).
     - Knjižnica najprej zašifrira PDF tokove (razen `/Contents` PKCS#7 bloka po ISO 32000-1 §12.8.1) in izračuna PAdES podpis nad končnimi šifriranimi bajti.
  2. **Že zaklenjen PDF → PAdES podpis v `AppendMode` (`SignPasswordProtectedPdf`):**
     - Dokument odpremo **z znanim `OwnerPassword`** (`new ReaderProperties().SetPassword(ownerPassBytes)` oz. `new PdfReader(pdfBytes, ownerPassBytes)`) in podpisovalnik zaženemo v **`UseAppendMode()` (`append = true`)**.
     - Rezultat v obeh primerih: PDF ob odprtju zahteva geslo (`UserPassword`), po vpisu gesla pa Adobe Reader prikaže **zeleno kljukico (100 % veljaven PAdES digitalni podpis)**!
