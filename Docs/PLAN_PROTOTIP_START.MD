# ŠTARTNI IZVEDBENI NAČRT — Prototip `C:\GeminiCli\Zdravstvo` (`ROS Web ZIS` + `RosZisBridge.exe` + TCP/IP POS)

> **Status:** ✅ Štartni prototip izdelan in stestiran (`T1`–`T8` PASS, 29. 12. 2026) — aktualno stanje in iztočnice za nadaljevanje so v [STANJE_IN_NADALJEVANJE.MD](file:///C:/GeminiCli/Zdravstvo/Docs/STANJE_IN_NADALJEVANJE.MD)  
> **Datum:** 29. 12. 2026  
> **GitHub repozitorij:** `https://github.com/mausmb/Zdravstvo.git` *(preverjeno prazen in avtenticiran prek Windows GCM — pripravljen na začetni `main` push)*  
> **Povezana dokumentacija v `C:\GeminiCli\Zdravstvo\Docs\`:**
> - [SPECIFIKACIJA_ZIS_DELPHI_WEB.MD](file:///C:/GeminiCli/Zdravstvo/Docs/SPECIFIKACIJA_ZIS_DELPHI_WEB.MD) — Celovit popis vseh procesov, form, dialogov, SQL tabel in 20 invariant Delphi ZIS (`delphap3`) in Čakalne knjige (`delphap7_marjan`) po strukturi `TMainMenu` + 9-fazni načrt *per partes*
> - [ZISWWEB.MD](file:///C:/GeminiCli/Zdravstvo/Docs/ZISWWEB.MD) — Pilotska arhitektura (`RosZisBridge.exe`, dvojni STT narek/diktafon, TipTap HTML urejevalnik + PDF/A + PAdES)
> - [ZISWWEB_IKLIB_ANALIZA.MD](file:///C:/GeminiCli/Zdravstvo/Docs/ZISWWEB_IKLIB_ANALIZA.MD) — Analiza originalnega `IKLib.dll` (`v3.4.4.0`) proti `ROS40.dll` in rešitev podpisovanja PDF z geslom

---

## 0. Potrjena izhodišča (AD 1 – AD 3) in preverjeni parametri okolja

1. **AD 1 — Podatkovne baze (`DBRECEPC` in `DBZDR` / `DBZDRAVSTVO`):**
   - **Oracle (`192.168.3.21:1521`, TNS `ROS`, `NLS_LANG=SLOVENIAN_SLOVENIA.EE8MSWIN1250`) — PREVERJENO DELUJE:**
     - **`DBRECEPC`**: uporabnik `RCPS` (že delujoča konfiguracija iz `GdprObdelave\config\config.json`).
     - **`DBZDR` (`DBZDRAVSTVO`)**:
       - **`ZDR1MATEJ`** (geslo enako uporabniku z malimi črkami) — **preverjeno deluje**: `862` tabel, `5.031` zapisov v `OBRAVNAV`, `859` zapisov v `CAKALNA_KNJIGA` *(privzeta prednastavitev za prototip)*.
       - **`ZDR0MATEJ`** (geslo enako uporabniku z malimi črkami) — **preverjeno deluje**: `747` tabel, `4.766` zapisov v `OBRAVNAV`, `431` zapisov v `CAKALNA_KNJIGA` *(alternativna testna shema)*.
   - **MS SQL (`192.168.3.9:1433`) — TCP vrata `1433` so odprta in dosegljiva:**
     - Podprto prek istega `/setup` zaslona v Web aplikaciji (preklop `ORACLE` ↔ `MSSQL` ali mešano).
2. **AD 2 — Dodeljena TCP vrata (izven območja `3000–3099` obstoječih ERP Web aplikacij):**
   - *(Opomba: vrata `3050` so na tem računalniku dejansko **zasedena** s servisom Firebird/InterBase `gds_db`, ki se namesti ob Embarcadero RAD Studio!)*
   - **`4100`** (`http://localhost:4100`) — **`ROS Web Zdravstvo (ZIS Prototip)`** *(preverjeno prosta vrata, jasno ločena od ERP serije `3000–3045`)*.
   - **`17443`** (`http://127.0.0.1:17443`) — Lokalni 32-bitni Delphi most **`RosZisBridge.exe`** *(preverjeno prosta vrata)*.
   - **`18250`** (`127.0.0.1:18250`) — Vgrajeni lokalni **Payten ECR250a TCP/IP simulator** znotraj `RosZisBridge.exe` *(preverjeno prosta vrata)*.
3. **AD 3 — Testni certifikat `.p12` in podpisovanje:**
   - Geslo za priloženi `sitest-ca 2900202112004 - Ros ZdravnikSpecialist.p12` bo urejeno naknadno za žive NIJZ/ZZZS TEST klice.
   - Da lokalni preizkus **PAdES podpisa PDF + zaščite PDF z geslom** ter **XML podpisa** deluje takoj na tem računalniku brez čakanja, bo zagonska skripta v lokalni `RosZisBridge\bin\` (izključen iz Gita!) samodejno generirala razvojni self-signed `.p12` testni certifikat z znanim testnim geslom, v UI pa bo možna poljubna izbira poti do `.p12` datoteke in gesla.

---

## 1. Arhitektura štartnega prototipa in ciljna struktura direktorijev

```mermaid
flowchart LR
  subgraph Workstation["Delovna postaja (Brskalnik + RosZisBridge.exe Win32)"]
    UI["Brskalnik (ZIS Web Prototip :4100)<br/>4 diagnostični zavihki: DB, IHIS2, IKLib/PDF, POS"]
    Bridge["RosZisBridge.exe (Delphi 12 Win32)<br/>http://127.0.0.1:17443 + Tray / Diagnostično okno"]
    IHIS["IHIS2.dll + HCardInterface.dll<br/>(ZZZS On-line & KZZ/PK)"]
    IK["RosIkBridge.dll (.NET 4.8 x86 in-proc CLR)<br/>→ originalni IKLib.dll v3.4.4.0<br/>(brez RegAsm + PDF podpis z geslom)"]
    Payten["uEcrTransport / uEcrProtocol<br/>(Payten250a čisti Delphi TCP/IP + Loopback Sim :18250)"]
    WL["TimLogic / TimApi.pas → timapi.dll<br/>(Worldline SIX TCP/IP)"]

    UI <-->|"PNA CORS + X-Ros-Bridge-Token"| Bridge
    Bridge --> IHIS
    Bridge --> IK
    Bridge --> Payten
    Bridge --> WL
  end

  subgraph Server["Node.js Strežnik (C:\GeminiCli\Zdravstvo)"]
    NodeApp["ROS Web Zdravstvo (:4100)<br/>@ros/core + @ros/skupni + @ros/ui-assets"]
    Ora[("Oracle 192.168.3.21:1521 (ROS)<br/>EE8MSWIN1250<br/>DBRECEPC (RCPS) + DBZDR (ZDR1MATEJ / ZDR0MATEJ)")]
    MsSql[("MS SQL 192.168.3.9:1433<br/>Windows-1250<br/>DBRECEPC + DBZDR")]

    UI <-->|"HTTP / HTMX / JSON"| NodeApp
    NodeApp --> Ora
    NodeApp --> MsSql
  end

  Payten <-->|"TCP/IP LAN"| Pos1["Payten / Ingenico POS"]
  WL <-->|"TCP/IP LAN"| Pos2["Worldline POS"]
```

### Ciljna struktura v `C:\GeminiCli\Zdravstvo` (kaj gre na GitHub in kaj NE)

```text
C:\GeminiCli\Zdravstvo\
├── Delphi\                      # ❌ NE GRE V GIT (klon DelphiZIS_DiskD, 14.285 datotek + lastni .git)
├── IKLIB\                       # ❌ NE GRE V GIT (binarni IKLib.dll 10.6 MB + referenčni ROS40)
├── Docs\                        # ✅ GRE V GIT (SPECIFIKACIJA_ZIS_DELPHI_WEB.MD, ZISWWEB.MD, ZISWWEB_IKLIB_ANALIZA.MD, PLAN_PROTOTIP_START.MD)
├── RosZisBridge\                # ✅ GRE V GIT — EDINA Delphi (+ C# in-proc adapter) izvorna koda!
│   ├── RosZisBridge.dpr         # Win32 VCL + Tray + Indy TIdHTTPServer (127.0.0.1:17443)
│   ├── uFrmBridgeDiag.pas/.dfm  # Diagnostično VCL okno (živi log klicev, statusi DLL-jev, ročni testni gumbi, Autopilot-ready)
│   ├── uBridgeHttpServer.pas    # PNA CORS glave, HMAC X-Ros-Bridge-Token validacija, JSON routing
│   ├── uBridgeConfig.pas        # Branje RosZisBridge.ini (poti do DLL-jev, IP/port POS terminalov, dovoljeni Origin)
│   ├── uBridgeIhis2.pas         # Dinamični LoadLibrary IHIS2.dll (VerifySystem, ListCertificates, SignXML, Login, GetKZZ, GetData + Sim)
│   ├── uBridgeIkLib.pas         # In-process .NET 4 CLR gostovanje (MSCorEE.dll BREZ RegAsm!) → kliče RosIkBridge.dll → IKLib.dll
│   ├── uBridgePosPayten.pas     # TCP/IP POS Payten ECR250a + vgrajen lokalni TCP ECR Simulator (127.0.0.1:18250)
│   ├── uBridgePosWorldline.pas  # TCP/IP POS Worldline TIM API (dinamični timapi.dll prek TimApi.pas / TimLogic.pas)
│   ├── pos_payten\              # Čiste protokolarne enote iz Payten250a (uEcrConsts, uEcrTransport, uEcrProtocol, uEmvUtils — brez DB/VCL)
│   ├── pos_worldline\           # Čiste protokolarne enote iz WorldLine (TimApi.pas, TimLogic.pas — brez VCL FormMain)
│   ├── dotnet\RosIkBridge.cs    # Tanek C# x86 most nad originalnim IKLib.dll + iTextSharp PAdES podpis PDF z geslom
│   ├── RosZisBridge.template.ini
│   ├── build_bridge.bat         # Avtomatski build (csc.exe x86 + dcc32.exe) + kopiranje DLL-jev v RosZisBridge\bin\
│   └── bin\                     # ❌ NE GRE V GIT (prevedeni RosZisBridge.exe + kopirani IHIS2.dll, IKLib.dll, timapi.dll, test .p12, logi)
├── config\                      # ✅ config.template.json GRE V GIT | ❌ config.json in sessions/ NE GRETA V GIT
├── src\                         # ✅ GRE V GIT (Node.js Express strežnik :4100, DBZDR+DBRECEPC, Bridge token & testni API-ji)
├── views\                       # ✅ GRE V GIT (EJS predloge po UI_STANDARDI.md: gumbi levo zgoraj, F2, ros-grid-filter, dd.mm.yyyy)
├── tests\                       # ✅ GRE V GIT (avtomatski node:test enotni in integracijski testi Web ↔ Bridge ↔ DB)
├── scripts\                     # ✅ GRE V GIT (zagonske in diagnostične skripte)
├── dev_zdravstvo.bat            # ✅ GRE V GIT (lokalni zagon na :4100 z NLS_LANG=SLOVENIAN_SLOVENIA.EE8MSWIN1250)
├── git_commit.bat               # ✅ GRE V GIT (prilagojen za https://github.com/mausmb/Zdravstvo.git)
├── git_pull.bat                 # ✅ GRE V GIT
├── .gitignore                   # ✅ GRE V GIT (stroga zaščita /Delphi/, /IKLIB/, bin/, *.exe, *.dll, *.dcu, config.json)
├── .gitattributes               # ✅ GRE V GIT (ohranitev Windows-1250 brez BOM za RosZisBridge/*.pas, *.dfm, *.dpr)
├── PLAN_PROTOTIP_START.MD       # ✅ GRE V GIT
├── SPECIFIKACIJA_ZIS_DELPHI_WEB.MD # ✅ GRE V GIT
└── package.json                 # ✅ GRE V GIT
```

---

## 2. Podrobna zasnova po vseh 5 zahtevanih točkah

### Točka 1: TCP/IP povezava na POS terminale (`Payten250a` in `WorldLine TIM API`)
Oba POS protokola vključimo v **`RosZisBridge.exe`** pod enotnim REST vmesnikom `/api/pos/*` (z nitnim zaklepanjem `TCriticalSection` po terminalu):

1. **Payten / Ingenico ECR250a (`C:\GeminiCli\Delphi\Payten250a`):**
   - Prevzamemo čisto TCP/IP jedro (`uEcrConsts.pas`, `uEcrTransport.pas` z `TTcpTransport` Indy `TIdTCPClient`, `uEcrProtocol.pas`, `uEmvUtils.pas`), očiščeno VCL modalnih oken in direktnega FireDAC pisanja v `SLIP_EMA` (vse polja za `SLIP_EMA` in `RACUNI_PLACILA` most vrne v JSON obliki Web aplikaciji).
   - **Vgrajen lokalni TCP ECR250a Loopback Simulator (`uEcrMockServer.pas`, `127.0.0.1:18250`):** Posluša na pravem lokalnem TCP socketu po binarnem ECR250a protokolu (`STX`/`ETX`/`LRC`/`ACK`), kar omogoča 100-% realen preizkus `TTcpTransport` + `uEcrProtocol` brez fizičnega terminala.
2. **Worldline / SIX TIM API (`C:\GeminiCli\Delphi\WorldLine`):**
   - Prevzamemo `TimApi.pas` in `TimLogic.pas` (`TTimController`), ki dinamično nalagata 32-bitni **`timapi.dll`** (`30,3 MB`, iz `C:\GeminiCli\Delphi\WorldLine\Win32\Release\timapi.dll`) in komunicirata prek TCP/IP (`IpAddress:Port`).
   - Metode: `IsDllLoaded`, `GetTerminalState`, `Connect`/`Disconnect`, `Purchase(Amount, InvoiceNum)`, `Reversal(Amount, OrigRef, OrigSeq)`, `Credit`, `DailyClosing`, `Cancel` + simulacijski način za UI testiranje.
3. **REST končne točke na `RosZisBridge.exe`:**
   - `GET /api/pos/status` — stanje `Payten` simulatorja in `Worldline` `timapi.dll` (`IsDllLoaded`, konfigurirani IP:Port).
   - `POST /api/pos/payten/transaction` — `{ host, port, transType: '1'|'10', amount, reference, cashierId, useSimulator }` → vrne `{ success, companyName, cardNumber, transactionNumber, rrn, authCode, outputAmount, tipAmount, slipText, rawError }`.
   - `POST /api/pos/worldline/transaction` — `{ posId, host, port, action: 'purchase'|'reversal'|'state'|'closing'|'cancel', amount, invoiceNum, origRef, origSeq, useSimulator }` → vrne JSON iz `TTimResult` (`merchantReceipt`, `customerReceipt`, `acqRef`, `authCode`, `cardName`, `cardNumber`, `transRef`, `transSeq`).

---

### Točka 2: Delphi aplikacija `RosZisBridge.exe` (`127.0.0.1:17443`) za `IHIS2.dll` in `IKLib.dll`
1. **32-bitna Delphi 12 aplikacija (`RosZisBridge.dpr`, kodna tabela izvorne kode Windows-1250 brez BOM):**
   - Sistemska ikona `TTrayIcon` + **diagnostično VCL okno (`uFrmBridgeDiag`)** z živim dnevnikom HTTP klicev, statusnimi indikatorji vseh 4 modulov (`IHIS2`, `IKLib`, `Payten`, `Worldline`) in gumbi za lokalni self-test (združljivo tudi z Autopilot za Delphi).
   - `TIdHTTPServer` vezan izključno na `127.0.0.1:17443`, PNA CORS (`Access-Control-Allow-Origin`, `Access-Control-Allow-Private-Network: true`) in preverjanje kratkoživega HMAC žetona `X-Ros-Bridge-Token`.
2. **ZZZS On-line `IHIS2.dll` (`C:\GeminiCli\Zdravstvo\Delphi\delphap3\ihis2\Win32\Debug`):**
   - `build_bridge.bat` v `RosZisBridge\bin\` kopira `IHIS2.dll`, `HCardInterface.dll`, `IHIS2config.xml`, `SampleGUI.exe` in `SampleGUIConfig.xml`.
   - `uBridgeIhis2.pas` dinamično veže `IHIS2.dll` (`cdecl`, UTF-16 `PWideChar` dvojni klic):
     - `GET /api/ihis/status`, `POST /api/ihis/verify-system`, `GET /api/ihis/certificates`, `POST /api/ihis/sign-xml`, `POST /api/ihis/login-pk`, `POST /api/ihis/logout-pk`, `POST /api/ihis/read-kzz` (`simulate: true/false`).
3. **NIJZ eZdravje `IKLib.dll` (`C:\GeminiCli\Zdravstvo\IKLIB\IKLib_original\IKLib.dll` `v3.4.4.0`) — in-process CLR BREZ `RegAsm`:**
   - `uBridgeIkLib.pas` prek Windows `MSCorEE.dll` (`CLRCreateInstance` → `ICLRRuntimeHost.ExecuteInDefaultAppDomain`) v isti 32-bitni proces naloži `.NET Framework 4.x` in naš C# adapter `RosIkBridge.dll` (`dotnet\RosIkBridge.cs`, preveden s `csc.exe /platform:x86 /r:IKLib.dll`).
   - Brez `RegAsm` registracije, 1 sam `.exe` proces, poln dostop do originalnega `IKLib.dll` in **vgrajen popravek za PAdES podpisovanje PDF dokumenta z geslom** (`ownerPassword` + `append: true`).
   - Končne točke: `GET /api/iklib/status`, `POST /api/iklib/sign-pdf` (podpira 3 načine: samo podpis, samo geslo, **podpis + geslo**), `POST /api/iklib/varnostna-shema/check`.

---

### Točka 3: Testno-prototipna Web aplikacija (`C:\GeminiCli\Zdravstvo`, vrata `:4100`) nad `ros-node-shared`
1. **Dopolnitev `C:\GeminiCli\ros-node-shared\packages\core` (brez podvajanja):**
   - V `dbManager.js` in `localConfig.js` dodamo logični pool **`DBZDR`** (z aliasom **`DBZDRAVSTVO`** → `DBZDR`) ter odpravimo tihi fallback `getPool('DBZDR')` na `DBRECEPC`, ko je `DBZDR` eksplicitno zahtevan.
2. **Skladnost z vsemi ROS Web standardi (`SKILLS.md` & `UI_STANDARDI.md`):**
   - `createSharedAuthRoutes` (`sharedLogin.ejs`, `BCrypt` NFKC nad `DBRECEPC.OSEBJE`), `FileSessionStore` + Keep-Alive, `readinessService` (*"Nalaganje aplikacije…"*), `securityMiddleware`, `errorHandler`,
   - `privilegeService` z **`allowMenuSync: false` / `autoSyncMenus: false`** (stroga varnostna pavza pisanja v `PRIORITETE_PROJEKTOV`!),
   - UI standardi: gumbi **levo zgoraj (`justify-start`)**, gridi z `data-grid-filter="true"`, datumi `data-ros-date="true"` (`dd.mm.yyyy`), F2 iskalnik prek `@ros/skupni` `sharedF2LookupModal.ejs`, dialogi `uiDialogs.ejs` in `RosDirtyGuard`.
3. **4 interaktivni testni zavihki v Web prototipu (`http://localhost:4100`):**
   - **Zavihek 1 — Baze podatkov (`DBRECEPC`=`RCPS` & `DBZDR`=`ZDR1MATEJ`/`ZDR0MATEJ`, Oracle & MS SQL):** status obeh poolov, test šumnikov `EE8MSWIN1250`, F2 iskalnik pacienta v `DBRECEPC.GOST` ter filtrirni pregledi `DBZDR.OBRAVNAV`, `STORITVE`, `DEL_MEST`, `CAKALNA_KNJIGA` in `CK_INI`.
   - **Zavihek 2 — ZZZS `IHIS2.dll` prek `RosZisBridge.exe`:** preverjanje mostu (`X-Ros-Bridge-Token`), `VerifySystem`, seznam certifikatov, podpis XML `<ONL>`, branje KZZ (v živo / simulacija) + takojšnje iskanje pacienta po `ZZZSSTEV` v `DBRECEPC.GOST`.
   - **Zavihek 3 — NIJZ `IKLib.dll` & PDF izvid (podpis + geslo):** generiranje testnega HTML → PDF izvida za izbranega pacienta/obravnavo iz `ZDR1MATEJ` in klic `/api/iklib/sign-pdf` v vseh 3 režimih (*PAdES podpis*, *zaščita z geslom*, ***PAdES podpis + zaščita z geslom***) s prenosom/ogledom PDF.
   - **Zavihek 4 — POS Terminala TCP/IP (`Payten ECR250a` & `Worldline TIM API`):** izbira protokola, IP:Port (oz. lokalni simulator `:18250`), znesek, referenca, akcije `Nakup`, `Storno`, `Status terminala` in izpis POS slipa.

---

### Točka 4: Stanje na tem računalniku (kaj ŽE IMAMO vs. kaj MANJKA) in testni scenariji

#### A. Preverjeno stanje na tem računalniku

| Področje | ŽE IMAMO na tem računalniku (preverjeno ✅) | ŠE MANJKA za kasnejše žive strojne / B2B teste (⚠️) |
| :--- | :--- | :--- |
| **Prevajalniki & Node** | ✅ Delphi 12 (`Studio\23.0`) `dcc32.exe` + `rsvars.bat` + `tlibimp.exe`<br>✅ `.NET Framework 4.x x86` `csc.exe` + `.NET SDK`<br>✅ Node.js `v24.16.0` + `C:\GeminiCli\ros-node-shared` | Nič — celotno razvojno okolje je pripravljeno. |
| **Oracle `DBRECEPC` & `DBZDR`** | ✅ Oracle 64-bit IC `19_24` + 32-bit `19.0.0` + `tnsnames.ora`<br>✅ `ROS` (`192.168.3.21:1521`): **`RCPS`**, **`ZDR1MATEJ` (862 tabel, 5.031 obravnav)** in **`ZDR0MATEJ` (747 tabel, 4.766 obravnav)** preverjeno delujejo! | Nič za Oracle! |
| **MS SQL `DBRECEPC` & `DBZDR`** | ✅ Strežnik `192.168.3.9:1433` je omrežno dosegljiv (`TCP 1433` odprt) + `mssql` gonilnik je v `ros-node-shared` | ⚠️ Uporabniško ime, geslo in imeni baz za MS SQL (`192.168.3.9:1433`) — vpiševa jih skozi `/setup`, ko boš želel preizkusiti še MS SQL preklop. |
| **ZZZS `IHIS2.dll` & KZZ** | ✅ `IHIS2.dll`, `HCardInterface.dll`, `IHIS2config.xml` (`testSystem=true`), `SampleGUI.exe` | ⚠️ Fizični USB čitalec kartic trenutno ni priklopljen (`SmartCardReader` prazen, `SCardSvr` ustavljen) in ni vstavljene PK/KZZ kartice *(do priklopa čitalca testirava nalaganje DLL, `VerifySystem`, XML podpis in KZZ simulacijo)*. |
| **NIJZ `IKLib.dll` & `.p12`** | ✅ Originalni `IKLib.dll` (`v3.4.4.0`) + `IKLib.tlb` + datoteka `sitest-ca ... Ros ZdravnikSpecialist.p12` | ⚠️ Geslo za `sitest-ca ... .p12` (urediš naknadno za živi NIJZ TEST SAML klic; za lokalni PAdES podpis PDF + geslo skripta ustvari razvojni testni `.p12`). |
| **POS `Payten` & `Worldline`** | ✅ Polna Delphi TCP/IP koda `Payten250a` in `WorldLine` + `timapi.dll` (`30,3 MB`) | ⚠️ Fizični POS terminal na LAN `192.168.3.x` *(do priklopa terminala testirava čez vgrajeni TCP ECR250a simulator `:18250` in Worldline `timapi.dll` init/mock)*. |

#### B. Testni scenariji (`T1` – `T8`)
- **`T1` (Dual-DB `EE8MSWIN1250`):** Sočasno branje `DBRECEPC` (`RCPS.GOST`, `OSEBJE`) in `DBZDR` (`ZDR1MATEJ.OBRAVNAV`, `STORITVE`, `CAKALNA_KNJIGA`, `CK_INI`) s preverjanjem šumnikov `čšžČŠŽ` in preklopa `ZDR1MATEJ` ↔ `ZDR0MATEJ` (ter MS SQL pripravljenosti v `/setup`).
- **`T2` (Varnost mostu):** Zavrnitev klica brez `X-Ros-Bridge-Token` (`401`) in uspešen PNA CORS klic iz `:4100` na `127.0.0.1:17443` z veljavnim žetonom (`200`).
- **`T3` (`IHIS2.dll`):** Preverjanje `IHIS2.dll` statusa, `VerifySystem`, podpis `<ONL>` XML elementa in simulirano/živo branje KZZ s povezavo na `RCPS.GOST`.
- **`T4` (`IKLib.dll` + PDF podpis z geslom):** Generiranje PDF izvida iz realne obravnave v `ZDR1MATEJ` ter preizkus vseh 3 načinov (*samo PAdES podpis*, *samo geslo*, ***PAdES podpis + zaščita PDF z geslom***).
- **`T5` (Payten ECR250a TCP/IP Loopback):** Polni binarni TCP `STX/ETX/LRC/ACK` nakup in storno prek `:18250` simulatorja in izpis slipa v Web UI.
- **`T6` (Worldline `timapi.dll`):** Nalaganje `timapi.dll`, preverjanje čistega timeouta ob nedosegljivem IP-ju brez blokade strežnika in simuliran nakup.
- **`T7` (`npm test` + Autopilot):** Avtomatski `node:test` E2E nabor za Web in `RosZisBridge.exe`.
- **`T8` (Git varnostni pregled):** Potrditev z `git status`, da `/Delphi/`, `/IKLIB/`, `RosZisBridge/bin/`, `*.exe`, `*.dll`, `node_modules/` in `config/config.json` niso vključeni v commit.

---

### Točka 5: Git skripti (`git_commit.bat`, `git_pull.bat`, `.gitignore`, `.gitattributes`) za `https://github.com/mausmb/Zdravstvo`
1. **`.gitignore`:** Strogo izključi `/Delphi/` (14.285 legacy datotek + gnezdeni `.git`), `/IKLIB/`, `RosZisBridge/bin/`, `RosZisBridge/Win32/`, vse prevedene datoteke (`*.exe`, `*.dll`, `*.tlb`, `*.dcu`, `*.dcp`, `*.bpl`, `*.map`, `*.local`, `*.identcache`), certifikate (`*.p12`, `*.pfx`), `node_modules/`, `config/config.json`, `sessions/` in `.env`, medtem ko **sledi** vsej izvorni kodi `RosZisBridge/` (`.dpr`, `.dproj`, `.pas`, `.dfm`, `.cs`, `.bat`, `*.template.ini`), Web aplikaciji (`src/`, `views/`, `tests/`, `scripts/`, `config/config.template.json`) in dokumentaciji (`Docs/`, `*.MD`).
2. **`.gitattributes`:** Varuje `Windows-1250` / `CRLF` brez UTF-8 BOM na `RosZisBridge/*.pas`, `*.dfm`, `*.dpr`.
3. **`git_commit.bat` & `git_pull.bat`:** Vezana na `https://github.com/mausmb/Zdravstvo.git` (`main`), z dvojno varovalko `git add -A -- . ":!Delphi" ":!delphi" ":!IKLIB" ":!iklib" ":!RosZisBridge/bin"` in `git reset HEAD -- Delphi IKLIB RosZisBridge/bin`.

---

## 3. Zaporedje izvedbe ob odprtju projekta `C:\GeminiCli\Zdravstvo`

1. **Korak 1:** Nadgradnja `C:\GeminiCli\ros-node-shared\packages\core` (`DBZDR` / `DBZDRAVSTVO` pool podpora brez tihega fallbacka na `DBRECEPC`) + enotni test.
2. **Korak 2:** Izdelava in prevajanje `C:\GeminiCli\Zdravstvo\RosZisBridge\RosZisBridge.exe` (`IHIS2.dll`, in-proc `IKLib.dll` + PDF podpis z geslom, `Payten250a` TCP/IP + simulator `:18250`, `Worldline` `timapi.dll` TCP/IP) na `127.0.0.1:17443`.
3. **Korak 3:** Postavitev Web prototipa v `C:\GeminiCli\Zdravstvo` na vratih **`:4100`** (`DBRECEPC`=`RCPS` + `DBZDR`=`ZDR1MATEJ` na Oraclu `ROS` + podpora za MS SQL v `/setup`) s 4 diagnostičnimi zavihki.
4. **Korak 4:** Izvedba testov `T1`–`T8` (`npm test` + živi testi proti `ROS` in `RosZisBridge.exe`).
5. **Korak 5:** Priprava `.gitignore`, `.gitattributes`, `git_commit.bat` in `git_pull.bat` ter suhi preizkus za prvi push na `https://github.com/mausmb/Zdravstvo.git`.
