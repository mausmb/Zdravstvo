# ZISWWEB — Pilotski arhitekturni načrt za spletne zdravstvene aplikacije (ROS Web ZIS)

> **Status dokumenta:** Pilotsko razmišljanje / potrjena arhitekturna izhodišča (brez začetka implementacije)  
> **Datum:** 29. 12. 2026  
> **Povezana specifikacija in analiza:**
> - [SPECIFIKACIJA_ZIS_DELPHI_WEB.MD](file:///C:/GeminiCli/RosWebApps/docs/SPECIFIKACIJA_ZIS_DELPHI_WEB.MD) — Celovit popis vseh procesov, form, dialogov, SQL tabel in invariant Delphi ZIS (`delphap3`) in Čakalne knjige (`delphap7_marjan`) po strukturi `TMainMenu` + načrt izvedbe *per partes* (Faze 0–8)
> - [ZISWWEB_IKLIB_ANALIZA.MD](file:///C:/GeminiCli/RosWebApps/docs/ZISWWEB_IKLIB_ANALIZA.MD) — Tehnična analiza originalnega `IKLib.dll` proti `ROS40.dll` ter rešitev podpisovanja PDF z geslom
>
> **Sprejete usmeritve (AD 1–4):**
> 1. **Lokalni most za ZZZS čitalec (`RosZisBridge.exe`):** **32-bitni Delphi** (100 % ponovna uporaba že preizkušenega `UnitKarticaONL.pas` nad `IHIS2.dll`).
> 2. **Prepoznanje govora (mikrofon + prenosni diktafon):** **Dvojni (preklopni) način** — Cloud (Vertex AI / Gemini EU) + 100 % On-Premise (`faster-whisper` + lokalni `Gemma 4` / `ChatBotLokalno`) za stroge ZVOP-2 zahteve.
> 3. **NIJZ eZdravje (`IKLib.dll`):** Originalna verzija `IKLib.dll` obstaja; podrobno se preuči ob prehodu v fazo implementacije (`.NET x86` mikroservis / most brez COM `RegAsm`).
> 4. **Izvedba:** Dokument služi kot referenčni arhitekturni načrt za prihodnji pilot.

---

## 0. Dejstva iz obstoječe kode (`DelphiZIS_DiskD` & `ros-node-shared`)

- **ZZZS DLL (`IHIS2.dll`):** 32-bitni nativni Windows C (`cdecl`, UTF-16 `PWideChar`) modul (`UnitKarticaONL.pas`, `TestIhis2.dpr`: `Login`, `Logout`, `GetKZZ`, `GetData`, `SetData`, `VerifySystem`, `ListCertificates`, `SignXMLElement`).
- **eZdravje / NIJZ DLL (`IKLib.dll` / `ROS40.dll`):** `.NET Framework 4.x (Win32 x86)` sklopa (`delphap3\ros40\iklib_install.bat`, `ros40.bat`). V Delphiju sta bila registrirana prek `RegAsm /tlb` v COM izključno zato, ker Delphi VCL ne kliče `.NET` sklopov neposredno.
- **Izvidi, šablone in CRPP danes (`FormPrilogeObravnav.pas`):**
  - Šablone v `Sablone\` (`IZVID.htm`, `ODPUSTNICA.htm`, `PODALJSANJE.htm`, `.rtf`, `.doc`) uporabljajo pozicijske žetone `#01`, `#02`, `#03`, `#04` ... in sekcije (*Anamneza, Status, RTG, Mnenje*).
  - Danes Delphi za spajanje in izpis PDF kliče lokalni `Word.Application` OLE (`OpenMicrosoftWordFileAndSaveAsPDFFile`).
  - Dvostopenjska potrditev in sledljivost tečeta v tabeli **`EZ_PRILOGE`** (`AVTOR_RIZDDZ` → `POTRDITEV_RIZDDZ`, statusi `Pripravljeno` → `Potrjeno` → `Oddano` / `Popravljeno` / `Umaknjeno`), oddaja v NIJZ CRPP pa prek `StoreSignedDocumentCrpp` / `ReplaceWithSignedDocumentCrpp` (+ `KRONOLOGIJA` tip `1009` in `GDPR_OBRAVNAVA`).

---

## 1. Ciljna spletna arhitektura (100 % sočasno delovanje z obstoječim Delphi ZIS)

```mermaid
flowchart LR
  subgraph Client["Delovna postaja zdravnika / recepcije (Windows)"]
    Browser["Brskalnik (ZIS Web UI)<br/>TipTap WordPad + Mikrofon / Diktafon"]
    Bridge["RosZisBridge.exe (Delphi 32-bit Tray/Service)<br/>http://127.0.0.1:17443"]
    Reader["USB Čitalec kartic<br/>(KZZ pacienta + PK zdravnika)"]
    Dict["Prenosni diktafon /<br/>Philips SpeechMike USB"]
    IHIS["IHIS2.dll (32-bit)<br/>+ ZZZS Kartični vmesnik"]

    Browser <-->|"Localhost REST/WS<br/>(PNA CORS + JWT žeton)"| Bridge
    Bridge --> IHIS --> Reader
    Dict -->|"USB mapa / WebHID"| Browser
    Dict -.->|"Opcijski watch-folder"| Bridge
  end

  subgraph Server["Centralni strežnik ustanove"]
    Web["ROS ZIS Web (Node.js / @ros/core)<br/>HTML šablone + Headless PDF/A + STT"]
    NetApi["RosEzdravjeApi (most nad originalnim IKLib.dll)"]
    STT["Dvojni STT & AI Narek:<br/>1) Lokalni faster-whisper + Gemma 4<br/>2) Google Vertex AI / Gemini EU"]
    DB[("Oracle / MS SQL<br/>EE8MSWIN1250<br/>(GOST, OBRAVNAV, EZ_PRILOGE)")]

    Browser <-->|"HTTPS"| Web
    Web --> DB
    Web <-->|"Interni HTTP JSON"| NetApi
    Web <--> STT
  end

  IHIS <-->|"ZZZS On-line B2B"| ZZZS["ZZZS Strežnik<br/>(OZZ/PZZ, MTP, ePIZ, eVročanje)"]
  NetApi <-->|"Varnostna shema (.p12)"| NIJZ["NIJZ eZdravje<br/>(CRPP, eRecept, eNapotnica, eNaročanje)"]
```

### Zakaj delitev na centralni Web strežnik in mali lokalni `RosZisBridge.exe`?
Brskalnik zaradi varnostnega peskovnika (sandbox) ne more neposredno naložiti 32-bitnega `IHIS2.dll`, centralni spletni strežnik pa nima fizičnega dostopa do USB čitalca kartic na mizi zdravnika niti ne more na zdravnikovem zaslonu odpreti ZZZS pogovornega okna za vnos PIN kode profesionalne kartice (PK).

---

## 2. Rešitev Problema 1: Branje ZZZS čitalca (`IHIS2.dll`) — Delphi 32-bit `RosZisBridge.exe`

1. **Izvedba v 32-bitnem Delphiju (potrjeno — AD 1):**
   - Majhen Windows Tray / Service program `RosZisBridge.exe` z vgrajenim HTTP/WebSocket strežnikom (`Indy TIdHTTPServer` ali `WebBroker`) na `127.0.0.1:17443`.
   - Neposredno vključi obstoječi in v produkciji preizkušeni `UnitKarticaONL.pas` (dvojni klic `PWideChar` medpomnilnika, `Login`, `GetKZZ`, `GetData`/`SetData` za OZZ/PZZ/TZO/MTP/ePIZ/eVročanje, `ListCertificates`, `SignXMLElement`).
2. **Potek klica iz brskalnika:**
   - Uporabnik v ZIS Web klikne **`💳 Preberi KZZ`** (ali **`🔐 Prijava s PK`**).
   - Brskalnik pokliče `POST http://127.0.0.1:17443/api/ihis/read-kzz` s kratkoživim podpisanim žetonom `X-Ros-Bridge-Token` iz ZIS Web seje.
   - `RosZisBridge.exe` prebere kartico prek `IHIS2.dll` (ob prvem klicu v izmeni ZZZS vmesnik na postaji odpre standardno okno za PIN profesionalne kartice) in vrne strukturiran JSON v brskalnik, ki ga ZIS Web zapiše v `OBRAVNAV` / `OBRAVZAV` / `ONLINE_XML`.
3. **Pravila brskalnikov (HTTPS → `http://127.0.0.1`) in varnost:**
   - Chrome in Edge dovolita klice iz `https://...` strani na `http://127.0.0.1:17443` brez TLS certifikata na localhostu, če lokalni agent vrne glave:
     - `Access-Control-Allow-Origin: https://<zis-domena>`
     - `Access-Control-Allow-Private-Network: true`
   - Žeton `X-Ros-Bridge-Token` preprečuje nepooblaščeno branje kartice iz drugih zavihkov brskalnika.
4. **Citrix / Terminal Server (RDP) in tablice:**
   - V RDP/Citrix okolju deluje prek Windows Smart Card Redirection na `127.0.0.1` znotraj seje (ali prek obstoječega vzorca `ZdravstvoClient.dpr`).
   - Moduli, ki fizičnega KZZ čitalca ne potrebujejo (oddelčna zdravstvena nega `Pacienti` na tablicah, dietetika, urniki terapevtov, pisanje/narekovanje izvidov že sprejetega pacienta), delujejo **100 % v čistem brskalniku brez `RosZisBridge.exe`**.

---

## 3. Rešitev Problema 2: Izvidi in Kartoteka (HTML šablone + "WordPad" Web Editor + Narek / Diktafon + PDF za NIJZ/ZZZS)

Celoten proces priprave izvida poteka v brskalniku in na strežniku **brez MS Word OLE avtomatizacije** in brez licenc MS Office na delovnih postajah.

### 3.1. Primerjava spletnih "WordPad" urejevalnikov

| Spletni urejevalnik | Licenca za komercialni B2B | Offline `/vendor` (brez Reacta) | Ključne lastnosti za zdravniške izvide | Priporočilo |
| :--- | :--- | :---: | :--- | :--- |
| **1. TipTap (ProseMirror)** | **MIT (100 % brezplačno jedro)** | ✅ Da (Vanilla JS bundle) | Bold/Italic/Underline, velikosti pisav, poravnave, podčrtani naslovi, tabele, **zaklenjeni bloki glave pacienta** (zdravnik jih ne more ponesreči zbrisati), hitro vstavljanje medicinskih fraz (`F2` / `.makro` iz `ZZZSOPIS` in MKB-10 `DIAGNOZE`), čisto lepljenje iz Worda in takojšnje vstavljanje nareka na kurzor. | ⭐ **PRIPOROČENO (#1)** |
| **2. Quill 2.0** | **BSD-3 (100 % brezplačen)** | ✅ Da (1 JS + 1 CSS) | Zelo lahek klasični "WordPad", preprost `insertText` na kurzor pri narekovanju, nekoliko manj zmogljive kompleksne tabele in brez zaklenjenih sekcij. | ✅ Lahka alternativa |
| **3. TinyMCE 7 / CKEditor 5** | ⚠️ **GPL / Plačljiva OEM licenca** | ✅ Da | Zelo podobna Wordu, a novejše verzije zahtevajo komercialno OEM licenco za zaprtokodne produkte. | ❌ Odsvetovano (licence) |
| **4. OnlyOffice / Collabora** | AGPL / Enterprise Docker | ❌ Ločen težek strežnik | Polni `.docx` urejevalnik v `<iframe>`, prepočasen (2–4 s) za hitro ambulantno delo in narekovanje. | ❌ Pretežko za ambulanto |

### 3.2. Predpripravljene HTML šablone in polnjenje podatkov iz baze
- **100 % združljivost z obstoječimi šablonami (`Sablone\IZVID.htm`, `ODPUSTNICA.htm`, `PODALJSANJE.htm`):**
  - Strežniški `zisTemplateService` ob kreiranju dokumenta iz Oracle/MS SQL baze (`GOST`, `OBRAVNAV`, `OBRAVZAV`, `DIAGNOZE`, `URNIKTER`, `OSEBJE`) napolni tako obstoječe pozicijske žetone (`#01`, `#02`, `#03`, `#04` ...) kot nove berljive žetone (`{{pacient.imePriimek}}`, `{{pacient.datumRojstva}}`, `{{pacient.zzzsStevilka}}`, `{{obravnava.diagnoze}}`, `{{obravnava.opravljeneTerapije}}`).
  - Enkratni pretvornik obstoječe `.rtf`/`.doc` šablone naročnikov pretvori v čiste A4 HTML5 šablone v tabeli `DOKUMENTI_SABLONE` (vključno z logotipom glave/noge ustanove in faksimilom podpisa zdravnika).
- **Avtoteksti in varnost vnosa:**
  - Podpora za hitre zdravniške fraze/makre ter samodejno sprotno shranjevanje osnutka + `@ros/ui-assets` `RosDirtyGuard`.

### 3.3. Narekovanje (mikrofon v živo + prenosni diktafon) — Dvojni način (potrjeno — AD 2)
- **Tehnični predpogoj za živi mikrofon:** HTTPS (`https://`, npr. prek obstoječega `ros-proxy` Nginx v `RosWebApps`) ali `localhost`, saj brskalniki na navadnem `http://<IP>` blokirajo `getUserMedia`.
- **1. Živi mikrofon / Philips SpeechMike:**
  - Gumb **`🎙️ Narekuj na kurzor`** v orodni vrstici urejevalnika (levo zgoraj + bližnjica npr. `F8` ali gumb na USB mikrofonu **Philips SpeechMike / nožni pedal** prek brskalniškega **WebHID API** oz. tipkovnične emulacije).
  - Podpora glasovnim ukazom za ločila in oblikovanje (*»pika«*, *»vejica«*, *»nova vrstica«*, *»nov odstavek«*) ter medicinskemu slovarju (latinski izrazi, MKB-10, merske enote).
- **2. Prenosni diktafon (vizita / terapevtski prostori):**
  - Gumb **`📼 Uvozi posnetek iz diktafona`** (*Drag & Drop* ali branje mape priklopljenega USB diktafona prek File System Access API / `RosZisBridge` watch-folder).
  - Podprti formati: `.wav`, `.mp3`, `.m4a`, `.ogg` ter diktafonski `.dss` / `.ds2` (pretvorba na strežniku z `ffmpeg`).
  - Možnost **dobesednega prepisa na kurzor** ali **AI razvrstitve nareka po sekcijah šablone** (*Anamneza / Status / RTG / Mnenje* — vedno *human-in-the-loop* s pregledom zdravnika).
- **Dvojni (preklopni) STT/AI pogon (INI parameter v ZIS):**
  - **Način A — 100 % On-Premise (ZVOP-2 Strict, brez oblaka):** interni strežnik s `faster-whisper` (`large-v3-turbo`) + lokalni `Gemma 4` (`C:\GeminiCli\ChatBotLokalno`). Zvok in tekst nikoli ne zapustita lokalnega omrežja bolnišnice/zdravilišča.
  - **Način B — Cloud Enterprise EU:** Google Cloud Vertex AI / Gemini API (`europe-west1` / EU rezidenca podatkov, Zero Data Retention) za okolja brez lastnega GPU strežnika.

### 3.4. Izdelava PDF / PDF/A, digitalni podpis s certifikatom, zaščita z geslom in oddaja v NIJZ CRPP / ZZZS

Danes v `Zdravstvo.DPR` (`FormPrilogeObravnav.pas` + `MAIN.PAS`) ta del obsega pretvorbo iz Worda v PDF, klic `ComMclient.Podpisi(...)` z nastavitvami `PomCertPdfFile` / `PomCertPdfPass` ter pri pošiljanju pacientu po e-pošti še klic `ProtectAndEmailPDF` (`PdfPassword(LocalBytes, UserPass, OwnerPass)`, kjer je privzeto `UserPass = OS_ZZZSSTEV`). V Web arhitekturi mora biti celoten cevovod **avtomatiziran, determinističen in brez spraševanja uporabnika**:

#### A) Strežniška izdelava PDF / PDF/A-1b (brez MS Worda)
- **HTML → PDF:** Headless Chromium / Microsoft Edge (`--headless --print-to-pdf`) ali Playwright iz potrjenega HTML dokumenta v ~200 ms izdela piksel-natančen A4 PDF z glavo/nogo ustanove, številčenjem strani in faksimilom podpisa zdravnika.
- **PDF/A normalizacija:** Za dolgoročno arhivsko skladnost v NIJZ CRPP se izhod po potrebi normalizira v **PDF/A-1b / PDF/A-2b** (vdelane pisave, barvni profil sRGB, XMP metapodatki).

#### B) Digitalni podpis PDF s certifikatom (PAdES) in samodejni uvoz v Windows Certificate Store
1. **Konfiguracija certifikata (pot + geslo):**
   - V INI / konfiguraciji so nastavljeni parametri (združljivi z obstoječim ZIS):
     - `CertPdfFile` — polna pot do `.pfx` / `.p12` datoteke kvalificiranega oz. strežniškega potrdila ustanove,
     - `CertPdfPass` — geslo za `.pfx` / `.p12` (shranjeno šifrirano),
     - `CertStoreLocation` — `CurrentUser\My` (privzeto za servisni račun) oz. `LocalMachine\My`,
     - `CertAskSelection` — **`0` (privzeto: TIHO podpisovanje, BREZ pojavnega okna za izbor certifikata!)**; `1` le kot diagnostična izjema,
     - Vizualni žig podpisa (opcijsko, 100 % združljivo z obstoječimi INI polji): `CertPdfNamen`, `CertPdfLokacija`, pravokotnik `(LevoSpodajX, LevoSpodajY, DesnoZgorajX, DesnoZgorajY)`, `CertPdfFontIme`, `CertPdfFontVelikost`.
2. **Avtomatska logika »Preveri Windows Store → če manjka, uvozi → uporabi brez spraševanja«:**
   - Ob zagonu podpisnega servisa (in pred podpisom, če se datoteka na disku spremeni/podaljša):
     1. Servis iz datoteke `CertPdfFile` (`X509Certificate2` / CryptoAPI `PFXImportCertStore`) z `CertPdfPass` v pomnilniku prebere **javni odtis (`Thumbprint`, SHA-1/SHA-256)** in preveri veljavnost (`NotBefore <= Now <= NotAfter`).
     2. Odpre **Windows Certificate Store** (`My` / *Personal*) in poišče certifikat z istim `Thumbprint` ter prisotnim zasebnim ključem (`HasPrivateKey = true`).
     3. **Če certifikata še NI v Windows Store** (npr. sveža namestitev, nov strežnik ali zamenjan obnovljen `.pfx` certifikat):
        - ga **samodejno tiho uvozi** v Windows Certificate Store z zastavico `PersistKeySet` (in po potrebi uvozi tudi vmesna/korenska potrdila iz `.pfx` verige — ekvivalent `PomNamestiKorenskoPotrdilo`),
        - zapiše dogodek v `KRONOLOGIJA` (`1009` — uvoz novega `Thumbprint`).
     4. **Podpisovanje teče popolnoma tiho (Default = brez dialoga za izbor):** servis vedno vzame točno certifikat z ujemajočim `Thumbprint` iz Windows Store in izvede **PAdES-B / PAdES-T** digitalni podpis PDF dokumenta.

#### C) Dodajanje gesla v PDF in digitalni podpis PDF z geslom (ključna kriptografska pravila!)
Pri kombinaciji **gesla na PDF (`AES-256` / `AES-128`)** in **digitalnega podpisa s certifikatom (`PAdES`)** mora sistem pokriti oba poslovna primera in upoštevati strogo pravilo PDF standarda ISO 32000:

> **Kritično pravilo vrstnega reda (ISO 32000) in omejitev `IKLib.dll`:**
> 1. Če bi PDF *najprej* digitalno podpisali in ga šele *nato* zašifrirali z geslom, šifriranje spremeni bajte PDF tokov in **razveljavi digitalni podpis** (*»Signature is invalid / Document has been altered«* v Adobe Readerju)!
> 2. **Preverjeno v `IKLib.dll` (`v3.4.4.0`):** metoda `NIJZ.eHealth.IK.DigitalniPodpisi.PodpisiPdfDokument` **NIMA parametra za geslo** in interno kliče `new PdfReader(pdfBytes)` brez `ownerPassword`, zato na že zaklenjenem PDF-ju vrže `BadPasswordException`! Za PDF z geslom zato v `RosEzdravjeApi` ne kličemo `IKLib.PodpisiPdfDokument`, temveč lastno C# metodo `RosPdfCryptoService.SignAndEncryptPdf` (z istim certifikatom iz Windows Store in obvezno ne-praznim `OwnerPassword`), ki izvede šifriranje in PAdES podpis v enem prehodu (oz. odpre zaklenjen PDF z `OwnerPassword` v `AppendMode`). Podrobnosti v [ZISWWEB_IKLIB_ANALIZA.MD (poglavje 5)](file:///C:/GeminiCli/RosWebApps/docs/ZISWWEB_IKLIB_ANALIZA.MD).

1. **Podprte operacije v podpisnem PDF servisu (`RosPdfCryptoService` v `.NET` `RosEzdravjeApi`):**
   - **Operacija 1 — Samo PAdES podpis (za oddajo v NIJZ CRPP):**
     - NIJZ CRPP (`StoreSignedDocumentCrpp`) zahteva PAdES digitalno podpisan PDF/A **brez vstopnega gesla za branje (`UserPassword = ''`)**, saj morajo pooblaščeni zdravniki v drugih ustanovah dokument odpreti prek CRPP Viewerja brez poznavanja pacientovega gesla. (Opcijsko se lahko pred podpisom nastavi le `OwnerPassword` z omejitvijo spreminjanja vsebine `AllowModifyContents = false`, branje in tiskanje pa ostaneta prosta.)
   - **Operacija 2 — Samo zaklepanje PDF z geslom (`EncryptPdf`):**
     - Dodajanje `UserPassword` (geslo za odpiranje dokumenta — v ZIS privzeto pacientova 9-mestna ZZZS številka `OS_ZZZSSTEV` ali PIN/datum rojstva po INI nastavitvi) in `OwnerPassword` (geslo lastnika za zaklep urejanja/kopiranja) z `AES-256` šifriranjem.
   - **Operacija 3 — Podpis PDF z geslom (*Encrypted + Signed PDF* za varno e-pošto pacientu / portal):**
     - **3a) Nov PDF (šifriranje + podpis v enem koraku):** PDF se najprej zašifrira z `UserPassword` + `OwnerPassword` (ali v istem zapisovalnem prehodu šifrira in podpiše), nato se izračuna `ByteRange` in vdela PAdES podpis s certifikatom iz Windows Store. Ko pacient ob odprtju priponke vpiše geslo, se PDF odpre **in** Adobe Reader potrdi **veljaven kvalificiran digitalni podpis ustanove**!
     - **3b) Že obstoječ z geslom zaščiten PDF (`SignPasswordProtectedPdf`):** servis odpre zaščiten PDF z podanim geslom (`OwnerPassword` oz. `UserPassword`), ohrani obstoječo šifrirno zaščito dokumenta in v načinu *Incremental Save / Append* doda veljaven PAdES digitalni podpis s certifikatom iz Windows Store, tako da dokument ostane zaklenjen z istim geslom in hkrati digitalno podpisan.

#### D) Celoten produkcijski delovni tok v bazi (`EZ_PRILOGE`)
```mermaid
flowchart LR
  HTML["1. Potrjen HTML izvid<br/>(POTRDITEV_RIZDDZ)"] --> PDF["2. Headless A4 PDF / PDF/A"]
  PDF --> SIGN_CRPP["3a. Tihi PAdES podpis<br/>(Cert iz WinStore, brez UserPass)"]
  SIGN_CRPP --> CRPP["NIJZ CRPP<br/>StoreSignedDocumentCrpp<br/>(EZ_PRILOGE.STATUS = 'Oddano')"]
  PDF --> SIGN_PASS["3b. Zaklep z geslom (OS_ZZZSSTEV)<br/>+ Tihi PAdES podpis z geslom"]
  SIGN_PASS --> MAIL["Varna e-pošta pacientu<br/>(EZ_PRILOGE.MAIL_POSLANO)"]
```

- **100 % združljivost z obstoječo bazo (`EZ_PRILOGE`, `KRONOLOGIJA` tip `1009`, `GDPR_OBRAVNAVA`):**
  1. `Pripravljeno` (`AVTOR_RIZDDZ`) → urejanje v Web WordPadu dovoljeno.
  2. `Potrjeno` (`POTRDITEV_RIZDDZ`, `DATUM_POTRJENO`) → dokument se zaklene, ustvari se PDF/A in izvede tihi PAdES podpis prek Windows Store certifikata.
  3. `Oddano` / `Popravljeno` / `Umaknjeno` → oddaja podpisanega PDF in IHE XDS.b metapodatkov v NIJZ CRPP (`StoreSignedDocumentCrpp` / `ReplaceWithSignedDocumentCrpp` / `RevokeDocumentCrpp`).
  4. **Pošiljanje pacientu po e-pošti:** izdela se kopija PDF-ja, zaščitena z geslom (`UserPassword`, privzeto `OS_ZZZSSTEV`) in PAdES podpisana nad šifriranim tokom, pošlje prek SMTP ter zabeleži `EMAIL` in `MAIL_POSLANO` v `EZ_PRILOGE`.

---

## 4. Rešitev Problema 3: Klic `IKLIB.DLL` (potrjeno — AD 3 + poglobljena analiza kode)

> **Podrobna izvorna analiza in 1:1 slovar vseh metod (`ROS40` ↔ `IKLib.dll v3.4.4.0` ↔ Delphi `.pas`):**  
> Glej samostojni tehnični dokument **[ZISWWEB_IKLIB_ANALIZA.MD](file:///C:/GeminiCli/RosWebApps/docs/ZISWWEB_IKLIB_ANALIZA.MD)**.

Ključni izsledki pregleda `C:\GeminiCli\Zdravstvo\IKLIB\IKLib_original` (`v3.4.4.0`, 06. 10. 2025) in C# izvorne kode `ROS40v3`:
- **100 % možna in priporočena direktna uporaba originalnega `IKLib.dll` (brez `ROS40` COM/`RegAsm` sloja):** `IKLib.dll` je preveden kot čisti MSIL (`AnyCPU` / `ILOnly`), zato teče tudi v 64-bitnem `.NET` REST mikroservisu `RosEzdravjeApi`.
- **PAdES PDF podpisovanje in XAdES podpisovanje sta ŽE vgrajena v originalni `IKLib.dll`:** `NIJZ.eHealth.IK.DigitalniPodpisi.PodpisiPdfDokument(...)` in `NIJZ.eHealth.IK.DigSig.XadesHelper.Sign(...)`.
- **Pomembno odkritje iz `ROS40v3`:** `IKLib.dll` pokriva eRecepte, eNapotnice/eDN (`COSv3`), Interakcije/Kontraindikacije, `ZVemConnect` (OKZ) in digitalne podpise, **NE vsebuje pa WCF klienta za CRPP (`IhAdapter.wsdl`), zVEM kontaktnih točk in RDSP FHIR imenika** — te 3 integracije so napisane v čistem C# znotraj `ROS40v3` (`Crpp.cs`, `v3IkLib_ZvemC.cs`, `v3IkLib_RDSP.cs`). V `RosEzdravjeApi` jih prenesemo kot čiste strežniške C# servise (očiščene WinForms oken, `MessageBox.Show` in `Process.Start`) ob bok originalnemu `IKLib.dll`.

---

## 5. Predvideni koraki ob morebitnem začetku pilota (Faze PoC)

1. **PoC Faza 1 — Delphi 32-bit `RosZisBridge.exe` (`127.0.0.1:17443`):** ovitje `UnitKarticaONL.pas` (`IHIS2.dll`) v lokalni HTTP klic za branje KZZ in preverjanje OZZ/PZZ iz brskalnika.
2. **PoC Faza 2 — Web Izvidi / Kartoteka:** TipTap WordPad urejevalnik v `@ros/ui-assets` + spajanje šablon `#01..#NN` iz `GOST`/`OBRAVNAV` + dvojni STT narek (mikrofon in uvoz iz diktafona) + Headless PDF v `EZ_PRILOGE`.
3. **PoC Faza 3 — Preučitev originalnega `IKLib.dll` in `.NET` most za CRPP:** povezava potrjenega PDF izvida z oddajo v testno okolje NIJZ CRPP.
