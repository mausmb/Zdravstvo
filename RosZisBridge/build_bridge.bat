@echo off
setlocal
cd /d "%~dp0"

echo ==============================================================
echo   ROS ZIS Bridge - Prevajanje (Win32 x86 + .NET 4.x In-Proc)
echo   Izvorna koda: %~dp0
echo   Izhodna mapa: %~dp0bin
echo ==============================================================

if not exist "%~dp0bin" mkdir "%~dp0bin"
if not exist "%~dp0bin\dcu" mkdir "%~dp0bin\dcu"

:: 1. Kopiraj runtime DLL-je (IHIS2, IKLib, Worldline timapi) v lokalni bin\
set "IHIS_SRC=C:\GeminiCli\Zdravstvo\Delphi\delphap3\ihis2\Win32\Debug"
set "IKLIB_SRC=C:\GeminiCli\Zdravstvo\IKLIB\IKLib_original"
set "WL_SRC=C:\GeminiCli\Delphi\WorldLine\Win32\Release"

if exist "%IHIS_SRC%\IHIS2_32.dll" (
    copy /Y "%IHIS_SRC%\IHIS2_32.dll" "%~dp0bin\IHIS2.dll" >nul
    copy /Y "%IHIS_SRC%\HCardInterface_32.dll" "%~dp0bin\HCardInterface.dll" >nul
    copy /Y "%IHIS_SRC%\IHIS2config.xml" "%~dp0bin\" >nul
    if exist "%IHIS_SRC%\SampleGUI_32.exe" copy /Y "%IHIS_SRC%\SampleGUI_32.exe" "%~dp0bin\SampleGUI.exe" >nul
    if exist "%IHIS_SRC%\SampleGUIConfig.xml" copy /Y "%IHIS_SRC%\SampleGUIConfig.xml" "%~dp0bin\" >nul
    echo [1/4] 32-bitni IHIS2_32.dll + HCardInterface_32.dll kopirana v bin\IHIS2.dll
) else if exist "%IHIS_SRC%\IHIS2.dll" (
    copy /Y "%IHIS_SRC%\IHIS2.dll" "%~dp0bin\" >nul
    copy /Y "%IHIS_SRC%\HCardInterface.dll" "%~dp0bin\" >nul
    copy /Y "%IHIS_SRC%\IHIS2config.xml" "%~dp0bin\" >nul
    echo [1/4] IHIS2.dll + HCardInterface.dll kopirana v bin\
) else (
    echo [OPOZORILO] IHIS2.dll ni najden na %IHIS_SRC%
)

if exist "%IKLIB_SRC%\IKLib.dll" (
    copy /Y "%IKLIB_SRC%\IKLib.dll" "%~dp0bin\" >nul
    powershell -NoProfile -Command "Unblock-File -Path '%~dp0bin\IKLib.dll' -ErrorAction SilentlyContinue"
    echo [1/4] IKLib.dll ^(v3.4.4.0^) kopiran in odblokiran v bin\
) else (
    echo [NAPAKA] IKLib.dll ni najden na %IKLIB_SRC%
    exit /b 1
)

if exist "%WL_SRC%\timapi.dll" (
    copy /Y "%WL_SRC%\timapi.dll" "%~dp0bin\" >nul
    echo [1/4] Worldline timapi.dll kopiran v bin\
) else (
    echo [OPOZORILO] timapi.dll ni najden na %WL_SRC%
)

if not exist "%~dp0bin\RosZisBridge.ini" (
    copy /Y "%~dp0RosZisBridge.template.ini" "%~dp0bin\RosZisBridge.ini" >nul
)

:: 2. Generiraj razvojni self-signed .p12 certifikat v bin\ (izkljucen iz Gita!), ce se ne obstaja
if not exist "%~dp0bin\dev-test-cert.p12" (
    echo [2/4] Generiranje lokalnega razvojnega PAdES test certifikata v bin\dev-test-cert.p12 ...
    powershell -NoProfile -ExecutionPolicy Bypass -Command "$cert = New-SelfSignedCertificate -Subject 'CN=ROS Web ZIS Dev Test Podpisnik, O=ROS d.o.o., C=SI' -CertStoreLocation 'Cert:\CurrentUser\My' -Provider 'Microsoft Enhanced RSA and AES Cryptographic Provider' -KeyExportPolicy Exportable -KeySpec Signature -KeyLength 2048 -HashAlgorithm SHA256 -NotAfter (Get-Date).AddYears(3); $pwd = ConvertTo-SecureString -String 'RosDevTest2026!' -Force -AsPlainText; Export-PfxCertificate -Cert $cert -FilePath '%~dp0bin\dev-test-cert.p12' -Password $pwd | Out-Null; Remove-Item -Path ('Cert:\CurrentUser\My\' + $cert.Thumbprint) -Force -ErrorAction SilentlyContinue"
) else (
    echo [2/4] Lokalni razvojni certifikat bin\dev-test-cert.p12 ze obstaja.
)

:: 3. Prevedi C# in-proc adapter RosIkBridge.dll (x86 .NET Framework 4.x, brez RegAsm!)
set "CSC_EXE=C:\Windows\Microsoft.NET\Framework\v4.0.30319\csc.exe"
if not exist "%CSC_EXE%" (
    echo [NAPAKA] csc.exe ni najden na %CSC_EXE%
    exit /b 1
)
echo [3/4] Prevajanje dotnet\RosIkBridge.cs -^> bin\RosIkBridge.dll (x86) ...
"%CSC_EXE%" /nologo /target:library /platform:x86 /optimize+ /r:System.Web.Extensions.dll /r:"%~dp0bin\IKLib.dll" /out:"%~dp0bin\RosIkBridge.dll" "%~dp0dotnet\RosIkBridge.cs"
if errorlevel 1 (
    echo [NAPAKA] Prevajanje RosIkBridge.cs ni uspelo!
    exit /b 1
)

:: 4. Prevedi 32-bitni Delphi most RosZisBridge.exe (z rsvars.bat in Autopilot podporo)
set "BDS_DIR=C:\Program Files (x86)\Embarcadero\Studio\23.0"
if not exist "%BDS_DIR%\bin\dcc32.exe" set "BDS_DIR=C:\Program Files (x86)\Embarcadero\Studio\37.0"
if not exist "%BDS_DIR%\bin\dcc32.exe" (
    echo [NAPAKA] Delphi dcc32.exe ni najden!
    exit /b 1
)

call "%BDS_DIR%\bin\rsvars.bat" >nul 2>&1
set "AUTOPILOT_SRC=C:\GeminiCli\Delphi\Autopilot-for-Delphi-main\Source\Bridge"
set "EXTRA_DEF="
set "EXTRA_UNIT="
if exist "%AUTOPILOT_SRC%\Autopilot.Bridge.Vcl.pas" (
    set "EXTRA_DEF=-DAUTOPILOT"
    set "EXTRA_UNIT=-U"%AUTOPILOT_SRC%""
)

echo [4/4] Prevajanje RosZisBridge.dpr -^> bin\RosZisBridge.exe (Delphi Win32) ...
"%BDS_DIR%\bin\dcc32.exe" -B -Q -$O- -$W+ --codepage:1250 -NS"Winapi;System.Win;Data.Win;Datasnap.Win;Web.Win;Soap.Win;Xml.Win;Bde;System;Xml;Data;Datasnap;Web;Soap;Vcl;Vcl.Imaging;Vcl.Touch;Vcl.Samples;Vcl.Shell" %EXTRA_DEF% -E"%~dp0bin" -N0"%~dp0bin\dcu" -U"%BDS_DIR%\lib\Win32\release;%~dp0;%~dp0pos_payten;%~dp0pos_worldline" %EXTRA_UNIT% "%~dp0RosZisBridge.dpr"
if errorlevel 1 (
    echo [NAPAKA] Prevajanje RosZisBridge.dpr ni uspelo!
    exit /b 1
)

echo ==============================================================
echo   [USPEH] Prevedeno: %~dp0bin\RosZisBridge.exe
echo ==============================================================
exit /b 0
