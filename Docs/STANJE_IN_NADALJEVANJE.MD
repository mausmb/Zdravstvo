# STANJE PROJEKTA IN IZTOČNICE ZA NADALJEVANJE — `C:\GeminiCli\Zdravstvo`

> **Zadnja posodobitev:** 29. 12. 2026 ob 19:05  
> **Trenutni status:** Štartni prototip (**Koraki 1–5** in testi **`T1`–`T8`**) je **100 % izdelan, preveden in preverjen** (`npm test` `5/5 PASS` + Autopilot GUI test).

---

## 1. Hiter zagon jutri

1. **Zagon obeh strežnikov (`RosZisBridge.exe :17443` + `ROS Web Zdravstvo :4100`):**
   ```bat
   C:\GeminiCli\Zdravstvo\dev_zdravstvo.bat
   ```
   - Spletni vmesnik: **http://localhost:4100** (nastavitve baz in mostu: **http://localhost:4100/setup**)
   - Lokalni Delphi most: **http://127.0.0.1:17443/health**
   - Payten ECR250a TCP/IP simulator: **`127.0.0.1:18250`**
2. **Ponovno prevajanje Delphi + C# mostu (če spreminjava `RosZisBridge\`):**
   ```bat
   C:\GeminiCli\Zdravstvo\RosZisBridge\build_bridge.bat
   ```
3. **Zagon avtomatskih E2E in enotnih testov (`T1`–`T5`):**
   ```bat
   cd /d C:\GeminiCli\Zdravstvo
   npm test
   ```
4. **Git commit & push na GitHub (`https://github.com/mausmb/Zdravstvo.git`):**
   ```bat
   C:\GeminiCli\Zdravstvo\git_commit.bat
   ```

---

## 2. Kaj je že narejeno in preverjeno (29. 12. 2026)

### A. Skupna knjižnica `C:\GeminiCli\ros-node-shared`
- **`@ros/core` (`dbManager.js`, `localConfig.js`):** dodan logični pool **`DBZDR`** (z aliasom **`DBZDRAVSTVO`** → `DBZDR`) **brez tihega fallbacka** na `DBRECEPC` ali `GASTRO` + podpora za `[DBZDR]`/`[DBZDRAVSTVO]` pri branju Delphi `.ini`.
- **`@ros/skupni` (`gostService.js`, `skupniLookupRoutes.js`, `sharedF2LookupModal.ejs`):** dodan skupni F2 iskalnik pacientov/gostov (`DBRECEPC.GOST`) na `/lookup/gosti` (`?q=`, `?id=`, `?zzzs=`) in preset `gost` v skupnem F2 modalu.
- Vseh `20/20` enotnih testov v `ros-node-shared` je zelenih.

### B. Lokalni 32-bitni Delphi most `C:\GeminiCli\Zdravstvo\RosZisBridge`
- Izvorna koda (`.dpr`, `.pas`, `.dfm`) je shranjena v **Windows-1250 brez UTF-8 BOM** in prevedena z `dcc32.exe --codepage:1250 -DAUTOPILOT`.
- **Rešene ključne tehnične podrobnosti:**
  1. **32-bitni `IHIS2.dll`:** v izvorni mapi `Delphi\delphap3\ihis2\Win32\Debug\` sta `IHIS2.dll` in `HCardInterface.dll` 64-bitna (`PE 0x8664`), prava 32-bitna (`PE 0x014C`) sta **`IHIS2_32.dll`**, **`HCardInterface_32.dll`** in **`SampleGUI_32.exe`** — `build_bridge.bat` samodejno kopira prave 32-bitne datoteki v `RosZisBridge\bin\IHIS2.dll` in `HCardInterface.dll`.
  2. **In-process `.NET 4.x` `IKLib.dll` (`v3.4.4.0`) brez `RegAsm` (`uBridgeIkLib.pas` + `dotnet\RosIkBridge.cs`):**
     - Naloži `IKLib.dll` prek `File.ReadAllBytes` (odporno na Windows Zone.Identifier / MOTW).
     - Podpira vse 3 režime PDF obdelave: `sign` (samo PAdES), `encrypt` (samo AES geslo) in **`sign_and_encrypt`** (*Single-Pass* šifriranje + PAdES podpis oz. *AppendMode* na že zaklenjenem PDF z `OwnerPassword`).
     - Za SHA-256 podpisovanje podpira tako sodobne CNG kot klasične CSP `.p12` certifikate (`GetRSAPrivateKey` → BouncyCastle `PrivateKeySignature("SHA-256")`, s fallbackom na `IKX509Certificate2Signature` za neizvozljive PK kartice) in vsak izhodni PDF takoj kriptografsko preveri (`Verify()`).
  3. **TCP/IP POS terminala:**
     - **Payten ECR250a:** čisti protokol (`pos_payten\*`) + vgrajeni binarni TCP `STX/ETX/LRC/ACK` simulator (`uEcrMockServer.pas`) na `127.0.0.1:18250` (preverjen `Nakup` + `Storno`).
     - **Worldline TIM API:** `pos_worldline\TimApi.pas` + `TimLogic.pas` nad 32-bitnim `timapi.dll` (preverjena C-API inicializacija `ta_terminal_settings_create` + neblokirajoči TCP timeout pre-check + simulacijski način).
  4. **Varnost mostu:** `TIdHTTPServer` posluša izključno na `127.0.0.1:17443`, vrača PNA CORS glave (`Access-Control-Allow-Private-Network: true`) in na vseh `/api/*` poteh preverja kratkoživi HMAC-SHA256 žeton `X-Ros-Bridge-Token` iz `ARequestInfo.RawHeaders`.

### C. Web prototip `ROS Web Zdravstvo` (`:4100`) in Git zaščita
- Povezan v živo na Oracle `192.168.3.21:1521 (ROS)` (`DBRECEPC` = `RCPS`, `DBZDR` = `ZDR1MATEJ` s preklopom na `ZDR0MATEJ` in pripravljenim `/setup` za MS SQL `192.168.3.9:1433`).
- `allowMenuSync: false` (brez pisanja v `PRIORITETE_PROJEKTOV`), `readinessService`, `FileSessionStore` + Keep-Alive, `RosDirtyGuard`, `uiDialogs.ejs`, `sharedF2LookupModal.ejs`, `ros-grid-filter.js` in `ros-date-input.js` (`dd.mm.yyyy`).
- 4 interaktivni diagnostični zavihki na `/`:
  1. **Baze podatkov (`DBRECEPC` & `DBZDR`)**
  2. **ZZZS `IHIS2.dll` & KZZ**
  3. **NIJZ `IKLib.dll` & PDF izvid (podpis + geslo)**
  4. **POS Terminala TCP/IP (`Payten` & `Worldline`)**
- `.gitignore`, `.gitattributes`, `git_commit.bat` in `git_pull.bat` preverjeno varujejo repozitorij pred vključitvijo `/Delphi/`, `/IKLIB/`, `RosZisBridge/bin/`, `*.exe`, `*.dll`, `*.p12`, `node_modules/` in `config/config.json` (opomba: zadnji spremembi v `RosZisBridge/build_bridge.bat` in `RosZisBridge/dotnet/RosIkBridge.cs` sta pripravljeni za naslednji `git_commit.bat`).

---

## 3. Naslednji koraki za jutri

1. **Pregled prototipa v brskalniku (`http://localhost:4100`) in commit na GitHub:**
   - Preizkus vseh 4 zavihkov v UI + po potrditvi zagon `git_commit.bat` za push na `https://github.com/mausmb/Zdravstvo.git`.
2. **Opcijski živi strojni / B2B preizkusi (ko bodo pri roki):**
   - Priklop USB čitalca kartic (`PK` / `KZZ`) za živo branje čez `IHIS2.dll`.
   - Geslo za `sitest-ca 2900202112004 - Ros ZdravnikSpecialist.p12` za živi NIJZ TEST SAML / CRPP klic.
   - Podatki za MS SQL bazo na `192.168.3.9:1433` v `/setup` oz. test z realnim LAN POS terminalom.
3. **Začetek Faze 1 produkcijskih ZIS modulov (*per partes* po `Docs/SPECIFIKACIJA_ZIS_DELPHI_WEB.MD`):**
   - Odločitev, s katerim modulom začneva najprej (npr. **Kartoteka & Zdravniški izvidi** s TipTap urejevalnikom, HTML šablonami `#01..#NN`, narekom/diktafonom in tabelo `EZ_PRILOGE`, ali **Sprejem / Obravnave / Čakalna knjiga**).
