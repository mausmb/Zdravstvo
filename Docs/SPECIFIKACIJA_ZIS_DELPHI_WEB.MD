# SPECIFIKACIJA IN POSLOVNA PRAVILA — ROS ZIS / Zdravstvo & Čakalna knjiga (Delphi → Web)

> **Avtoritativni vir znanja in živi zapisnik za načrtovanje in izvedbo prenove `ROS Web ZIS` (*per partes*).**
> Dokument je **100-% preverjen neposredno v izvorni Delphi kodi** (`EE8MSWIN1250` / Windows-1250) repozitorija `DelphiZIS_DiskD` na lokaciji [C:\GeminiCli\Zdravstvo\Delphi](file:///C:/GeminiCli/Zdravstvo/Delphi):
> - Glavni zdravstveni informacijski sistem: [Zdravstvo.DPR](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/Zdravstvo.DPR) (`650` aktivnih enot, `PROJEKT_ID = 51`, `ZDR_OBRAT_ID = 1009`)
> - Nacionalni in zdravstveni šifranti: [Zdr_sifrant.DPR](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo_sifrant/Zdr_sifrant.DPR) (`184` enot)
> - Samostojna Čakalna knjiga in eNaročanje: [ZIS_CK.dpr](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap7_marjan/Cakalna_knjiga/ZIS_CK.dpr) (`80` enot, `PROJEKT_ID = 55`)
> - Športne/wellness mrežne rezervacije in pregled zasedenosti: [Rekreacije.dpr](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/Rekreacije.dpr) (`34` enot) in [Zasedenost.dpr](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/Zasedenost/Zasedenost.dpr)
> - Integracijska jedra: ZZZS On-line `IHIS2.dll` ([UnitKarticaONL.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/UnitKarticaONL.pas)) in NIJZ eZdravje `ROS40` / `IKLib.dll` ([FormNapotnica.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/ros40/FormNapotnica.pas), [FormRecept.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/ros40/FormRecept.pas), [FormCRPP.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/ros40/FormCRPP.pas))
>
> **Povezana arhitekturna dokumenta:**
> - [ZISWWEB.MD](file:///C:/GeminiCli/RosWebApps/docs/ZISWWEB.MD) — Pilotski arhitekturni načrt (Delphi 32-bit `RosZisBridge.exe` za `IHIS2.dll`, dvojni STT narek/diktafon, TipTap HTML urejevalnik + PDF/A + tihi PAdES podpis)
> - [ZISWWEB_IKLIB_ANALIZA.MD](file:///C:/GeminiCli/RosWebApps/docs/ZISWWEB_IKLIB_ANALIZA.MD) — Tehnična analiza originalnega `IKLib.dll` (`v3.4.4.0`) proti `ROS40.dll` ter rešitev podpisovanja PDF z geslom
>
> **ORGANIZACIJA DOKUMENTA:** Za popolno preglednost in lažjo orientacijo sledi popis strogo **obstoječi strukturi glavnega menija `TMainMenu` in glavne orodne vrstice (`TB_fontana`, `TB_Online`)** programa `Zdravstvo.DPR` (Meni 1 do Meni 12, vključno s skritimi in INI-krmiljenimi meniji).

---

## Kazalo vsebine

- **0. Arhitekturni prerez, baze podatkov, sekvence, `SEMAFOR`, INI/`CK_INI`, privilegiji in revizijska sled**
- **1. Glavno okno `Zdravstvo.DPR` — Orodni vrstici (`TB_fontana`, `TB_Online`) in krožni avtomat `KroznaIzbira(1..8)`**
- **2. Meni 1: `Šifranti - splošni`** (`GOST`, `PZ prijavnica`, `VRSTEPLACIL`, `PODLAGE`, `STANDARDI`, `ZDR_NAPOTIL`, `POPUST`)
- **3. Meni 2: `Zdravniški del`** *(skrit/INI-krmiljen: `DialogZdrStor` vs. `DialogZdrStor2`, `Z_TEKSTI`, šablone)*
- **4. Meni 3: `Šifranti - zdravstvo` + projekt `Zdr_sifrant.DPR` + primerjava in kolizije z `@ros/skupni`**
- **5. Meni 4: `Delovna mesta`** (Mreža zasedenosti, Urniki DM/skupin/storitev, Analitika in grafi, Skupinsko preverjanje KZZ, Terapevti, Brisani termini)
- **6. Meni 5: `Termini`** (`OSN__TAB`, Termini za obdobje, `IZL__DAN`, Odstrani dan, `TAB__TER`, Kontrole, Premik terminov s terapijami)
- **7. Meni 6: `Urniki`** (`OSN_URN`, Algoritem avtomatskega razporejanja `RazporediObravnavo`, `URNIKTER`, `URA_KON` vs. `URA_KONRAZM`, `FIL_STOR1`/`FIL_STOR2`)
- **8. Meni 7: `Čakalna knjiga` in samostojni projekt `delphap7_marjan\Cakalna_knjiga\ZIS_CK.dpr`** (4 zavihki `DialogCK`, `TERMINI_IVZ`, `GETFREESLOTS`, eNapotnica/eDN, `V10`/`I10`, SMS, NIJZ XML v1.4, `TipIzpisa 1..30`)
- **9. Meni 8: `Obravnava`** (9 zavihkov `DialogObravnav`, statusi `STAT_OBR`, HIS paketi/sobe, FTH poročilo, Zaključki in `TVirtualnaBlagajna`, delitev računa, FURS/POS, prenos na sobo `'O'`, Storno konca)
- **10. Meni 9: `Rezervacije`** (`DialogHitreRezervacije`, aktivacija v obravnavo, mrežne rezervacije, hitri samoplačnik *Brez rezervacije* `501`)
- **11. Meni 10: `Obračuni`** (`DialogObracuni`, zbirni zahtevki in priloge OZZ/PZZ/e-Računi, `DialogUrejanjeRac` Izdatki/ERIP, dobropisi, pošiljke, prenos v saldakonte `UnitPrenosVSK` → `GKSK_GL`/`VR`)
- **12. Meni 11: `Izpisi`** (Celotna matrika centralnega dispečerja `FormDnevnikZakl.pas` za vse `TipIzpisa 1..137` + vsi pripadajoči `Report*.pas`, `FormLetoPrimerjavaZDR`, `Kronologija`)
- **13. Meni 12: `Pomoč`, klinična dokumentacija/CRPP, eZdravje (`ros40`), ZZZS On-line (`IHIS2.dll`) in servisne obdelave**
- **14. Spremljajoči projekti v `delphap3` in `delphap7_marjan`** (`Rekreacije.dpr`, `Zasedenost.dpr`, `ZdravstvoClient/Server.dpr`, `Pr_ros20.dpr`, `Izpisplacnikstandard.dpr`, `Spool.dpr`, `FidelioROS.dpr`)
- **15. Zemljevid integracij in 20 kritičnih domenskih invariant (varovala za Web prenovo)**
- **16. Načrt izvedbe prenove `ROS Web ZIS` *per partes* (Faze 0–8 — živi kontrolni zapisnik)**

---

## 0. Arhitekturni prerez, baze, sekvence, `SEMAFOR`, INI/`CK_INI`, privilegiji in revizijska sled

### 0.1 Zagonsko zaporedje ([Zdravstvo.DPR](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/Zdravstvo.DPR), [Appglob.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/lib/Appglob.pas), [Globals.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/Globals.pas))
1. **Lokalizacija in INI datoteka:** `Appglob.pas` prebere `ParamStr(1)` v `IniFileName` (privzeto `Program.ini`) ter nastavi EU format datumov `dd.mm.yyyy`, `DecimalSeparator = ','`, `ThousandSeparator = '.'`, `CurrencyString = 'EUR'` in konstanto **`ZDR_OBRAT_ID = 1009`** ([AppConsts.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/lib/AppConsts.pas)).
2. **Windows Mutex po obratu računa:** `Zdravstvo.DPR` prebere `[PARAMETRI] stroskovnomesto` (privzeto `'1009'`) in `[PARAMETRI] ObratRacuna` ter ustvari poimenovani mutex `Hcis<ObratRacuna>`, kar na isti Windows/RDP seji preprečuje dvakratni zagon ZIS za isti obrat računa.
3. **Pogojna inicializacija modulov:**
   - Vedno kreira podatkovna jedra (`dmBazeROS`, `dmAIOsnovaSeqZDR`, `dmAIOsnovaSeqRCP`, `dmAIObrav`, `dmAIKnjizbe`, `dmAIONLINE_XML_AI`, `dmKronologija`, `dmGdpr`, `dmSQL`, `dmObravnav`, `dmObravZav`, `dmGosti`) in glavne forme (`MainForm`, `FrmObravnavSQL`, `frmOsnovaZaUrnik`, `frmZakljuci`, `frmMTP`, `FrmPrilogeObravnav`, `FrmKartoteka`, `FrmPregledEVrocanje`, `FrmPredlogiIzbranemuZdravniku`, `frmRtfEditor`).
   - Ob `GReporti = 0` (polni operativni način; `Reporti <> 0` je okrnjen poročilni način) kreira vnosne dialoge in razporejevalnike (`dlgObravnav`, `DlgHitreRezervacije`, `dmProstitermini*`, `dmZakljuci*`, `dlgZdrStor`, `DlgZdrStor2`, `DlgFizStor`, `DlgESZBO`).
   - Ob `CakalnaKnjigaZIS = True` (`[PARAMETRI] CakalnaKnjiga=1`) kreira še 29 form in podatkovnih modulov Čakalne knjige (`dmCK`, `frmCK`, `dlgCK`, `FrmCKZdr`, `DlgPrenosVCK` itd.).
4. **Prijava uporabnika (`TMainForm.FormShow` → `LoginOsebe` v [MAIN.PAS](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/MAIN.PAS)):**
   - Podpira Active Directory prijavo (`AD=1` → [FormCitanjeOsebeAD.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/NewLib/FormCitanjeOsebeAD.pas)) ali standardno ROS prijavo ([FormCitanjeOsebe.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/NewLib/FormCitanjeOsebe.pas): **BCrypt `$2a$11$...`** NFKC+UTF-8 v `OSEBJE.BGESLO` prek `Newlib\bcrypt.pas`, ali legacy XOR `'Btrieve'` + HEX v `OSEBJE.GESLO` z zgodovino gesel v `OSEBJE_GESLA`).
   - Preveri obstoj pravic v `DBRECEPC.PRIORITETE_OSEBJA` za **`PROJEKT_ID = 51`** (oz. `55` v samostojnem `ZIS_CK.dpr`).
   - Iz `DBRECEPC.OSEBJE` prebere: `NAZIV`, `DAVCNAST` (`TekocaOsebaDS` za FURS davčno potrjevanje), `REG_ST_ZDRAVNIK` (`TekocaOsebaRegStZdr` — RIZDDZ/BPI šifra zdravnika), `FUNKCIJA` (**`20` = zdravnik**, `21/-1005/-2005/-3005/-4005` = terapevti) in `PODPIS_IZ_PK`.
   - Če je nastavljen HTTPS SOAP naslov `defurl` (`service1.asmx`), pridobi žeton `GetOsebaToken(..., 'R')` za varno pošiljanje z geslom zaščitenih PDF izvidov po e-pošti.

### 0.2 Podatkovne baze in povezave ([BazeROS.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/Skupni/BazeROS.pas), kodna tabela `EE8MSWIN1250`)

| Alias (`ConnectionName`) | Vloga v sistemu ZIS | Ključne tabele v bazi |
| :--- | :--- | :--- |
| **`DBZDR`** (`dbZdravstvo`) | **Primarna baza ZIS in Čakalne knjige** | `OBRAVNAV`, `OBRAVZAV`, `OSN_URN`, `URNIKTER`, `URNIKTER_DEL`, `OSN__TAB`, `TAB__TER`, `IZL__DAN`, `ZGODOVINA`, `SEMAFOR`, `DEL_MEST`, `PROSTORI`, `STORITVE`, `STOR_DLM`, `STOR_PROSTOR`, `SKUPINAZS`, `FIL_STOR1`, `FIL_STOR2`, `PLACNIKI`, `PLA_STOR`, `VREDTOCK`, `TIPI_KNJ`, `PAKETI_PZZ`, `ZZZSOPIS`, `DAVKIPLA`, `VRSTEPLACIL`, `POPUST`, `PODLAGE`, `STANDARDI`, `ZDR_NAPOTIL`, `DIAGNOZE`, `MTP`, `ZAKLJUCI`, `ZAKLANAL`, `ZAKLANAL_DBZA`, `ZAKLANAL_DODATEK`, `RACUNI`, `RACUNI_PLACILA`, `OBRACUNI`, `AIKNJIZBE`, `AIZAKLJUC`, `STEV_OBRAC`, `Z_TEKSTI`, `Z_TEKSTI_SIFRANT`, `DOKUMENTI`, `DOKUMENTI_SABLONE`, `DOKUMENTI_KATEGORIJE`, `EZ_PRILOGE`, `EZ_NAPOTNICA`, `EZ_NAPOTNICA_POPRAVEK`, `EZ_NAPOTNICA_FIZIO_POST`, `ERECEPT`, `EPREDLOG`, `EPREDLOG_PRILOGE`, `EVROCANJE`, `MTP_NAROCILNICE`, `PREVERJANJE_KZZ`, `ONLINE_XML`, `IZD_POSILJKA_ZZZS`, `IZD_CENIK_ZZZS`, `IZD_CENIK_LINK`, `IZD_IZJEME_MED_STORITVAMI`, `IZD_FIZIO_POSTOPKI_49`, `CAKALNA_KNJIGA`, `CAKALNA_KNJIGA_LOG`, `CK_INI`, `TERMINI_IVZ`, `GETFREESLOTS`, `AMBULANTA`, `VZS`, `ZBIRPODATKOV`, `ZASEDBA`, `REZ_PRO_OPOMBE`, `KRONOLOGIJA`, `GDPR_OBRAVNAVA`, `GDPR_CK` |
| **`DBRECEPC`** (`dbRecepcija`) | **Skupna in hotelska HIS baza** | `GOST`, `CRMGOST`, `CRM_GOST_*`, `OSEBJE`, `OSEBJE_GESLA`, `PRIORITETE_PROJEKTOV`, `PRIORITETE_SKUPINE`, `PRIORITETE_OSEBJA`, `PARTNER`, `STR_MESTO`, `DRZAVA`, `POSTA`, `TARIFA`, `VALUTA`, `JEZIKOVNA_SKUPINA`, `STORITEV` (`VRSTA_STORITVE=7`), `STORITEV_NAZIVI`, `CENIK`, `CENIK_SEST`, `PROSTOR`, `INVERTI`, `PRIJAVA`, `PRIJAVA_AJPES`, `KNJIGA_GOSTOV`, `PREMESTITEV`, `REZERVACIJA`, `REZERV_DOLOCILA`, `REZERV_STORITVE`, `REZERV_DOKUMENTI`, `NAPOTNICA`, `KARTPRIJ`, `KUPONI`, `KUPON_AKCIJE*`, `F_POS`, `F_POSLOVNI_PROSTOR`, `F_RACUNI`, `INI_PRINTER`, `GDPR_GOST`, `GDPR_PARTNER`, `GDPR_OSEBA` |
| **`GASTRO`** | **POS / Blagajne / Športni ceniki** | `BLAGGL`, `BLAGVR`, `BLAGPLA`, `CENIKGL`, `CENIKVR` (uporabljeno v `UnitBlagajna.pas` in `PlaciloTenis.pas`) |
| **`DBGKSK`** (`GK` / `SK`) | **Glavna knjiga in Saldakonti** | `GKSK_GL`, `GKSK_VR` (prenos faktur in plačil prek `UnitPrenosVSK.pas` in DLL `psr_gk`) |
| **`DBREMOTE`** | **Opcijska oddaljena recepcija** | Aktivna ob `[PARAMETRI] REMOTERECEPCIJA=DA` in `globrec = 'REC2'` |

- **Podprti RDBMS gonilniki:** Oracle (`DriverID=Ora`, `NLS_LANG=SLOVENIAN_SLOVENIA.EE8MSWIN1250`), MS SQL (`DriverID=MSSQL`) in ODBC (`ENCRYPT=1` šifrira geslo v INI s HEX + XOR ključem `'Zrinski'`).

### 0.3 Sekvence, števci in globalni semafor razporejanja
1. **Univerzalne sekvence ([DataAIOsnovaSeq.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/Skupni/DataAIOsnovaSeq.pas)):**
   - **Oracle (`SekvenceVTabeli = 0`):** `SELECT <IME>.NEXTVAL FROM DUAL` (ob `ORA-02289` samodejno izvede `CREATE SEQUENCE <IME> INCREMENT BY 1 START WITH 1 ORDER NOCACHE`).
   - **MS SQL (`SekvenceVTabeli = 1`):** enovrstične tabele `<IME> (AI INT)` z optimističnim zaklepanjem `UPDATE <IME> SET AI = :Nov WHERE AI = :Stari`.
   - **`dmAIOsnovaSeqZDR` (`DBZDR`):** `OBRAVNAVA_ID`, `URNIK_OSN_AI`, `URNIK_TER_AI`, `PRILOGA_AI`, `EPREDLOG_ID`, `DOKUMENT_AI`, `ZASEDBA_SEQ`, `REZ_PRO_ID`.
   - **`dmAIOsnovaSeqRCP` (`DBRECEPC`):** `GOST_ID`.
   - **`dmAIObrav` ([DataAiObrav.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/DataAiObrav.pas), `DBZDR`):** števci zaključkov in obračunov `AIZAKLJUC`, `ZAKLANAL`, `STEV_OBRAC`.
   - **`DataAicakalna.pas` (`DBZDR`):** tabela `AICAKALNA` za `CAKALNA_KNJIGA.CAKALNA_AI` + letni števci `AILETOSTORITEV`.
2. **Številčenje računov in knjižb ([DataAIKnjizbe.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/DataAIKnjizbe.pas) → `DBZDR.AIKNJIZBE`):**
   - Tabela `AIKNJIZBE (SKUPINA VARCHAR(7), ZAPOREDNA_STEVILKA FLOAT)` generira številke knjižb/računov `STEV_KNJ` glede na obrat, leto in `TIPI_KNJ.ZAPSTKNJ`. Servisna procedura `UpdateStevciAIKNJIZBE` poravna števce z `MAX(RACUNI.STEV_KNJ)`.
3. **Bazični semafor razporejanja (`DBZDR.SEMAFOR` v [FormOsnovaZaUrnik.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/FormOsnovaZaUrnik.pas)):**
   - Enovrstična tabela `SEMAFOR (SEMAFOR VARCHAR)` preprečuje sočasno avtomatsko razporejanje terminov: `Zakleni` izvede atomarni `UPDATE SEMAFOR SET SEMAFOR = '<FId>' WHERE SEMAFOR = 'X'`, `Odkleni` pa vrne `'X'` (ročni reset v *Pomoč → Reset razporejanja*).

### 0.4 Privilegiji (`PRIORITETE_*`), `KRONOLOGIJA` (`1009`) in ZVOP-2 (`DataGdpr.pas`)
- **Privilegiji ([UnitPrivilegiji.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/prioritete/UnitPrivilegiji.pas)):** Berejo se iz **`DBRECEPC`** (`PRIORITETE_PROJEKTOV`, `PRIORITETE_SKUPINE`, `PRIORITETE_OSEBJA`) za **`PROJEKT_ID = 51`** (ZIS) oz. **`55`** (ČK). Poleg menijskih postavk krmilijo ključne nemenijske spremenljivke:
  - `Vso_razporejanje`, `Zdr_Meritve`, `Zdr_Porocilo`, `Zdr_Vnos`, `vezana_knjiga_racunov`
  - `Lahko_Spreminja_ZZZS_St_Gosta`, `Lahko_Spreminja_Podatke_Gosta_z_ZZZS_St`, `Lahko_Spreminja_Stopnjo_Nujnosti`
  - `CRPP_Priprava_Dokumentov`, `CRPP_Potrditev_Dokumentov`, `CRPP_Oddaja_Dokumentov`, `CRPP_Dokumenti_Vseh_Odgovrnih_Oseb`, `CRPP_Novi_Dokumenti`
  - `eVrocanje_Prikaz`
  - *(Opomba za Web ZIS: po globalnih pravilih je v Web aplikacijah pisanje menijev v `PRIORITETE_PROJEKTOV` izklopljeno `allowMenuSync: false`, branje pravic in spremenljivk pa teče prek `@ros/core` `privilegeService`).*
- **Kronologija ([DataKronologija.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/DataKronologija.pas)):** Zapisuje v **`DBZDR.KRONOLOGIJA`** (sekvenca `KRONOLOG_AI`, fiksni **`OBRAT_ID = 1009`** `'TERME'`, `OSEBA_ID`, `DATUM`, `OPIS_OPERACIJE` do 200 znakov).
- **ZVOP-2 / GDPR sledljivost ([DataGdpr.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/NewLib/DataGdpr.pas)):** Beleži vse vpoglede brez KZZ, izpise, SMS obvestila, eSZBO izvoze in CRPP transakcije v **`DBZDR.GDPR_OBRAVNAVA`**, **`DBZDR.GDPR_CK`** ter **`DBRECEPC.GDPR_GOST` / `GDPR_PARTNER` / `GDPR_OSEBA`**.

### 0.5 Konfiguracija `Program.ini` in bazična tabela `DBZDR.CK_INI`
- **`Program.ini` ([Globals.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/Globals.pas)):** Krmili obrat (`stroskovnomesto`, `ObratRacuna`, `Blagajna`), režime (`Beauty`, `Wellness`, `ZdrObravnava`, `Ginekologija`, `CakalnaKnjiga`, `NacinRezervacije`), ZZZS On-line (`KarticaOnline`, `PotZaIHIS`, `DllZaIHIS`, `OnlineServer`, `OnlinePort`, `ZZZSStevIzvajalca`, `Dejavnost`, `OnlineLog`, **`GDatumUkinitvePZZ = 01.01.2024`**, `PlacnikiBrezKZZ`, `ObracunIzdatki`) ter module orodne vrstice (`kartoteka`, `Vrocanje`, `ePIZ`, `eKarPotrjevanje`, `IzdajaDN`, `MTP`, `IzdajaRecepta`, `IzdajaNapotnice`, `ClientON`).
- **`DBZDR.CK_INI` (`KLJUC`, `VREDNOST` — `TMainForm.IniPodatki`):** Centralna bazična konfiguracija za NIJZ eZdravje in Čakalno knjigo:
  - Identiteta izvajalca (`MedicalFacilityCode`, `MedicalFacilityName`, `Office*`, `SifraDejavnosti1/2`, `Okolje`, `Apikey`, `WebServicesVersion`),
  - Varnostna shema (`VirCertifikata` → samodejna določitev `KDP` za zdravnike / `NDP` za sestre, `URLZaSaml`, `URLVarnostnaShema`, `URLEuezX509`, `URLZvemApi`, `URLAbac`, `URLRdspApi`, `URLzVEMPlus`),
  - eNaročanje / eNapotnica (`URLeCakalneDobe`, `URLeNapotnice`, `URLeNarocanje`, `DefaultVeljavnostNapotice`),
  - CRPP in podpisovanje PDF (`CertPdfFile`, `CertPdfPass`, `CRPPDatotekaVBazi` `0/1/2`, `CRPPPotrditevZakleneDokument`, `CRPPPotrjevanjeDokumentovZZZSPlacnik`, `CRPPDiagnozaSamodejno*`, `CRPPSteviloDiagnoz`).

---

## 1. Glavno okno `Zdravstvo.DPR` — Orodni vrstici in krožni avtomat `KroznaIzbira(1..8)`

Glavno okno `TMainForm` ([MAIN.PAS](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/MAIN.PAS) / [MAIN.dfm](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/MAIN.dfm)) vsebuje dve operativni orodni vrstici ter avtomat `KroznaIzbira`, ki omogoča prehajanje med fazami obravnave istega pacienta brez ponovnega iskanja.

### 1.1 Orodna vrstica `TB_fontana` (hitre klinične in recepcijske akcije, INI `kartoteka=1`)

| Gumb / kontrola | Handler v `MAIN.PAS` | Odprta enota / klic | Poslovni proces |
| :--- | :--- | :--- | :--- |
| **`B_prijava`** | `Prijavaobravcanave1Click` | `KroznaIzbira(1)` → `DialogObravnav` | Odpiranje nove zdravstvene obravnave pacienta. |
| **`B_zakljucek`** | `Pregledzaklukov1Click` | `KroznaIzbira(4)` → `FormZakljuci` | Obračun / zaključevanje storitev obravnave. |
| **`B_izvid`** | `Izvid1Click` | `formRtfEditor` / `FormHTMLEditor` / `RecpWord` | Pisanje zdravniškega izvida / odpustnice iz šablone. |
| **`b_kartoteka`** | `Kartoteke1Click` | `FormKartoteka` / `FormPrilogeObravnav` | Centralna elektronska kartoteka in CRPP dokumenti pacienta. |
| **`cbOmejenDostop`** | Stikalo filtra | `FormKartoteka` | Filtriranje dokumentov kartoteke po dejavnosti / avtorju. |
| **Indikator `TShape`** | TCP status | `ZdravstvoClient` (`ClientON=1`) | Status povezave z lokalnim KZZ čitalcem čez RDP (rdeča/rumena/zelena). |

### 1.2 Orodna vrstica `TB_Online` (ZZZS On-line & NIJZ eZdravje, INI `KarticaOnline=1`)

| Gumb (+ pasica) | Handler v `MAIN.PAS` | Povezane enote | Natančna poslovna logika |
| :--- | :--- | :--- | :--- |
| **`RzPrijava`** | `RzPrijavaClick` | `UnitKarticaONL` (`IHIS2.dll`) | Prijava/odjava profesionalne kartice (PK), izpis imena na gumbu + avtomatska kontrola novih ZZZS pošiljk (`PreveriNovePosiljke`: cenik `22`, izjeme `51`, odgovori RIP `2`). |
| **`RzOnline`** | `RzOnlineClick` | `UnitKarticaONL.PreveriDelovanje` | Klic `VerifySystem` v `IHIS2.dll` za diagnostiko čitalca in ZZZS povezave. |
| **`RzKZZ`** | `RzKZZClick` | `KarticaOnlineMain`, `DataGosti` | Samostojno branje KZZ pacienta, uskladitev/kreiranje `DBRECEPC.GOST` (z varovalom AJPES prijave), avtomatski vpis osebnega zdravnika v `ZDR_NAPOTIL` (`VPIS='A'`) in zapis v `PREVERJANJE_KZZ`. |
| **`RzVrocanje`** | `RzVrocanjeClick` | `FormPregledEVrocanje` | Živi števec ZZZS eVročanja (`EVROCANJE`: neprebrani/nepovezani/napake); klik odpre pregled odločb in prenos v rezervacijo ali HIS napotnico. |
| **`RzEPIZ`** (+ `pnlEPIZ`) | `RzEPIZClick` | `FormPredlogiIzbranemuZdravniku` | Timer `TimerEPIZ` osvežuje čakajoče predloge imenovanemu zdravniku ZZZS (`EPREDLOG`) in ob čakajočih prikaže rumeno opozorilno pasico. |
| **`RzEKar`** (+ `pnlKartotekaPotrjevanje`) | `RzEKarClick` | `FormKartoteka` (`EZ_PRILOGE`) | Prikazuje število izvidov/odpustnic v statusu `'Pripravljeno'`, ki čakajo na 2-stopenjsko zdravniško RIZDDZ potrditev pred oddajo v CRPP. |
| **`RzPreverjanje`** | `RzPreverjanjeClick` | `UnitKarticaONL` | Posamično On-line preverjanje OZZ/PZZ zavarovanja (s KZZ ali z zakonskim razlogom brez KZZ). |
| **`RzSkupinskoPreverjanje`** | `RzSkupinskoPreverjanjeClick` | `FormDnevnikZakl` (`TipIzpisa=88`), `UnitKarticaONL` | Paketno On-line preverjanje zavarovanj brez KZZ (`Razlog='09'`) za vse paciente v `URNIKTER` v obdobju + osvežitev `URNIKTER.PREVERJENA_KZZ` + sled v `GDPR_OBRAVNAVA`. |
| **`RzFTH`** | `RzFTHClick` | `DialogPrenosVCK` (`FObravnava_Datum='D'`) | Operativni dnevni sprejem in realizacija ponovnih obiskov fizioterapije na eDelovni nalog (`2574K..2579K`). |
| **`RzMTP`** | `RzMTPClick` | `FormMTP` | On-line vpogled, izdaja in storno naročilnic za medicinsko-tehnične pripomočke (`MTP_NAROCILNICE`). |
| **`Rz_ezdravje`** | `Rz_ezdravjeClick` | `FormIzbiraEZdravje` (`1..20`) | Vstopni razdelilnik za vse module NIJZ eZdravja (eRecept, eNapotnica, eDN, Opravila, CRPP, Soglasja). |
| **`btnOdjavaPrijava`** | `btnOdjavaPrijavaClick` | `FormCitanjeOsebe*` | Hitri preklop uporabnika z avtomatsko odjavo ZZZS On-line in eZdravje sej. |
| **`BtnCovid`** (*Obdelave*) | `BtnCovidClick` | `DlgSeznamObdelav` / `FormCOVID` | Servisne administrativne obdelave (`ServisAdmin=1`). |
| **`btnEmailSend`** | `btnEmailSendClick` | SOAP `service1.asmx` | Šifriranje PDF z geslom (`PdfPassword`) in pošiljanje po e-pošti (`EmailSend`). |

### 1.3 Krožni avtomat prehodov `TMainForm.KroznaIzbira(1..8)`
Globalna spremenljivka `GIzbira` omogoča neprekinjeno verigo korakov nad isto `(TekociGost, TekocaObravnava)`:
- **`1`** (*Prijava obravnave* → `DialogObravnav.Dodajanje`) ↔ **`2`** (*Popravki obravnave* → `DialogObravnav.Spreminjanje`) ↔ **`3`** (*Storitve/Urnik* → `FormOsnovaZaUrnik` + samodejni preračun obračunskih FTH storitev `Func_NastaviStoritevFTH`) ↔ **`4`** (*Zaključki/Račun* → `FormZakljuci`) ↔ **`5`** (*Aktiviranje rezervacije* `'2' → '0'`) ↔ **`6`** (*eRecept* → `FormRecept`) ↔ **`7`** (*Izpisi kartončkov* → `FormIzbiraIzpisa`) ↔ **`8`** (*eNapotnica/eDN* → `FormNapotnica`).

---

## 2. Meni 1: `Šifranti - splošni`

| # | Menijska postavka (`MAIN.dfm` / `MAIN.PAS`) | Povezane enote (`Form` / `Dialog` / `Data` / `Report`) | Baza & Tabela (PK / sekvenca) | Polja, validacije in poslovne povezave |
| :-: | :--- | :--- | :--- | :--- |
| **1.1** | **Gostje** (`Gostje1Click`) | `zdravstvo\FormGosti.pas`, `zdravstvo\DialogGosti.pas`, `Skupni\DataGosti.pas`, `DataGostiOsnova.pas` | **`DBRECEPC.GOST`** (`GOST_ID`) | Skupni register pacientov in hotelskih gostov: `GOST_ID`, `PRIIMEK`, `IME`, `NAZIV`, `SPOL` (**vedno `'M'` ali `'Z'`**, nikoli `'Ž'`), `DAT_ROJSTVA`, `EMSO`, `ZZZSSTEV` (9), `NAS_ULICA`, `NAS_POSTA`, `NAS_KRAJ`, `OBCINA_ID`, `DRZAVA_ID`, `POKLIC_ID`, `DEJAVNOST_ID`, `STOPNJA_IZOB`, `STAN`, `TIP_OS_DOK`, `ID_OS_DOK`, `TEL`, `TEL_GSM`, `EMAIL`, `DAVCNAST`, `POPUST_ID`, `CRM_ID`, `INDEKS`, `JEZIK_SK`. **Varovala:** kontrola duplikatov `sqlVnesen`; zaklep `ZZZSSTEV` in osebnih podatkov brez posebnih pravic; zaklep ob aktivni AJPES prijavi (`PRIJAVA_AJPES`); sprememba naziva kaskadno posodobi `DBZDR.OBRAVNAV.PRIIMEKIME`; dvosmerna sinhronizacija s `CRMGOST`. |
| **1.2** | **PZ prijavnica** (`PZprijavnica1Click`) *[Skrito]* | `Skupni\FormPristopnica.pas` | **`DBRECEPC`**: `GOST`, `CRM_GOST_*`, `GDPR_GOST` | Vpis pacienta v Program zvestobe (CRM) — v Web okolju že pokrito z aplikacijo **`ROS CRM (:3000)`**. |
| **1.3** | **Vrste plačil** (`Vrsteplail1Click`) | `FormVrstaPla.pas`, `DialogVrstaPla.pas`, `DataVrstaPla.pas` | **`DBZDR.VRSTEPLACIL`** (`VRSTA_ID`) | Plačilna sredstva ZIS blagajne *(POZOR: ni `GASTRO.NACPLAC`!)*: `VRSTA_ID`, `NAZIV`, `V_SK` (`'D'/'N'` prenos v saldakonte), `PLACANO`, `VALUTA_ID`, `KREDITNAK`, `RACUN_NAZIV`, `KONTO_ID`, `PARTNER_ID`, `VRDOK`, `PARTNER_VNOS`, `V_UPORABI`, `F_PLACILO` (FURS oznaka), `CRM`. |
| **1.4** | **Podlage** (`Podlage1Click`) | `FormPodlage.pas`, `DialogPodlage.pas`, `DataPodlage.pas` | **`DBZDR.PODLAGE`** (`PODLAGA` VARCHAR 6) | ZZZS šifra zavarovalne podlage OZZ + vezava na `KATEGORIJE_Z.KATEGORIJA`. Polni se iz KZZ On-line v `OBRAVZAV`. |
| **1.5** | **Standardi** (`Standardi1Click`) | `FormStandardi.pas`, `DialogStandardi.pas`, `DataStandardi.pas` | **`DBZDR.STANDARDI`** (`STANDARD` VARCHAR 3) | ZZZS standardi zdraviliškega zdravljenja / rehabilitacije (`OBRAVNAV.STANDARD`, `STANDARD2`, prevzem HIS rezervacij, statistika). |
| **1.6** | **Zunanji zdravniki** (`Zunanjizdravniki1Click`) | `FormZdr_napotil.pas`, `DialogZdr_napotil.pas`, `DataZdr_napotil.pas` | **`DBZDR.ZDR_NAPOTIL`** (`ZAP_ST`) | Register napotnih in osebnih zdravnikov: `ZAP_ST`, `NAZIV`, `REG_ST` (RIZDDZ/BPI), `USTANOVA` (F2 → `DBRECEPC.PARTNER`), `VPIS` (`'R'` ročni / `'A'` avtomatski iz KZZ On-line ali eNapotnice — zaklenjen ob `GBlokadaPopravkaZdravnika`), poštni naslov in `EMAIL_ZDR_FTH` za pošiljanje FTH izvidov. |
| **1.7** | **Natisni naslov gosta** (`Natisninaslovgosta1Click`) | `dialogGumbi.pas`, `ReportNalepka.pas` | `DBRECEPC.GOST` | Hitri izpis nalepk z naslovom izbranega gosta (`ListaVsehGostov`). |
| **1.8** | **Natisni na kuverto** (`Naslovnakuverto1Click`) | `dialogGumbi.pas`, `ReportKuverta.pas` | `DBRECEPC.GOST` | Tisk naslova izbranega gosta neposredno na kuverto. |
| **1.9** | **Popusti** (`Popusti1Click`) | `Skupni\FormPopusti.pas`, `DialogPopusti.pas`, `zdravstvo\DataPopusti.pas` | **`DBZDR.POPUST`** (`POPUST_ID`) | Šifrant popustov ZIS *(POZOR: ni `DBFAKT.POPUST`!)*: `POPUST_ID`, `NAZIV`, `ODSTOTEK` (`<=100`), `ZNESEK`, `V_UPORABI` (`1/2`). Pravilo: `ODSTOTEK` in `ZNESEK` ne smeta biti hkrati `<> 0`; vsako spremembo beleži v `KRONOLOGIJA` (`1009`). |

---

## 3. Meni 2: `Zdravniški del` *(skrit / aktiviran po INI in pravicah)*

- **Menijska postavka:** `Zdravniški del → Sprejem gosta` (`Sprejemgosta1Click` v `MAIN.PAS`).
- **Povezane enote:** `FormObravnavSQL.pas`, `DialogZdrStor.pas` (`TDlgZdrStor`), `DialogZdrStor2.pas` (`TDlgZdrStor2`), `ReportZdrStor2.pas`.
- **Baza in tabele (`DBZDR`):** `OBRAVNAV`, `OBRAVZAV`, `OSN_URN`, `Z_TEKSTI`, `Z_TEKSTI_SIFRANT`, `M_COOKIE`.
- **Poslovni proces (dva režima glede na INI `ZdrObravnava` / `GZdrObravnava`):**
  1. **Klasični zdravniški sprejem (`GZdrObravnava = False` → `DialogZdrStor.pas`):**
     - Zdravnik ob sprejemu pacienta vnese glavno `DIAGNOZA`, `OZNAKASKUPINE` in tri klinična besedila v `Z_TEKSTI` (`SIFRA_ID = 1` Anamneza, `2` Zaznamek, `3` Odpust; deljeno na 254-znakovne vrstice po `ZAPOREDJE_ID`) ter predpiše terapije v `OSN_URN` (`ZDRAVNIK_DANE = 1`). Če je terapija že razporejena (`STEVRURN > 0`), je brisanje blokirano.
  2. **Napredni zdravniški sprejem (`GZdrObravnava = True` → `DialogZdrStor2.pas`):**
     - Dinamično generira zavihke kliničnih zapisov po šifrantu `Z_TEKSTI_SIFRANT`.
     - Omogoča **kopiranje posameznega zavihka ali celotnega kompleta besedil in terapij iz šablonske obravnave** (`STAT_OBR = '7'`).
     - V živo sešteva ZZZS točke obravnave (opravljene, planirane, avtomatske iz `PLA_STOR`), omogoča odpiranje zunanjega spletnega funkcionalnega ocenjevanja prek SSO žetona v `M_COOKIE` in izpis `ReportZdrStor2`.

---

## 4. Meni 3: `Šifranti - zdravstvo`, projekt `Zdr_sifrant.DPR` in primerjava z `@ros/skupni`

### 4.1 Operativni zdravstveni šifranti v `Zdravstvo.DPR` (`Šifranti - zdravstvo`)

| # | Menijska postavka (`MAIN.PAS`) | Povezane enote | Tabela v `DBZDR` (PK) | Ključna polja in poslovna vloga |
| :-: | :--- | :--- | :--- | :--- |
| **3.1** | **Delovna mesta** (`Delovnamesta1Click`) | `FormDelovnamesta`, `DialogDelovnaMesta` (2 zavihka: *Osnovni*, *Web*), `DataDelovnamesta` | **`DEL_MEST`** (`SIFRADLM` VARCHAR 5) | **`TIP__DLM`**: `'1'` = elementarno DM (vodi `OSN__TAB` in `TAB__TER`), `'2'` = skupinsko/zbirno DM (`ZBIR_DLM`). Polja: `OPIS_DLM`, `SIFRASTM` (4-stopenjski fallback `DolociUstreznoSTM`), `TERAPEVT`, `KNJ_SIFRADLM` / `KNJ_OPIS_DLM` (za analizo maks. razpoložljivosti), delovne ure in zavihek *Web* (`WEB`, `URA_OD..DO`, `PON__OTB..NED__OTB`). |
| **3.2** | **Prostori** (`Prostori1Click`) | `FormProstori.pas` | **`PROSTORI`** (`PROSTOR_ID` VARCHAR 7) | Šifrant fizičnih kabin/ordinacij (`PROSTOR_ID`, `NAZIV`, `OZNAKA`). |
| **3.3** | **Storitve** (`Storitve1Click`) | `FormZstoritve`, `DialogZstoritev` (2 zavihka), `DataZStoritve` | **`STORITVE`** (`SIF_STOR` NUMBER) | **Zavihek 1 (Terapije & Obračun):** `SIF_STOR`, `OPISSTOR`, `SZELSTOR` (Zelena knjiga ZZZS), `VRSTSTOR` (`2`=oskrbni dan, `3`=med. storitev, `7`=zdr. dan), `TOCKSTOR`, `TRAJSTOR` (min), `RAZMSTOR` (min obveznega počitka), `SKUPSTOR`, `HKRSTOR` (hkratnost), `FILTER` (`'D'/'N'`), `SIFRASTM`, `PROSTORJE`, `SIPOST` (FTH postopek `IZD_FIZIO_POSTOPKI_49`), `KONTO_ID`, `V_UPORABI`. **Zavihek 2 (ČK / eZdravje / Web):** `SIFRA_VZS`, `SIFRA_VZS_STARA`, `ESZBO_SIFRA_VZS`, `AMBULANTA_IVZ`, `SLUZBA_IVZ`, `NUJNOST_IVZ`, `OZNAKA_PREGLEDA_IVZ`, `PREHITEVA_IVZ`, `PREHITEVA_PREDNOSTNO_IVZ`, `POROCA_IVZ`, `SABLONA_IVZ`, `SIF_STOR_TERMINI_IVZ` (nosilna storitev za kvote `TERMINI_IVZ`), `TERMIN_CK_ALI_VRSTA` (`'1'`/`'2'`), `DIAGNOZA_OD..DO`, `WEB`. Metoda `InterniPrenosNarecepcijo` storitev samodejno sinhronizira v **`DBRECEPC.STORITEV` (`VRSTA_STORITVE = 7`)**! |
| **3.4** | **Storitve-delovna mesta** (`Storitvedelovnamesta1Click`) | `FormStordm`, `DialogStordm`, `DataStordm` | **`STOR_DLM`** (`SIF_STOR + SIFRADLM`) | M:N matrika dovoljenih DM za storitev. **Strogo pravilo `PodatkiZaZacetneTermine`:** vse storitve na istem elementarnem `SIFRADLM` morajo imeti **enak `HKRSTOR`**, kvant `TRAJ_OTB` pa je največji skupni delitelj (zaokrožen na 5 min) njihovih `TRAJSTOR`! |
| **3.5** | **Storitve-Prostori** (`StoritveProstori1Click`) | `FormProstoriStoritve` | **`STOR_PROSTOR`** (`SIF_STOR + PROSTOR_ID`) | M:N povezava storitve s prostorom in `PRIORITETA`. |
| **3.6** | **Skupine storitev** (`Skupinestoritev1Click`) | `formSkupineZS`, `dialogSkupineZS`, `DataSkupineZS` | **`SKUPINAZS`** (`SKUPINA_ZS_ID`) | Grupiranje storitev za filtre v ČK, kartoteki in poročilih. |
| **3.7** | **Paketi PZZ** (`PaketiPZZ1Click`) | `FormPaketi_PZZ`, `DialogPaketi_PZZ`, `DataPaketi_PZZ` | **`PAKETI_PZZ`** (`PAKET` VARCHAR 7) | Vezava ZZZS On-line šifre PZZ zavarovalnice (`SIFRAZAV`) na `DBRECEPC.PARTNER` (`SIF_ZAV`). |
| **3.8** | **Vrednosti tock** (`Vrednostitock1Click`) | `FormVrednostiTock`, `DialogVrednostiTock`, `DataVrednostiTock` | **`VREDTOCK`** (`STEV_CEN + DAT_CEN + VRSTSTOR`) | Časovno veljavna EUR vrednost ZZZS točke za izračun cene `TOCKSTOR * VRED_CEN` pri točkovnih plačnikih (`CEN_TIP = 'T'`). |
| **3.9** | **Tipi knjižb** (`Tipiknjib1Click`) | `FormTipiKnjizb`, `DialogTipiKnjizb`, `DataTipiKnjizb` | **`TIPI_KNJ`** (`TIP_KNJ` VARCHAR 3) | Vrste listin/računov, predznak (`+/-`), skupina števca `ZAPSTKNJ` v `AIKNJIZBE`, `ZBIRNIDN` (`'D'` zbirni obračun OZZ/PZZ, `'N'` posamični račun) in `ZAPADLOST` (privzeto 15 dni). |
| **3.10** | **Plačniki** (`Placniki1Click`) | `FormPlacniki`, `DialogPlacniki`, `DataPlacniki` | **`PLACNIKI`** (`PLACNIK` VARCHAR 3) | **Osrednji obračunski profil obravnave:** deleži kritja `ODS_ZZZS` + `ODS_ZAV` + `ODS_GOST`, izvor cen (`CEN_TIP`: `'T'`=`VREDTOCK` vs. `DBRECEPC.CENIK`), tipi računov (`TDOKGOST`, `TDOKZAVOD`, `TDOKZAVAR`, `TDOKKONVENCIJA`), `ZAVODPLA` (`'1'`=ZZZS), `RAZL_OBR`, `VSE_OBR`, `SLUZBA_IZVAJALCA`, `SIFRAVRSLISTINEOZZ`, `PREVREC` (prenos na HIS sobo), `KONTO_ID`. |
| **3.11** | **Placnik-storitev** (`Placnikstoritev1Click`) | `FormPlaStor`, `DialogPlaStor`, `DataPlaStor` | **`PLA_STOR`** (`PLACNIK + SIF_STOR`) | Avtomatske dnevne/pavšalne storitve po dnevih bivanja (`TIP_NAST = '1'..'8'`: vsi dnevi, samo 1. dan, brez 1. dne, brez zadnjega dne, 1. in zadnji dan, vsaki 2. dan...). |
| **3.12** | **Opisi za ZZZS** (`OpisizaZZZS1Click`) | `FormZZZSOpisi`, `DialogZZZSOpisi`, `DataZZZSOpisi` | **`ZZZSOPIS`** (`PLACNIK`) | Šifre in opisi vrstic na zbirnih zahtevkih in prilogah OZZ/PZZ/konvencij. |
| **3.13** | **Davki-Plačnik** (`DavkiPlanik1Click`) | `FormDavkiPla`, `DialogDavkiPla`, `DataDavkiPla` | **`DAVKIPLA`** (`PLACNIK + VRSTASTOR`) | Določa davčno stopnjo (`DBRECEPC.TARIFA`) oz. oprostitev po 42. členu ZDDV-1 glede na plačnika in vrsto storitve. |

### 4.2 Dodatni nacionalni šifranti in filtri v samostojnem projektu [Zdr_sifrant.DPR](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo_sifrant/Zdr_sifrant.DPR)
`Zdr_sifrant.DPR` pokriva 22 menijskih postavk v treh aktivnih menijih:
1. **`Šifranti - splošni` (19 postavk v `DBZDR`):**
   - `KATEGORIJE_Z` (*Kategorije zavarovanca*), `TIPI_ZAVAROVANCA` (*Tipi zavarovanca*), `RAZ_OBRAVNAVE` (*Razlogi obravnav `01..09`*), `VSE_OBRAVNAVE` (*Vsebine obravnav*), `NAPOTITEV` (*Napotitve* za NIJZ BSO), `STANI` (*Zakonski stan*), `IZOBRAZBE` (*Stopnja izobrazbe*), `POKLICI` (*Poklici SKP*), `DEJAVNOSTI` (*Dejavnosti SKD*), `OBCINE` (*Občine* + `PODROCJE`), `PODLAGE`, `STANDARDI`, `VRSTE_PREG` (*Vrste pregledov*), `DIAGNOZE` (*MKB-10 brez pike*, `OPROSCEN`, `SKOBOLEVOSTI`), `SKOBOLEVOSTI` (*Skupine obolevosti*), `SLUZBE_IZVAJALCA` (*VZD dejavnosti*), `VRSTEPLACIL`, `KONVENCIJE` (*Države konvencij / EUKZZ*), `MTP` (*Medicinsko-tehnični pripomočki*).
2. **`Filtri` (2 postavki v `DBZDR` za razporejevalnik terapij):**
   - `Filtri → Storitve in DM` (`FormFil_Stor1` / `Dialogfil_stor1` → **`FIL_STOR1`**: soodvisnost in izključevanje med `DM` in `DM1..DM5` za kombinacije storitev `STORITEV1..5`).
   - `Filtri → Ponovitve na DM` (`FormFil_Stor2` / `Dialogfil_stor2` → **`FIL_STOR2`**: kapica `MAXPONOVITEV` sočasnih izvajanj storitve čez nabor `DM1..DM20`).
3. **`Tuji nazivi → Storitve` (`FormStoritveOsnova.Prikaz([7])` + `FormTujNaziv`):**
   - Večjezični prevodi zdravstvenih storitev v **`DBRECEPC.STORITEV` (`VRSTA_STORITVE = 7`)** in **`DBRECEPC.STORITEV_NAZIVI`** za tujejezične kartončke terapij in račune.

### 4.3 Navzkrižna primerjava z `@ros/skupni` (`C:\GeminiCli\ros-node-shared`) in 3 kritične imenske kolizije
- **Že obstaja v `@ros/skupni` (100-% ponovna uporaba):**
  - `osebje` (`OSEBJE` — že vključuje ZIS zavihek `REG_ST_ZDRAVNIK`, `VRSTAZDRAVNIKA`, `VLOGANAPOTOVALCA`), `partnerji` (`PARTNER` — že vsebuje `ZZZS_OE_IZP` in `KLAVZULA`), `strm` (`STR_MESTO` — tipa `16` Zdravstvo in `17` Delovno mesto), `poste`, `drzave`, `regije`, `tarife`, `valute`, `jezikovne-skupine`, `konti` ter `ROS CRM (:3000)` za PZ prijavnico.
  - Pri `gosti` (`DBRECEPC.GOST` v `dodatniSifrantiDefs.js`) je treba v `@ros/skupni` dodati zavihek *ZIS / Zdravstvo* s stolpci `ZZZSSTEV`, `OBCINA_ID`, `POKLIC_ID`, `DEJAVNOST_ID`, `STOPNJA_IZOB`, `STAN`, `INDEKS` ter ZIS pravicama za zaklep `ZZZSSTEV`.
- **⚠️ 3 KRITIČNE IMENSKE KOLIZIJE (ne smejo se zamenjati!):**
  1. **Vrste plačil:** `@ros/skupni` `vrste-placil` kaže na `GASTRO.NACPLAC`, medtem ko ZIS uporablja **`DBZDR.VRSTEPLACIL`** (novi slug: `zis-vrste-placil`).
  2. **Popusti:** `@ros/skupni` `popusti` kaže na `DBFAKT.POPUST`, medtem ko ZIS uporablja **`DBZDR.POPUST`** s poljem `V_UPORABI` (novi slug: `zis-popusti`).
  3. **Delovna mesta:** `@ros/skupni` `delovna-mesta` kaže na vzdrževalni `GASTRO.DELOVNO_MESTO`, medtem ko ZIS uporablja terapevtski **`DBZDR.DEL_MEST`** (novi slug: `zis-delovna-mesta`).

---

## 5. Meni 4: `Delovna mesta` (Mreža zasedenosti, Urniki, Analitika in Terapevti)

| # | Menijska pot (`MAIN.dfm` / `MAIN.PAS`) | `TipIzpisa` | Enote (`Form` / `Dialog` / `Report`) | Opis procesa, barvne logike in SQL pravil |
| :-: | :--- | :-: | :--- | :--- |
| **4.1** | **Urnik** (`Urnik1Click`) *[Skrito]* | — | `FormUrnikTerapij.pas` | Neposreden vpogled v tabelo razporejenih terapij `URNIKTER`. |
| **4.2** | **Izpis urnika za posamezno DM** (`Izpisurnika1Click`) | `122` | `FormDnevnikZakl`, `ReportUrnikZaDM.pas` | Dnevni delovni nalog terapevta/kabine (`SIFRADLM LIKE DM+'%'`): ura, gost, obravnava (samoplačniki krepko), oznaka `'R'` za rezervacije (`STAT_OBR='2'`), soba, storitev, KZZ status `PREVERJENA_KZZ` in VIP/komentar. |
| **4.3** | **Izpis urnika za posamezno DM za obdobje** | `70` | `ReportUrnikZaDMObdobje.pas` | Celoten razpored prostih **in** zasedenih slotov (`TAB__TER` + `URNIKTER`) za DM v obdobju `DatOd..DatDo`. |
| **4.4** | **Seznam urnik za DM in dan** (`SeznamurnikzaDMindan1Click`) | — | `FormUrnikTerGrid.pas` | Živa preglednica za dan z iskalnikom `:PISKALNIK` (>2 znaka), timer osveževanjem, tiskanjem in izvozom `.XLS` / `.CSV`. |
| **4.5** | **Izpis urnika za več DM v skupini po uri** | `29` | `ReportUrnikSkupin.pas` (`kaj=1`) | Za skupinsko DM (`TIP__DLM='2'`) združi vsa podrejena elementarna DM (`ZBIR_DLM`) in uredi po **`URAZ_TER, SIFRADLM`**. |
| **4.6** | **Izpis urnika za več DM v skupini po DM** | `58` | `ReportUrnikSkupin.pas` (`kaj=2`) | Enak nabor podrejenih DM, grupiran po **`SIFRADLM, URAZ_TER`**. |
| **4.7** | **Izpis urnika za posamezno storitev** | `71` | `ReportUrnikZaStoritev.pas` | Seznam vseh naročenih pacientov za izbrani datum in `SIF_STOR` po urah. |
| **4.8** | **Mreža zasedenosti** (`Mreazasedenosti1Click`) | (`69`, `73`) | `FormDnevniGridZasedenosti.pas`, `DialogHotel.pas` | **Osrednji grafični planer ZIS** (3 načini: pregled obrata `F4`, mrežne rezervacije `TipIzpisa=69`, naročanje pacienta `F5`). Vrstice = elementarna DM (`F11` razširi naziv), stolpci = časovni kvanti + `'Pavza'`, kazalec obsega `Round(TRAJSTOR / TRAJ_OTB)` celic. **Barve celic:** siva = ni termina/pavza; **zelena (`'1'`)** = prosto (izpiše preostali `HKR__TER`); **rumena (`'5'`)** = tekoči pacient z isto storitvijo (`F9` sprosti!); **oranžna (`'2'`)** = tekoči pacient z drugo storitvijo; **rdeča (`'3'`)** = polno (`HKR__TER=0`). Nezaračunani termini so **krepko podčrtani**. Spodnja vrstica ob pomiku kaže gosta, sobo, storitev, terapevta in zaključek. |
| **4.9** | **Pregled zasedenosti** (`Pregledzasedenosti1Click`) | — | `FormIzbiraDMZaIzpis`, `ReportZasedenostDelovnihMest` | 31-stolpčna mesečna matrika (`1..31` dni × ure `URAZ_TER`) s številom prostih mest `HKR__TER` (dostopna tudi z `F2` v `FormOsnovaZaUrnik`). |
| **4.10** | **Procentualni pregled zasedenosti** | — | `ReportPregledZasedenosti.pas` | Letna 12-mesečna pivot tabela `%` zasedenosti po DM (`UNION ALL` živih `TAB__TER` + arhiva `ZGODOVINA`). |
| **4.11** | **Graf zasedenosti** (4 podmeniji: *Po dnevih / Po mesecih × Živo / Arhiv*) | — | `FormGrafZasedenosti.pas` | Interaktivni stolpčni in točkovni grafikon *Prosto vs. Zasedeno* iz `TAB__TER`+`OSN__TAB` oz. tabele `ZGODOVINA` (do 37 mesecev). |
| **4.12** | **Zasedenost DM glede na max razpoložljivost** | `102` | `ReportKolicineStoritevZasedenost.pas` | Primerjava dejansko opravljenih minut terapij iz `URNIKTER` po knjigovodskih skupinah `DEL_MEST.KNJ_SIFRADLM` proti teoretični kapaciteti `UreDneva × 60 × HKRATOTB` (`GUrDelavnik=12`, `GUrSobota=8`, `GUrNedelja=0`). |
| **4.13** | **On-line preverjanje zavarovanja → Vse obravnave / Neurejeno** | `89` / `90` | `ReportOnlinePreverjanja.pas` | Kontrolni izpis vseh (`89`) ali samo problematičnih (`90`) pacientov v `URNIKTER` pri javnih plačnikih (`ZAVODPLA=1`), kjer manjka On-line branje (`SIFPRPOD<>'11'`) ali OZZ/PZZ na dan terapije (`PREVERJENA_KZZ IN (0,2,3,4)`). |
| **4.14** | **Vpis terapevtov** (`Vpisterapevtov1Click`) | `67` | `DialogTerapevtStor.pas`, `DialogIzbiraTerapevta.pas` | Dodeljevanje dejanskega izvajalca (`URNIKTER.TERAPEVT` iz `OSEBJE` funkcije `20,21,-1005..-4005`) oz. komentarja za izbrani dan in DM. |
| **4.15** | **Lista rezervacij** (`ListaRezervacij1Click`) | `34` | `FormListaRez.pas` | Pregled in tisk vseh rezerviranih terminov (`URNIKTER` za `OBRAVNAV.STAT_OBR = '2'`) s krožnim sortiranjem `F7`. |
| **4.16** | **Brisani termini** (`Brisanitermini1Click`) *[Skrito]* | — | `DialogBrisaniTermini.pas` | Revizijski preglednik tabele **`URNIKTER_DEL`** (kdo `BRISAL_ID`, kdaj `DATUM_DEL` in s kakšnim `RAZLOG` je sprostil termin; na obravnavi dostopno s `F11`). |

---

## 6. Meni 5: `Termini` (Kapacitetni koledar delovnih mest)

| # | Menijska postavka (`MAIN.PAS`) | `TipIzpisa` | Enote (`Form` / `Dialog` / `Data`) | Bazične tabele in stroga poslovna pravila |
| :-: | :--- | :-: | :--- | :--- |
| **5.1** | **Začetni termini** (`ZaetniterminiOsnova1Click`) | — | `FormZacetnitermini`, `DialogZacetnitermini`, `DataZacetnitermini[Osnova]`, `ReportZacetniTermini` | Mesečne maske delovnega časa v **`OSN__TAB`** (`MESECOTB` `YYYYMM`, samo za elementarna DM `TIP__DLM='1'`; več izmen na DM mora imeti enak kvant `TRAJ_OTB`!). Označevanje z `F8`. **3 operacije:** 1) *Priprava naslednjega meseca* (kopira maske, preveri da v `URNIKTER` še ni terapij, preračuna `TRAJ_OTB` in `HKRATOTB`, postavi `IZRACOTB='0'`); 2) *Generiranje prostih terminov* (razbije delovni čas brez pavze `CASPZOTB..CASPKOTB` na kvante `TRAJ_OTB`, preskoči neaktivne dneve v tednu in praznike v `IZL__DAN`, vstavi slote v **`TAB__TER`** in označi `IZRACOTB='1'`); 3) *Brisanje meseca* (pred brisanjem samodejno arhivira dnevno statistiko v **`ZGODOVINA`**!). |
| **5.2** | **Termini za obdobje** (`erminizaobdobje1Click`) | — | `FormZacetnitermini` (`GlobTerminiObdobje`), `DialogZacetnitermini` | Generiranje izrednih/dodatnih terminov v `TAB__TER` samo za pod-interval dni `DanOd..DanDo` znotraj meseca (s kontrolo prekrivanja `GKontrolaTerminovZaObdobje = 1/2`), nato začasno vrstico v `OSN__TAB` prekliče (`CancelUpdates`), da stalna mesečna maska ostane nedotaknjena. |
| **5.3** | **Nedelovni dnevi** (`Izloitevdnevaiztermina1Click`) | — | `FormNitermina`, `DialogNitermina`, `DataNitermina` | Tabela **`IZL__DAN`** (`SIFRADLM` za posamezno DM ali **`'*'`** za vsa DM v ustanovi na `DATUMIZL`) — izloči dneve pri generiranju `TAB__TER`. |
| **5.4** | **Odstrani dan** (`Odstranidan1Click`) | `61` | `FormDnevnikZakl` (`DanDmUre`) | Naknadni izbris že zgeneriranih prostih slotov iz `TAB__TER` za DM, obdobje `DatumOd..Do` in uro `UraOd..Do`. **Varovalo:** če v `URNIKTER` v tem oknu obstaja vsaj 1 razporejen pacient, brisanje zavrne! Beleži v `KRONOLOGIJA` (`1009`). |
| **5.5** | **Prosti Termini** (`ProstiTermini1Click`) | `123` | `FormProstitermini`, `DialogProstitermini`, `DataProstitermini[Osnova]` | Neposredno pregledovanje in ročno dodajanje/zapiranje kvantov v **`TAB__TER`** (`KREIRTER='1'`, rdeče kadar `FLAG_TER<>'0'`). Vsebuje atomarni metodi `ZasediTermine` (z rollbackom ob vmesnem polnem kvantu) in `SprostiTermine`. |
| **5.6** | **Kontrola** (`Kontrola1Click`) *[Skrito]* | — | `FormKontrola`, `DataKontrolaOsnova` | Diagnostična primerjava dejanske zasedenosti iz `URNIKTER` (prek pomožne tabele `POMTER`) proti `TAB__TER` za izbrano DM in mesec. |
| **5.7** | **Kontrola sproščanja** (`miKontrolaSproscanjaClick`) *[Skrito]* | — | `DataProstiterminiOsnova.OpraviKontroloKapacitet` | Varovalo `PreveriKapaciteto`, ki pri sproščanju termina prepreči, da bi `TAB__TER.HKR__TER` kadarkoli presegel začetno hkratnost `OSN__TAB.HKRATOTB`. |
| **5.8** | **Zasedi po urniku** (`Zasedipourniku1Click`) *[Skrito]* | — | `MAIN.PAS` | Servisna rekonstrukcijska rutina za preračun `TAB__TER.HKR__TER` iz zapisov v `URNIKTER`. |
| **5.9** | **Premik terminov s terapijami** (`Premikterminovsterapijami1Click`) | `98` | `FormDnevnikZakl` (`Dan2DMUre`), `MAIN.PAS` | Paketna selitev tako razporejenih terapij (`URNIKTER`) kot kapacitetnih slotov (`TAB__TER`) z izvornega `LStaroDM` na ciljno `LNovoDM` v obdobju in urah. **5 obveznih pogojev:** 1) isto mesečno obdobje, 2) oba DM imata `IZRACOTB='1'`, 3) enak kvant `TRAJ_OTB`, 4) ciljno DM v tem oknu nima nobenega zapisa v `TAB__TER` (najprej *Odstrani dan*), 5) vse storitve v `URNIKTER` so v `STOR_DLM` dovoljene tudi na ciljnem DM! |

---

## 7. Meni 6: `Urniki` (Predpis terapij `OSN_URN` in algoritem razporejanja v `URNIKTER`)

Čeprav je vrhnji meni `&Urniki` (`Osnova za urnik` + `Urnik terapij`) v `MAIN.dfm` privzeto skrit (`Visible=False`), sta obe formi osrednje operativno jedro, ki se odpirata prek `Obravnava → Storitve obravnave` (`KroznaIzbira(3)`), `Rezervacije → Storitve rezervacije` in tipk `F6`/`F7`.

### 7.1 Osnova za urnik ([FormOsnovaZaUrnik.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/FormOsnovaZaUrnik.pas), `DialogOsnovaZaUrnik.pas`, `DataOsnovaZaUrnik[Osnova].pas`)
- **Tabela `DBZDR.OSN_URN` (PK `URNIK_OSN_AI`):**
  - Vezava: `(GOST_ID, OBRAVNAVA, ZAP_STEV)`, `SIF_STOR`, `SIFRADLM` (konkretno `'1'` DM, skupinsko `'2'` DM ali prazno = katerokoli iz `STOR_DLM`), `STEV_URN` (predpisano št.), `STEVRURN` (razporejeno št.), `DATODURN..DATDOURN` (znotraj `DAT_ZOBR..DAT_KOBR`), `URAZ_URN..URAK_URN`, `PERIOURN` (korak v dnevih; vpis `<>0` samodejno dvigne prioriteto `ZAPRAZP := 3`), `ZAPRAZP` (vrstni red razporejanja — manjša št. ima višjo prioriteto!), `VSOBOTO`, `VNEDELJO`, `ISTODM`, `ISTAURA`, `RAZP_FIL` (iz `STORITVE.FILTER`), `STAT_URN` (`'1'`=nerazporejena, `'2'`=razporejena), `PLACNIK`, `TERAPEVT`, `ZDRAVNIK_DANE`.
  - **Kaskada plačnika:** sprememba `OSN_URN.PLACNIK` prek `PoazurirajPlacnika` takoj preračuna plačnika, ceno in DDV na vseh nezaključenih vrsticah v `URNIKTER`.
  - **Varovalo zdravniškega predpisa (`ZDRAVNIK_DANE = 1`):** planer vrstice ne sme izbrisati in sme `SIF_STOR` zamenjati **samo** za storitev z identično šifro Zelene knjige (`STORITVE.SZELSTOR`)!
  - **Živa analitika točk in FTH razmerij:** sproti prikazuje opravljene, planirane, avtomatske (`PLA_STOR`) in prefakturirane točke ter pri fizioterapiji (`pnlPostopki`) delež **Temeljnih vs. Podpornih** FTH postopkov.
  - **Funkcijske bližnjice:** `F2` mesečna zasedenost DM, `F3` UKCM urnik, `F4` pregled mreže, **`F5` interaktivno razporejanje vrstice na mreži**, `F6` urnik storitve, `F7` urnik obravnave, **`F8` avtomatsko razporedi celo obravnavo**, `F9` tisk kartončka terapij (`ReportKartoncek` / `ReportKartonPalace` / `Dobrna`), **`F10` avtomatsko razporedi izbrano storitev**, `F11` brisani termini obravnave, `BtnZakleni` (`ZAKLENJENO='Y'`), `BtnSpremeni` (`TipIzpisa=84` — samo širjenje datumov obravnave).

### 7.2 7-stopenjski algoritem avtomatskega razporejanja (`RazporediObravnavo`)
1. **Zaklep `SEMAFOR`** (`'X' → '<FId>'`) in kontrola, da `MAX(STEV_URN)` ne presega števila dni obravnave (največ 1 ponovitev iste vrstice `OSN_URN` na dan).
2. **Prioritetna ureditev** po `GOST_ID; OBRAVNAVA; ZAPRAZP; ZAP_STEV` za vse vrstice s `STAT_URN = '1'`.
3. **Izbor kandidatnih elementarnih DM** (`TIP__DLM = '1'` iz `STOR_DLM`); storitve brez DM zapiše na virtualno DM **`'99999'`** ob uri **`'0001'`**.
4. **Izračun dnevnega koraka:** fiksni `Korak = PERIOURN` (če `<> 0`) ali enakomerna porazdelitev `StDni div Vseh` z drugim prehodom čez vmesne dneve; trajanje zaokroži navzgor na večkratnik `OSN__TAB.TRAJ_OTB`.
5. **Faza 1 — Točna ura (`RazporediStoritevNaTocenCas`):** kadar je `ISTAURA='D'` ali `not GPreskociIstoUro`, išče isto uro čez vse zahtevane dneve (upošteva `ISTODM`, `VSOBOTO`, `VNEDELJO`, `TerminUstrezaFiltru` in prostost pacienta z razmikom).
6. **Faza 2 — Poljubna ura (`RazporediStoritevNaPoljubniCas`):** če je `ISTAURA='N'` in Faza 1 ne uspe, za vsak dan posebej poišče prvo zvezno verigo prostih kvantov v `TAB__TER`.
7. **Atomarni All-or-Nothing zaključek:** šele ko uspejo **vse** vrstice `OSN_URN` v obravnavi, zapiše termine v `URNIKTER`; če katerakoli storitev ne najde dovolj terminov, **povrne vse začasno zasedene slote v `TAB__TER` za celotno obravnavo**!

### 7.3 Urnik terapij (`URNIKTER`) — dvojni končni čas in aktivni prostorski filtri
- **Dvojni končni čas (`URA_KON` vs. `URA_KONRAZM`):**
  - **`URA_KON = URA_ZAC + TRAJSTOR`** zaseda kapaciteto delovnega mesta v **`TAB__TER`**.
  - **`URA_KONRAZM = URA_ZAC + TRAJSTOR + RAZMSTOR`** zaseda **pacienta** (kontrola `TerminZeIzbran`: `URA_ZAC < :NovaUraKonRazm AND URA_KONRAZM > :NovaUraZac` čez vse obravnave gosta, razen DM `'99999'`, s čimer je obvezni počitek `RAZMSTOR` zagotovljen v obe časovni smeri!).
- **Aktivni prostorski/kadrovski filtri (`TerminUstrezaFiltru` pri `STORITVE.FILTER = 'D'`):**
  - **`FIL_STOR1`**: preverja, da so sosednja/deljena delovna mesta `DM1..DM5` v `[UraZac, UraKon)` bodisi popolnoma prosta bodisi izvajajo samo združljive storitve `Storitev1..5`.
  - **`FIL_STOR2`**: preverja, da skupno število sočasnih izvajanj iste storitve čez `DM1..DM20` v `[UraZac, UraKon)` ne preseže `MaxPonovitev`.
- **Samodejna kontrola KZZ na dan terapije (`PREVERJENA_KZZ = 1..4`):** ob vsakem vpisu/premiku termina se preveri `PREVERJANJE_KZZ` na `DATUMTER`; vrstice brez polnega kritja (`<> 1`) so v `FormUrnikTerapij` izpisane **krepko**.

---

## 8. Meni 7: `Čakalna knjiga` in samostojni projekt `delphap7_marjan\Cakalna_knjiga\ZIS_CK.dpr`

### 8.1 Skupno jedro in razlika med `ZIS_CK.dpr` in vgrajeno ČK v `Zdravstvo.DPR`
- **Enotno izvorno jedro:** `Zdravstvo.DPR` neposredno prevaja enote iz mape [C:\GeminiCli\Zdravstvo\Delphi\delphap7_marjan\Cakalna_knjiga](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap7_marjan/Cakalna_knjiga) (`FormCK.pas`, `DialogCK.pas`, `DataCK.pas`, `DialogVpisPogojev.pas`, `FormTerminiIVZ*.pas`, `DialogTerminiIVZ.pas`, `DialogTerminiObdelava.pas`, `ReportCK*.pas`, `ReportPorociloCK.pas`, `FormIzpisCK.pas`, `UnitCakalniSeznam_v14.pas`), pri čemer je najnovejša `UnitListeCK.pas` (z `CakalniSeznam_14` in `ZapisCKVLOG`) v [delphap3\skupniNew\UnitListeCK.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/skupniNew/UnitListeCK.pas).
- **Samostojni [ZIS_CK.dpr](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap7_marjan/Cakalna_knjiga/ZIS_CK.dpr) (`MainCK.pas`/`.dfm`, `PROJEKT_ID = 55`):**
  - Namenjen specialističnim ambulantam, triažnim točkam in naročevalnim pisarnam brez celotnega terapevtskega ZIS-a.
  - Struktura menija `MainCK.dfm`:
    - Orodna vrstica: prijava s PK v ZZZS On-line (`RZPrijava`) + dostop brez KZZ (`TipIzpisa=19`).
    - Glavno okno `FormCK` (*Čakalna knjiga*), meni **`Termini`** (`Termini2Click` → `FormTerminiIVZ1`) in meni **`Izpisi`** (`Čakalna knjiga`, `Čakalna knjiga - Poročilo`, `Vpogled za paciente`, `Seznam ČK po statusu / s kontakti / po ambulantah`, `Preseganje dopustne čakalne dobe`, `Čakalni seznam` XML, `Kontrola ČK`, `Izvoz podatkov`).
- **4 mostne enote v `Zdravstvo.DPR` (povezava ČK ↔ Obravnava ↔ Urnik FTH ↔ Obračun):**
  1. [FormCKZdr.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/FormCKZdr.pas): pripne zapis ČK na ZIS obravnavo, v eZdravju izvede **`SprejemNaNapotnico`** (`VPISANA → VUPORABI`), zapiše `CAKALNA_KNJIGA.OBRAVNAVA_ID`, `DATUM_SPREJEMA`, `ZDRAVNIK_SPREJEMA_BPI` in po želji prenese storitev v `OSN_URN`.
  2. [DialogCKzdr.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/DialogCKzdr.pas): ob zaključku obravnave zaključi zapis v ČK (`STATUS_VPISA_ID='4'`, `STEV_KNJ`), v eZdravju pokliče **`PorabiNapotnico`** (`VUPORABI → IZKORISCENA`), vpiše utemeljenosti in poveže `ZAKLJUCI`.
  3. [DialogPrenosVCK.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/DialogPrenosVCK.pas) (`3.245` vrstic): za ponovne obiske fizioterapije na eDelovni nalog (`VZS 2574K..2579K`) iz terminov v `URNIKTER` avtomatsko generira in sinhronizira posamezne obiske v `CAKALNA_KNJIGA` in centralnem eNaročanju!
  4. [ReportCKZapisiOseb.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/ReportCKZapisiOseb.pas): statistika vpisov v ČK po referentih (`TipIzpisa=21`).

### 8.2 Podatkovni model Čakalne knjige (`DBZDR`)
- **Glavne tabele:**
  - **`CAKALNA_KNJIGA`** (`CAKALNA_AI` prek `AICAKALNA`, letna zaporedna št. `LETO + AILETOSTORITEV + ZAP_STEVILKA_VPISA`, >105 stolpcev),
  - **`CAKALNA_KNJIGA_LOG`** (avtomatski posnetek celotne vrstice prek `ZapisCKVLOG` ob vsaki spremembi!),
  - **`CK_INI`** (konfiguracija HOS/eZdravja),
  - **`TERMINI_IVZ`** (razpisani ambulantni termini in kvote: `AI`, `DATUM`, `URA`, `AMBULANTA_ID`, `ZDRAVNIK`, `VRSTA_STORITVE_ID`, `KAPACITETA`, `STATUS` `'1'`=odklenjen/`'2'`=zaklenjen, `STOPNJA_NUJNOSTI_ID`, `PREDNOSTNI_KRITERIJ_DANE`),
  - **`GETFREESLOTS`** (ponujeni prvi prosti termini za nacionalni sistem eNaročanja).
- **16 šifrantov ČK v `DBZDR`:** `AMBULANTA`, `AMBULANTA_SPECIALNOST`, `VZS`, `STOPNJA_NUJNOSTI` (`'1'` Nujno, `'4'` Zelo hitro, `'2'` Hitro, `'3'` Redno), `PREDNOSTNI_KRITERIJI`, `OMEJITEV_VPISA` (`'0'` brez omejitve), `MEDICINSKO_POGOJENO`, `STATUS_VPISA` (`'1'` Aktiven/čaka, `'2'` Neaktiven, `'3'` Umaknjen, `'4'` Zaključen/izveden), `STATUS_STORITVE`, `VRSTA_VPISA`, `VRSTA_OBRAVNAVE`, `VZROK_UMIKA` (pri šifri `'8'` obvezen prosti opis!), `VZROK_UMIKA_IZVOR`, `NACIN_UVRSTITVE_NA_SEZNAM`, `SKUPINA_STORITEV`, `SPECIALNOST`, `STRAN_IZVEDBE`.

### 8.3 Glavni procesi in zakonska pravila Čakalne knjige ([FormCK.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap7_marjan/Cakalna_knjiga/FormCK.pas) & [DialogCK.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap7_marjan/Cakalna_knjiga/DialogCK.pas) — `7.532` vrstic)
1. **4 zavihki dialoga `TdlgCK`:**
   - *1. Podatki* (5 sklopov: Storitev/VZS, Pacient + gumbi `Kartica` / `eNap/eDN` / `Prepis` / `Termin` / `Vsi termini` / `Opravila` / `Kontakt RDSP`, Vpis & Triaža `TRIAZA_BPI`+`TRIAZA_DATUM`, Plan izvedbe + 3 zakonske kljukice `WANTSSPECIFICDOCTOR` / `WASINFORMEDOFOTHERS` / `AWAREOFEXPIRATION` + `Koeficient`, Izvedba/Utemeljenosti oz. Umik),
   - *2. Dodatni podatki* (interni ključi, `PRVOTNI_DATUM_IZVEDBE`, `PRVI_MOZNI_DATUM_IZVEDBE`, V10 in SMS polja),
   - *3. On-line* (52-vrstični pregled vseh atributov podpisane eNapotnice z avtomatskim zaklepanjem izvornih polj `ZakleniOnlinePolja`),
   - *4. Log* (`CAKALNA_KNJIGA_LOG` po `DATUM_URA`).
2. **Prevzem eNapotnice / eDN in format `PrereservationID`:** Gumb `eNap/eDN` prebere listino v statusu `IZDANA`, preveri ujemanje `VZS` in nujnosti, prenese pacienta, MKB-10 in napotnega zdravnika ter ob shranjevanju pokliče `frmNapotnica.ObiskNaNapotnici`, ki v eNaročanju ustvari/prestavi/umakne 15-mestni `PRERESERVATIONUNIQUEIDENTIFIER = LPAD0(SifraIzvajalca,5) + Leto(2) + LPAD0(CAKALNA_AI,8)` (status `VPISANA`).
3. **Paketno upravljanje kvot `TERMINI_IVZ` (`DialogTerminiObdelava.pas`) in 8-nivojska kontrola kapacitet:**
   - Podpira *Kopiranje vzorčnega 7-dnevnega tedna na obdobje*, *Brisanje nezasedenih terminov* in *Prestavljanje terminov* (z nosilno storitvijo `STORITVE.SIF_STOR_TERMINI_IVZ`).
   - `PreveriProstoKapaciteto` preverja 8 kombinacij `(datum, ambulanta, pregled, ura, zdravnik)` glede na `TerminiKontrolaID1..8`; ročna prekoračitev zapiše v `KRONOLOGIJA` revizijski dogodek **`ČK OVERBOOKING`**.
4. **CTE algoritem prvega prostega termina brez prehitevanja vrste (`sqlTerminiOnline` / `GETFREESLOTS`):**
   - Poizvedba poišče zadnji zasedeni termin regularno čakajočega pacienta brez omejitev (`OMEJITEV_VPISA_ID = '0'`) in glede na `PREHITEVA_IVZ` / `PREHITEVA_PREDNOSTNO_IVZ` ponudi samo termine za njim (`Ai4/Datum4` za Zelo hitro, `Ai2/Datum2` za Hitro, `Ai3/Datum3` za Redno; `ResponseCode`: `Item01` točni, `Item02` okvirni, `Item04` ni termina) ter ob prvem vpisu shrani `PRVI_MOZNI_DATUM_IZVEDBE`.
5. **Kontrola zakonsko dopustnih čakalnih dob:**
   - **`'4'` Zelo hitro = `30` dni** (posodobljeno avgusta 2024 iz 14 dni), **`'2'` Hitro = `90` dni**, **`'3'` Redno = `180` dni** (`365` dni za ortopedijo `'909'`). Izjeme (brez prekoračitve): kontrolni pregled `'K'`, želja pacienta, medicinska indikacija ali zahteva določenega zdravnika.
6. **Koeficienti prenaročanja, `V10`/`I10` obveščanje (>60 dni), SMS in samodejna odpoved po 30/35 dneh:**
   - **`Koeficient`**: prek `ROS40` `VrniSeznamTerminovKandidatovZaPrenarocanje` pridobi kandidate in `REORDERINGCOEFFICIENT`.
   - **`I10` / `V10`**: zakonsko obveščanje pacientov, ki čakajo `> 60` dni in imajo do termina `< 20` dni, vsaj 10 dni pred terminom (`DATUM_OBVESTILA_2`, RTF izpis iz šablone `GKategorijaVabilo`).
   - **`SMS`**: validira mobilno št. `PATIENTMOBILE` in nastavi `SMS_TERMIN` za zunanji SMS pošiljatelj (`SMS_POSLAN`).
   - **`Avt. zaključek`**: prek `ROS40` `VrniSeznamTerminovZaAvtomatskiZakljucek` poišče termine, pretečene 30/35 dni brez poročanega sprejema/zaključka.

### 8.4 Matrika izpisov in obdelav Čakalne knjige (`DialogVpisPogojev.pas`, `TipIzpisa = 1..30`)

| `TipIzpisa` | Enota / Metoda | Opis izpisa ali obdelave |
| :-: | :--- | :--- |
| **`1`, `7`** | `ReportCK.PregledCK(..., 1)` | Klasični izpis Čakalne knjige (po datumu vpisa ali po planiranem datumu). |
| **`2`, `8`** | `ReportCK.PregledCK(..., 2)` | Anonimiziran javni vpogled v Čakalno knjigo za paciente. |
| **`3`, `4`** | `ReportCK.PregledCK(..., 3)` | Seznam ČK po izbranem statusu vpisa, zdravniku in stopnji nujnosti. |
| **`5`** | `ReportCK.PregledCK(..., 5)` | Seznam ČK s kontaktnimi informacijami pacientov za klicanje/vabljenje. |
| **`9`** | `ReportCK.PregledCK(..., Fizio)` | Seznam ČK po ambulantah (z opcijskim filtrom FTH storitve `SIF_STOR_FTH`). |
| **`10`** | `FormTerminiIVZ1` | Pregled in vzdrževanje razpisanih terminov in kvot `TERMINI_IVZ`. |
| **`11`** | `ReportCK.PregledCK` | Seznam ČK s kontakti po ambulantah in planiranem zdravniku. |
| **`12`** | `ReportPorociloCK.PorociloCK` | Mesečno statistično poročilo ČK (stanje čakajočih in čakalnih dob po VZS in nujnostih). |
| **`13`, `14`, `15`** | `FormIzpisCK` (način 1 in 2) | Seznam pacientov, ki presegajo dopustno čakalno dobo (v obdobju `13/15` ali na presečni dan `14`). |
| **`16`** / **`25`** | `UnitCakalniSeznam[_v14].pas` | XML izvoz čakalnih seznamov in čakalnih dob za NIJZ (`16` = stara shema v1.1; **`25` = aktualna shema `CakalniSeznam_v1.4.xsd`** za vse storitve s `POROCA_IVZ='1'`). |
| **`17`** | `ReportPorocilo1` / `FormIzpis1` | Kontrola ČK (iskanje podvojenih vpisov, neusklajenih zaporednih številk in datumov). |
| **`18`** | `FormIzpisCK.IzvozIzpisa1` | Tabelarični izvoz podatkov ČK v Excel / CSV. |
| **`19`** | `DialogVpisPogojev` | Vnos ZZZS št. in zakonskega razloga (`API018..045`) za On-line vpogled brez KZZ. |
| **`20`** | `DialogVpisPogojev` (`V10`) | Vnos datuma in načina 10-dnevnega obvestila za paciente s čakanjem `> 60` dni. |
| **`21`** | `ReportCKZapisiOseb` | Statistika vpisov v ČK po referentih (`OSEBA_ID`) in storitvah. |
| **`22`, `23`** | `ReportCK2.PregledCK2` (`I10`) | Seznam pacientov s čakanjem `> 60` dni in `< 20` dni do termina (neobveščeni `22` / vsi `23`). |
| **`24`, `26..30`** | `DialogVpisPogojev` | Servisna menjava `OBRAVNAVA_ID` (`24`), parametri eNapotnice/Opravil in izbira FTH terapevta pri eDN (`26..30`). |

---

## 9. Meni 8: `Obravnava` (Sprejem, HIS integracija, FTH poročilo, Zaključki in Virtualna Blagajna)

### 9.1 Statusni avtomat `OBRAVNAV.STAT_OBR` (`DataObravnav.pas`)

| Konstanta v kodi | Standardni ZIS (`Beauty=0`) | Beauty način (`Beauty=1`) | Pomen in prehodi |
| :--- | :-: | :-: | :--- |
| **`OBR_PROSTA`** | **`'0'`** | **`'3'`** | Aktivna, odprta zdravstvena obravnava. |
| **`OBR_ZAKLJUCENA`** | **`'1'`** | **`'4'`** | Dokončno zaključena obravnava (`DAT_ZAKL` izpolnjen; *Storno konca* vrne v `'0'`/`'3'`). |
| **`OBR_REZERVACIJA`** | **`'2'`** | **`'5'`** | Aktivna rezervacija terminov pred prihodom (*Aktiviranje* prestavi v `'0'`/`'3'`). |
| **`OBR_SABLONE`** | **`'7'`** | **`'7'`** | Šablonska obravnava (vzorčni nabor `OSN_URN` in besedil `Z_TEKSTI`). |
| **Wellness** | **`'8'`** | **`'8'`** | Wellness obravnava (`GWellness=True`). |
| **`OBR_REZ_ZAKLJ`** | **`'9'`** | **`'9'`** | Direktno obračunana rezervacija (`FOBR_REZ='R'`) ali hitri nakup *Brez rezervacije* (`'501'`). |

### 9.2 Popis postavk menija `Obravnava` in vseh 9 zavihkov `DialogObravnav.pas` (`9.286` vrstic)

| # | Menijska postavka (`MAIN.PAS`) | Povezane enote | Ključni procesi |
| :-: | :--- | :--- | :--- |
| **8.1 / 8.2** | **Prijava obravnave** (`Prijavaobravcanave1Click`) & **Popravki obravnave** (`Popravkiobravnave1Click`) | `FormObravnavSQL`, [DialogObravnav.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/DialogObravnav.pas), `DataObravnav`, `DataObravZav`, `DialogGostTZO`, `DialogHotel`, `FormGostjeVSobi`, `FormHotelskiPaket`, `FormIzbiraRez` | Urejanje 1:1 para tabel **`DBZDR.OBRAVNAV`** + **`DBZDR.OBRAVZAV`** (`OBRAVNAVA_ID`). Zgornja glava ureja gosta (`GOST`), KZZ On-line branje (`B_kartica`, `BtnNadst`, `B_TZO`), HIS povezave (`Hotel`, `Paket HIS`) in klinične bližnjice (`CK`, `Seznam eNap`, `Kar` CRPP, `His` dokumenti, `eV` eVročanje, `eP` ePIZ). Spodnji gumbi (`btnOkStor`, `btnOkZak`, `BtnRecept`, `BtnIzpisi`, `BtnNapotnica`) vodijo v `KroznaIzbira(3..8)`. |
| **8.3** | **Storitve obravnave** (`Storitveobravnave1Click`) | `KroznaIzbira(3)` → `FormOsnovaZaUrnik` | Predpis in razporejanje terapij (`OSN_URN` → `URNIKTER`); ob izhodu za ZZZS FTH (`ZZZS_PLACNIK=10`) samodejno preračuna obračunske storitve `F0001..F0008` (`Func_NastaviStoritevFTH`). |
| **8.4** | **Brisanje obravnave** (`Brisanjeobravnave1Click`) | `MAIN.PAS` → `preverjanjebrisanja` | Dovoljeno **samo**, če je praznih vseh 8 odvisnih tabel: `OSN_URN`, `ZAKLJUCI`, `MTP_NAROCILNICE`, `ERECEPT`, `EZ_NAPOTNICA`, `CAKALNA_KNJIGA`, `URNIKTER`, `EVROCANJE`. |
| **8.5 / 8.6** | **Zaključki samoplačnikov** (`Zakljuki1Click`) & **Zaključki** (`Pregledzaklukov1Click`) | `FormZakljuci`, `DialogZakljuci`, `DataZakljuci[Osnova]`, `DialogZakljuckiAnalitika`, `DataZakljuckiAnalitika[Osnova]`, `UnitBlagajna`, `DialogDelitevRacuna` | Celoten obračunski in blagajniški sklop obravnave (pri *Zaključkih samoplačnikov* filtrira `GZakljPlacnik = '5 ali 9'`; pred odprtjem prikaže CRM opombe `FormOpombeCrmGost`). Podrobno opisan v **točki 9.3** spodaj! |
| **8.7** | **Izpisi** (`Izpisi1Click`, `KroznaIzbira(7)`) | `FormIzbiraIzpisa.pas` (`1..23`), `FormDnevnikZakl` (`TipIzpisa=48`) | Tiskanje mapic, zdravstvenih kartonov, terapevtskih kartončkov z urnikom (`ReportKartoncek`, `ReportKartonPalace[2]`, `ReportKartonckaDobrna[Nov]`, `PrvaStran`), nalepk (`ReportNalepk[Zrece]`), papirnega recepta in RTF soglasja za terapijo. |
| **8.8** | **Fizioterapevtsko poročilo** (`Fizioterapevtskoporocilo1Click`) | `DialogFizStor.pas`, `ReportFizioPorocilo.pas` | Zaključno FTH poročilo za napotnega/izbranega zdravnika (`OBRAVZAV`, `IZD_FIZIO_POSTOPKI_49`, `ZAKLANAL_DODATEK`, `Z_TEKSTI` `2/3/10`), dodajanje faksimila podpisa terapevta, shranjevanje PDF v **`EZ_PRILOGE`** (za CRPP) in šifrirano pošiljanje na `EMAIL_ZDR_FTH`. |
| **8.9** | **Storno konca** (`Stornokonca1Click`) | `MAIN.PAS` → `ProcStornokonca` | Ponovno odpre zaključeno obravnavo (`'1' → '0'` oz. `'4' → '3'`), pobriše `DAT_ZAKL` in zapiše v `KRONOLOGIJA` (`1009`) — zavrne, če ima isti gost pri istem plačniku že drugo odprto obravnavo! |

#### Devet zavihkov `pcObravnav` v `DialogObravnav.dfm` + HIS mostovi
1. **`TabOsnova` (*Osnova*):** `DAT_ZOBR..DAT_KOBR`, `DAT_PREG`, `SOBA`, `PLACNIK`, `STANDARD`/`STANDARD2`, `NADALJEVANJE`, `TIP_PROGRAMA`, `H_STORITEV`, sprejemne in zaključne MKB-10 diagnoze (`DIAGNOZA*`, `DIAGNOZA_ZAK_KRON`, `ZUNANJIVZROK` obvezen za poškodbe `S00..T98`), `ZDR_LEC`, `VRSTAPREGLEDA`, `AKON_OBR`, `POPUST`, `ZAVODOBR`, `ZAVAROBR`, `RIO`/`RIZ`, `PARTNER_ID`+`POGODBA_ID`, `KONVENCIJA*`, `SKRBNIK_OBRAVNAVA_ID`.
2. **`tabZavarovanje` (*Zavarovanje*):** OZZ (`TIP_ZAVAROVANCA`, `PODLAGA`, `KATEGORIJA`, `REG_STEV`, `EMSO`, `DATOZOD..DO`) in PZZ (`PAKET`, `SIFRAZAV`, `STEV_POL`, `DAT_ZAV_ZAC..DAT_ZAV`).
3. **`TabNapotil` (*Napotnica*):** `PODLAGA_ZA_OBRAVNAVO`, `SIFRAVRSLISTINEOZZ`, 13-mestna `ST_LISTINE_NAP`, `NUJNO_NAP`, `DATUMIZDAJELISTINE`, `DATNAPOTNICADO`, `DATUM_POSKODBE`, `ZDRAVNIK_NAP` (avto On-line RIZDDZ preverjanje), `IZVAJALEC_NAP`, predhodna vezana listina (`*_PREDH`), `RAZ_OBR`, `VSE_OBR`, `SLUZBA` + gumbi eZdravja (`Prikaz eNap/eDN`, `Podatki eNap/eDN`, `Vsi termini`, `Opravila`).
4. **`TabDodatno` (*Rehabilitacija*):** NIJZ demografija (`IZOBRAZBA`, `POKLIC`, `DEJAVNOST`, `OBCINA`, `STAN`, `NOSECNOSTTRAJA`, `OZNAKASKUPINE`, `VRSTAOBR`, `VRSTA_PLA`, `TOD`) + dostop brez KZZ (`RAZLOG_DOSTOPA`, `POTRDILO`).
5. **`TabFizio` (*Fizioterapija*):** `SIF_STOR_FTH`, `TERAPEVT_FTH`, `ZDRAVNIK_FTH` + naslov in `EMAIL_ZDR_FTH`, `ST_LISTINE_FTH`, `POSLANO_POROCILO_FTH` + skok v `DlgFizStor` in `FrmOpravila`.
6. **`TabGinekologija` (*Dispanzer*, ob `GGinekologija=True`):** On-line IOZ ginekologa (`ZDR_GINEKOLOG` → `ONL.ZapisGinekologa`), nosečnost (`ONL.ZapisNosecnosti` + tabela `NOSECNOST`), `DATUMNASLEDNJEGAPREGLEDA`, `GOST.INDEKS`.
7. **`TabGinekologija_ESZBO_NOST` (*Dispanzer eSZBO*, ob `GGinekologija=True`):** vseh **19 perinatalnih kazalnikov `ESZBO_NOST_*`** z medsebojnimi validacijami (tedni/PDP, OGTT, UZ, kromosomski testi, streptokok B, EPDS, WAST).
8. **`TabTZO` (*TZO*):** tuji zavarovanci (`TNZ`, `MEDZZ` EUKZZ/E111/S2, `DATUMIZDAJELISTINE`).
9. **`TabPrilogeObr` (*Priloge*):** vgrajen pregled kliničnih dokumentov obravnave iz `EZ_PRILOGE`.
- **4 vhodne povezave s hotelsko recepcijo HIS (`DBRECEPC`):**
  1. Avtomatsko zaznavanje aktivne hotelske prijave (`PRIJAVA` + soba iz `PREMESTITEV`/`PROSTOR`),
  2. Grafična matrika hotelskih sob po nadstropjih (`DialogHotel.pas` → `FormGostjeVSobi.pas`),
  3. Prenos sestavnice hotelskega paketa (`FormHotelskiPaket.pas`: `CENIK_SEST` → paketna vrstica na DM `'99999'` `KAZALTER=9` v `URNIKTER` + terapije v `OSN_URN`),
  4. Prenos iz hotelske rezervacije (`FormIzbiraRez.pas`: `REZERVACIJA`/`REZERV_DOLOCILA`/`REZERV_STORITVE` → `OSN_URN` + povečanje `REZERV_DOLOCILA.KORISTI_ZDR`).

---

### 9.3 Zaključevanje obravnav, izračun analitike, Virtualna Blagajna, FURS in prenos na HIS sobo

1. **Življenjski cikel `ZAKLJUCI.STATUS` in `ZAKLJUCI.POSLANO` ([FormZakljuci.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/FormZakljuci.pas), [DialogZakljuci.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/DialogZakljuci.pas), [DataZakljuciOsnova.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/DataZakljuciOsnova.pas)):**
   - **`'A'` (Aktiven):** v pripravi; brisanje fizično počisti `ZAKLANAL*` in vrne `URNIKTER.ZAKLJUCEK := 0`.
   - **`'N'` (Neposlan / Potrjen):** `DolociTipeFaktur` nastavi `TDOKZAVOD`/`TDOKZAVAR`/`TDOKGOST` in za nezbirne dokumente takoj kreira `RACUNI` (10-mestni ključ **`PPPYYZZZZZ`** prek `AIKNJIZBE`).
   - **`'S'` + `'Z'` (Storniran par):** kadar ima zaključek že fiskaliziran račun ali je v obračunu, fizični izbris ni dovoljen — original postane `'S'`, ustvari se negirani kontra-zaključek `'Z'` (`ZAKLANAL` in `ZAKLANAL_DBZA` pomnoženi z `-1`, neobračunana para dobita `STEV_OBRAC = 8888888`, **`URNIKTER.ZAKLJUCEK` pa se vrne na `0`** za ponovni pravilni obračun!).
   - **`POSLANO`:** `''` neposlano, `'R'` HIS recepcija/soba, `'Q'` Virtualna blagajna (`RACUNI_PLACILA`), `'P'/'A'` stara blagajna, `'F'` fakturiranje podjetju (`Zapis_V_SK`), `'Z'` zbirni obračun, **`'N'` Nulti račun** (`GNultiRacun` za ZZZS obravnave brez doplačila z `ZA_PLACILO = 0` in informativno celotno vrednostjo za FURS).
   - **Dokončni zaključek obravnave (`btnDokoncnoClick`):** preveri, da ni odprtih zaključkov, neposlanih računov ali neobračunanih terapij v `URNIKTER`, ter preveri obvezno povezavo s Čakalno knjigo (`AliJePovezavaSCK`) in oddanost izvida v CRPP (`AliJePovezavaSCRPP`).

2. **Pravila izračuna postavk `ZAKLANAL` ([DataZakljuckiAnalitikaOsnova.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/DataZakljuckiAnalitikaOsnova.pas)):**
   - **Zajem:** iz `URNIKTER` (`ZAKLJUCEK=0`, `STAT_TER IN ('1','3')`), z indirekcijo storitev (`SPRESTOR * FAKTSTOR`), vezanimi storitvami (`STORITVE_POLNI`), oskrbnimi dnevi po 8 pravilih `PLA_STOR.TIP_NAST` (oz. `OBRAVZAV.TOD`), dvotirnim zapisom FTH paketov **`F0001..F0008`** (krovna storitev v `ZAKLANAL`, dnevni postopki `SIPOST` v **`ZAKLANAL_DODATEK`**; gumb `btnDnevna` avtomatizira dnevne FTH `F0005..F0008`) ter **apliciranimi zdravili Seznama A v `ZAKLANAL_DBZA`** (`DialogZaklanal_dbza.pas` iz CBZ, ki prišteje `NABCENAZDRAVILA * KOLAPLIZDRAVILA` k vrednosti postavke).
   - **4 režimi cenikov (`PLACNIKI.CEN_TIP`):**
     - `'Z'`: ZZZS On-line cenik `IZD_CENIK_ZZZS` (bere **visoki količnik `CENAVISOKA`** in **nizki količnik `CENA`**),
     - `'T'`: Točkovni cenik `VREDTOCK` (**starostni dodatek `+0,4` točke** za zahtevne storitve pri pacientih `< 20` let ali `>= 65` let!),
     - `'C'`: Recepcijski cenik `DBRECEPC.CENIK` (`VRSTA_STORITVE = 6` paket ali `7` zdravstvo, s preračunom tečaja),
     - `'P'`: Paketna storitev (`Cena = 0`).
   - **Razcep OZZ / PZZ / Gost in mejnik `01.01.2024`:**
     - Za storitve z `ODS_ZZZS > 0` in `DATUM_OD >= 01.01.2024` (`GDatumUkinitvePZZ`) sistem samodejno postavi **`ODS_ZZZS = 100 %`, `ProcZav = 0`, `ProcGost = 0`**.
     - Za zgodovinske/posebne primere z dvojnim količnikom se celotna vrednost za domači ZZZS računa po nizkem količniku (za konvencije po visokem), doplačilo PZZ/Gosta pa odšteva po visokem količniku; če pacient nima PZZ, preide `ProcZav` na gosta; neredni plačnik OZZ (`VRSTA_PLA='2'`) dobi ločen račun `STEVGOSTOZZ`.
   - **DDV in Popusti / CRM:** DDV iz bruto cene po `DAVKIPLA` → `DBRECEPC.TARIFA`; popust in CRM popust (`FormCRMPopustIzbira`) znižujeta le `VREDGOST`; ob plačilu `UnitBlagajna.ObdelajCRM` pripiše točke zvestobe prek bazične funkcije `crm_tocke(...)`.

3. **Virtualna Blagajna ([UnitBlagajna.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/UnitBlagajna.pas)), Delitev računa ([DialogDelitevRacuna.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/DialogDelitevRacuna.pas)), POS, Boni, FURS in HIS soba:**
   - **Delitev računa (`RACUNI_PLACILA` po `VRSTEPLACIL.KREDITNAK`):**
     - `''` gotovina / bančno nakazilo / faktura podjetju (če `V_SK='D'`, takoj pokliče `Zapis_V_SK`),
     - `'P'` POS terminal (`ICE5500.dll` → slip v `SIFRA_BON`, partner banke `TIP_PARTNER=4`),
     - `'K'` ročni vnos kartice, `'A'` arhivski eMa slip (`SLIP_EMA`),
     - `'B'` darilni boni (`BONI.dll` / `service1.asmx`: prodaja `fkreirajbon`, črpanje `fkoriscenoVK`, storno `Fstornobon`),
     - `'D'` vrednostni kuponi (`DBRECEPC.KUPONI` — znižajo `ZAKLANAL` kot popust) in `'F'` akcijski kuponi (`KUPON_AKCIJE_KUPONI`),
     - `'T'` reprezentanca (edino plačilno sredstvo na računu),
     - **`'O'` / `'R'` Prenos na hotelsko sobo (`DBRECEPC.PREMESTITEV`):** podpira celotni (`btnNaRecepcijo`) ali **delni prenos** z deležnim količnikom `LKolicnik = ZnesekNaSobo / ZA_PLACILO`! Pred vpisom preveri aktivno prijavo gosta in finančno ujemanje znotraj **`0,20 EUR`**, nato prek `DataKartPrij.VpisStoritveGostuOK` zapiše postavke (posamično ali zbirno po DDV na storitve `100/101/102`) v `DBRECEPC.PREMESTITEV` s povratno vezavo **`POGODBA_ID = StrToInt(RACUNI.STEV_KNJ)`**!
   - **FURS davčno potrjevanje (`RFISK.pas`), VKR in tiskanje:**
     - Dodelitev zaporedne številke iz `AIF_STEVILKA_RACUNA` z optimističnim zaklepanjem, klic `RFISK.GetJIR` (`F_LINK1` + failover `F_LINK2`), zapis ZOI v `F_PODPIS` in EOR v `F_OZNAKA_DU`, podpora za Vezano knjigo računov (`DialogVezanaKnjigaRacunov.pas`), izris 60-mestne FURS QR / EAN-128 kode in tiskanje A4 ali POS računa (`ReportRacunObv_Zav.pas`, `ReportRechnung.pas`, sledenje kopij `RACUNI.STKOPIJ`).

---

## 10. Meni 9: `Rezervacije` (Predhodne in mrežne rezervacije ter hitri samoplačnik `501`)

| # | Menijska postavka (`MAIN.PAS`) | Povezane enote | Poslovni proces in prehodi statusov |
| :-: | :--- | :--- | :--- |
| **9.1 / 9.3** | **Prijava rezervacije** (`Telefonskerezervacije1Click`) & **Popravki rezervacije** (`Popravkirezervacije1Click`) | [DialogHitreRezervacije.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/DialogHitreRezervacije.pas), `FormObravnavSQL`, `FormOsnovaZaUrnik` | Kreira/ureja zapis v `OBRAVNAV` s **`STAT_OBR = '2'` (`OBR_REZERVACIJA`, oz. `'5'` Beauty)**. Dva načina `GNacinRezervacije`: `1` = enookenski hitri vnos (gost + HIS rezervacija / ČK / eVročanje + takojšen izbor storitev in terminov); `2` = vnos glave in prehod v `FormOsnovaZaUrnik`. |
| **9.2** | **Aktiviranje rezervacije** (`Aktiviranjerezervacije1Click`) | `KroznaIzbira(5)` → `DialogObravnav` | Ob prihodu pacienta odpre rezervacijo v polnem `DialogObravnav` (branje KZZ, eNapotnica, diagnoza) in prestavi `STAT_OBR` iz **`'2' → '0'`**; vsi rezervirani termini v `OSN_URN` in `URNIKTER` ostanejo ohranjeni! |
| **9.4** | **Storitve rezervacije** (`Seznamrezervacij1Click`) | `FormOsnovaZaUrnik` | Urejanje in razporejanje terapij na aktivni rezervaciji (`STAT_OBR = '2'`). |
| **9.5** | **Mrežne rezervacije** (`Mrenerezervacije1Click`) | `FormDnevniGridZasedenosti` (`TipIzpisa=69`) | Obrnjen recepcijski tok (*najprej prost termin na mreži, nato gost*): receptor izbere storitev, dvoklikne zelen termin na mreži in ga pripne obstoječi obravnavi, obstoječi rezervaciji ali v istem koraku kreira novo hitro rezervacijo. |
| **9.6** | **Brisanje rezervacije** (`Brisanjerezervacije1Click`) | `preverjanjebrisanja(..., 2)` | Enakih 8 referenčnih varoval kot pri brisanju obravnave (najprej je treba sprostiti termine). |
| **9.7** | **Brez rezervacije** (`Brezrezervacije1Click`) | `DialogHitreRezervacije` (`GNacinRezervacije=3`) → `FormZakljuci` | **Pospešeni walk-in blagajniški tok:** samodejno kreira zapis s samoplačniškim plačnikom **`'501'`** in statusom **`STAT_OBR = '9'`**, vpiše storitev/bon in neposredno odpre blagajno za takojšen tisk računa. |
| **9.8 / 9.9** | **Zaključek rezervacije** (`Zakljuekrezervacije1Click`) & **Storno konca rezervacije** (`Stornokonca2Click`) | `FormZakljuci` (`FOBR_REZ='R'`), `ProcStornokonca('9','2')` | Direkten obračun rezervacije brez aktivacije v zdravstveno obravnavo (`'2' ↔ '9'`). |

---

## 11. Meni 10: `Obračuni`, Saldakonti (`DBGKSK`) in povezava z `ERIP` (`RIP.dpr`)

### 11.1 Postavke menija `Obračuni` v `Zdravstvo.DPR`

| # | Menijska pot (`MAIN.PAS`) | Povezane enote | Poslovna logika in validacije |
| :-: | :--- | :--- | :--- |
| **10.1** | **Novi obračun** (`miNoviObracunClick`) | [DialogObracuni.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/DialogObracuni.pas), `DataObracuni`, `DataZakljuciOsnova.IzvediObracun` | Mesečni zbirni obračun potrjenih zaključkov (`OBRACUNI`). **5 vstopnih kontrol:** 1) `DATUM_OD` in `DATUMZAK` v istem mesecu; 2) `DATUMREG` = točno **1. delovni dan naslednjega meseca**; 3) pri `PORO%` cel koledarski mesec; 4) prepoved preskoka starejših neobračunanih zaključkov (`STEV_OBRAC=0`); 5) `DATUMRAC >= MAX(DATUM_DO)` + kontrola zaklenjenega obdobja `ZAKLEPANJE`. **3-fazni tek:** grupiranje v OZZ (`TipE='1'`), PZZ (`TipE='2'`, pri čemer **`TIP_ZAVAROVANCA IN ('18','19')`** preusmeri doplačilo na ZZZS!; za PZZ zavarovalnice izračuna provizijo `PRO01` v `RACUNI.PROVIZIJA`) in Podjetja (`TipE='3'`), kreiranje zbirnih `RACUNI` (`VRSTA_DOK = 1..16`), takojšen prenos terjatev v Saldakonte (`Zapis_V_SK`) in vpis v `KRONOLOGIJA`. |
| **10.2** | **Računi obračuna** (*Vsi / OZZ / PZZ / e-Računi za PZZ*) & posamični **Račun OZZ / OZZ z datumi / PZZ / gostu / e-Račun PZZ** | `ReportRacunIzdatki`, `ReportZbirniRacuni`, `ReportVzajemna`, `ReportRacunObv_Zav` | Tiskanje ali PDF izvoz (`GShranjujVPDF`) uradnih obrazcev **IZDATKI**, klasičnih zbirnih računov ter **e-Računov za PZZ** (`GERacunPartner` s postavko `'PRO01 - NADOMESTILO ZA ZAGOTAVLJANJE PODATKOV'`). |
| **10.3** | **Priloge obračuna** (*Vse / OZZ / OZZ z datumom / PZZ*) & **Priloge po naročilu** (`TipIzpisa=27`) | `ReportPrilogaRac`, `ReportPrilogaPartnerju`, `FormDnevnikZakl` | Specifikacije opravljenih storitev po pacientih k zbirnim zahtevkom (pri `TipIzpisa=27` upošteva 2-nivojsko hierarhijo `PARTNER.OCE_PARTNER_ID`). |
| **10.4** | **Urejanje računov - Izdatki** (`UrejanjeraunovIzdatki1Click`) | [DialogUrejanjeRac.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/DialogUrejanjeRac.pas) | Urejanje ZZZS atributov računa (`RIP_ID`, `POPRAVEK 1..4`, številka nadzornega postopka `NADZPOSTOPEK` `xxxxx-xxx/xxxx`, `DATUMREG`) ter gumb **`Prenos na nov RIP`** za ponovno pošiljanje zavrnjenih/delno zavrnjenih računov (`IZD_STATUS IN (2,3)`). |
| **10.5** | **Dobropisi** (`Dobropisi1Click`, `TipIzpisa=39`) | `FormDnevnikZakl`, `UnitPrenosVSK` | Potrjevanje čakajočih dobropisov (`RACUNI.STATUS: 'D' → 'Z'`) z datumom pisne potrditve prejemnika; v Saldakontih atomarno pobriše staro temeljnico in vpiše novo na datum potrditve! |
| **10.6** | **Zaključki partnerjev za obračun** (`TipIzpisa=41`) | `Reportpregledobracuna.pas` | Kontrolni predogled vseh čakajočih zaključkov (`STEV_OBRAC = 0`) pred zagonom mesečnega obračuna. |
| **10.7** | **Pošiljke** (`Poiljke1Click`) | [DialogPosiljke.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/DialogPosiljke.pas), `FormCenikZZZS.pas` | ZZZS On-line izmenjava pošiljk (`IZD_POSILJKA_ZZZS`): prevzem odgovorov RIP (`VRSTAPOSILJKE=2` → posodobi `RACUNI.IZD_STATUS`), izjem med storitvami (`51`), šifrantov CBZ (`61/62`) ter **ZZZS cenika (`22`) z barvno primerjavo in avtomatskim prenosom cen prek `IZD_CENIK_LINK` v `VREDTOCK`**! |

### 11.2 Finančni most v Glavno knjigo / Saldakonte ([UnitPrenosVSK.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/psr_gk/UnitPrenosVSK.pas) → `DBGKSK`)
- Iz 10-mestne `RACUNI.STEV_KNJ` (`PPPYYZZZZZ`) tvori 8-mestni `TEMELJNICA_ID = StrToInt(PPP + ZZZZZ)` + ločen stolpec `LETO`.
- Izračuna sklic po modelu `1/11/21` (`UnitSklic.DOLOCISKLIC`), ustvari glavo v **`DBGKSK.GKSK_GL`** (`AIGKSKGL`) in v **`DBGKSK.GKSK_VR`** (`AIGKSKVR`) poknjiži terjatev v breme (`BREME_DOBRO = 'B'`, storno kot negativni znesek v breme).

### 11.3 Elektronski obračunski paket `ERIP` ([RIP.dpr](file:///C:/GeminiCli/Zdravstvo/Delphi/Delphap5/RIPxml/RIP.dpr))
Ločeni produkcijski program v `Delphap5\RIPxml\RIP.dpr` nad isto bazo `DBZDR` zajame zbirne in posamične račune (`RACUNI.RIP_ID = 0 → RIP_TBL.RIP_ID`), preveri prisotnost podatkov Čakalne knjige (`ZZZS_PLACNIK=70`) in oddanih CRPP izvidov (`ZAKLJUCI_PRILOGE`), zapiše ZVOP-2 sled v `GDPR_OBRAVNAVA` ter generira in prek `IHIS2.dll` odda:
1. **ZZZS Izdatki XML po uradni shemi V8.19** (`UnitIzdatki.pas` — vključno s FTH postopki `ZAKLANAL_DODATEK`, PGO in dragimi bolnišničnimi zdravili Seznama A `ZAKLANAL_DBZA`, stisnjeno v ZIP+Base64),
2. **Elektronske obračune PZZ zavarovalnicam** po shemi `ZavObracun_1.xsd` (`UnitZavObracun_1.pas` + tekstovni izvoz za Triglav).

---

## 12. Meni 11: `Izpisi` in celotna matrika dispečerja `FormDnevnikZakl.pas` (`TipIzpisa 1..152`)

Osrednja forma [FormDnevnikZakl.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/FormDnevnikZakl.pas) (`3.992` vrstic) združuje **vse poročilne vstopne maske** in **pomožne modalne vnosne dialoge** (kjer ob potrditvi vrne `TipIzpisa = 100`). Občutljivi finančni izpisi (`8, 28, 42, 43, 85`) se samodejno beležijo v `KRONOLOGIJA` (`1009`).

### 12.1 Popolna matrika poročilnih kod `TipIzpisa` (po meniju `Izpisi` in povezanih menijih)

| `TipIzpisa` | Menijska pot v `Zdravstvo.DPR` | Enote `Report*.pas` / `Form*.pas` | Vsebina poročila |
| :-: | :--- | :--- | :--- |
| **`1` / `2`** | `Izpisi → Dnevnik zaključkov` / `... sumarno` | `ReportDnevnikZakljucka`, `ReportDnevnikSumarno` | Analitični in sumarni dnevnik zaključkov po plačniku, standardu, FTH/Konv/ČK/CRPP. |
| **`3` / `63`** | `Izpisi → Opravljene storitve → Po vrstah` | `ReportKolicineStoritev` (`3`), `ReportStoritvePoSkupiniZnesek` (`63` Čatež/Olimia/Sava + Excel) | Količine in vrednosti realiziranih storitev iz `URNIKTER` po skupinah/vrstah. |
| **`4`** | `... → Opravljene storitve po del. mestih` | `ReportKolicineStoritev` (`PregledDelovnihTerapij`) | Realizirane terapije po delovnih mestih (+ izvoz v Excel). |
| **`31` / `65`** | `... → Po tipu programa` / `Obravnave po tipu programa` | `ReportKolicineStoritev`, `ReportTipPrograma` | Realizirane storitve (`31`) in obravnave (`65`) po `OBRAVNAV.TIP_PROGRAMA`. |
| **`59` / `72`** | `... → Po plačnikih` / `Po vrstah in plačnikih` | `ReportKolicineStoritev`, `ReportStoritvePoSkupiniPlacnik` | Realizacija iz `URNIKTER` po plačnikih in kombinaciji skupina × nivo plačnika. |
| **`66` / `99`** | `... → Po terapevtih` (`99` za `'U'`/`'Z'`/`'R'`) | `ReportKolicineStoritev`, `ReportTerapevtStoritve` | Učinek terapevtov v količinah in minutah: `'U'`=iz urnika, `'Z'`=zaključene, `'R'`=fakturirane. |
| **`120` / `121`** | `... → Planirane obračunske FTH (F0001-F0004)` / `(F0005)` | `ReportOprObrFizioStor`, `ReportOprObrFizioStorF0005` | Nadzor izpolnjevanja pogojev in razmerij postopkov za FTH pakete `F0001..F0005`. |
| **`5` / `40` / `77`** | `Izpisi → Zaključene storitve → Po plačniku / Po skupini / Po zdravnikih` | `ReportZaklStoritev` | Obračunane postavke iz `ZAKLANAL` po stroškovnem mestu/plačniku (`5`), skupini (`40`) ali zdravniku (`77`). |
| **`107`** | `... → Zaključene storitve → Izvoz podatkov` | `FormIzpis1.pas` (`IzvozIzpisa1`) | Preglednica zaključenih storitev z neposrednim izvozom v Excel/CSV. |
| **`22`** | `Izpisi → Vrednosti zaključkov po partnerjih` | `ReportFaktureZavodZavar` | Zbir vrednosti zaključkov po zavodih in zavarovalnicah (+ podrejeni `OCE_PARTNER_ID`). |
| **`28` / `85`** | `Izpisi → Nezaključene storitve → Po plačnikih / Po obravnavah` | `reportzneseknezaklj.pas` | Finančno vrednotenje že opravljenih, a še nefakturiranih terapij (nedokončana proizvodnja). |
| **`8` / `19` / `21`** | `Izpisi → Fakture → Dnevnik faktur po datumu / številki / za partnerja` | `ReportDnevnikFaktur`, `ReportFakturesort` | Knjige izdanih računov (`RACUNI`) po datumu (`8`), zaporedni številki (`19`) in partnerju (`21`). |
| **`74` / `97`** | `... → Dnevnik faktur za partnerja - Oskrbni dnevi / Nadomestilo` | `ReportDnevnikFaktur`, `ReportDnevnikFakturNadomestilo` | Specializirana dnevnika faktur za oskrbne dneve (`74`) in PZZ provizijo/nadomestilo (`97`). |
| **`86`** | `... → Dnevnik faktur za konvencije` | `ReportFaktureZaKonvencije` | Seznam izdanih računov za mednarodne konvencije / EUKZZ. |
| **`6` / `7` / `33` / `49`** | `... → Vrednosti faktur po vrsti (6) / plačniku (7) / STRM (33) / STRM in plačniku (49)` | `ReportFakturePoVrsti`, `ReportAnalizaFaktur`, `ReportAnalizaFaktpoSTR` | Strukturne analize fakturirane realizacije po vrstah storitev, plačnikih in stroškovnih mestih. |
| **`9` / `25`** | `... → Vrednosti faktur po partnerjih (9)` / `Fakture za podjetja (25)` | `ReportFaktureZavodZavar`, `ReportFaktureFirm` | Rekapitulacije izdanih računov po OZZ/PZZ partnerjih (`9`) in komercialnih podjetjih (`25`). |
| **`50,51,53..56`** | `... → Dnevniki faktur z DDV` (Samoplačniki / Zavodi / Zavarovalnice × Analitika / Sumarno) | `ReportAnalizaFaktzaGosta` | Davčni dnevniki izdanih faktur z razčlenitvijo osnov in stopenj DDV po treh skupinah kupcev. |
| **`30` / `10` / `35`** | `... → Dnevnik samoplačniških faktur (30)` / `Poslane na recepcijo (10)` / `DDV izpis (35)` | `ReportSamoplacniki`, `ReportDnevnikFaktur`, `ReportDDVizpis` | Samoplačniški računi (`30`), prenosi na hotelske sobe `POSLANO='R'` (`10`) in rekapitulacija DDV (`35`). |
| **`42` / `93`** | `... → Seznam stornov (42)` / `Storno storitve (93)` | `ReportStorni`, `ReportStorniraneStoritve` | Nadzorni revizijski izpis vseh storniranih računov (`42`) in storniranih postavk (`93`). |
| **`46` / `75` / `64`** | `... → Analiza plačil (46)` / `po osebju (75)` / `po plačnikih (64)` | `ReportAnalPlacil`, `ReportAnalPlacilOseba`, `ReportAnalPlacilPlacniki` | Blagajniški obračun prejetih plačilnih sredstev (`RACUNI_PLACILA`) skupno, po blagajnikih in po plačnikih. |
| **`45` / `94` / `96`** | `... → Odhodi/Fakturiranje (45)` / `ZZZS statistika (94)` / `Računi po storitvi (96)` | `ReportOdhodPacientov2`, `ReportZZZSStatistika[FTH]`, `ReportRacuniPoStoritvi` | Kontrola fakturiranja ob odhodu (`45`), ZZZS realizacija točk/zneskov (`94`) in iskanje računov po storitvi (`96`). |
| **`24,32,37,114`** | `Izpisi → Napotitve` (*Po ustanovah / Napoteni pacienti / Zunanji zdravniki / Kontrola napotnih podatkov*) | `ReportNapotitev`, `ReportNapotitev2`, `ReportZunanjiZdravniki`, `ReportKontrolaNapotnihPodatkov` | Analitika napotnih ustanov in zunanjih zdravnikov (+ Excel) ter pred-obračunska kontrola napotnic (`114`). |
| **`110,111,112`** | `... → HIS Izpis napotnic - po izdaji / po prihodih / po obisku pri zdravniku` | `FormQR_NapotniceRez`, `FormQR_DatumZdravnik` | Povezani pregledi HIS hotelskih napotnic (`DBRECEPC.NAPOTNICA`) in zdravniških obiskov. |
| **`43` / `11`** | `Izpisi → Nezaključene obravnave (43)` / `Število obravnav, oseb, primerov (11)` | `ReportNezakljuceni`, `Reportdnevi` | Odprte obravnave po preteku datuma (`43`) ter statistika števila primerov, oseb in oskrbnih dni (`11`). |
| **`79` / `80` / `81`** | `Izpisi → Nadaljevanje / Ni nadaljevanje` (*Analitika / Sintetika / Standardi*) | `ReportNadaljevanje` | Ločena statistika prvih obravnav proti nadaljevalnim rehabilitacijam (`NADALJEVANJE`). |
| **`126` / `127`** | `Izpisi → Dodatni izpisi → Kontrola cen ZZZS cenik (analitika / sintetika)` | `ReportPreveriCene` | Primerjava dejansko obračunanih cen v `ZAKLANAL` proti uradnemu `IZD_CENIK_ZZZS`. |
| **`128,130,131,132`** | `... → Obravnave za obdobje (128) / z opravlj. stor. na dan (130) / Gibanje obravnav (131) / Vizita (132)` | `ReportObravnaveZaObdobje`, `ReportObrZOprStorNaDan`, `ReportGibanjeObr`, `ReportVizita` | Dnevna oddelčna in bolnišnična poročila (sprejemi, odpusti, ležeči pacienti, seznam za vizito). |
| **`116`** | `Izpisi → Dispanzer → Naslednji pregledi` | `ReportNaslednjiPregledi` | Seznam naročenih kontrolnih/naslednjih pregledov v ginekološkem dispanzerju. |
| **`12` / `13` / `23`** | `Izpisi → Vrste pregledov po plačniku / diagnozah / občinah` | `ReportVrstePregledov` | Ambulantna statistika prvih in ponovnih pregledov po plačnikih, MKB-10 diagnozah in občinah. |
| **`105,57,82,16,18`** | `Seznam fizioterapij (105)`, `Pacienti po standardih (57)` / `razlogu (82)`, `Obravnave po plačnikih (16)`, `Poročila po pacientih (18)` | `ReportSeznamFizioterapij`, `ReportPacientiStandardi`, `ReportOsebePlacnik`, `ReportPorocilaPoPacientih` | Klinično-statistični pregledi pacientov po FTH, standardih, razlogih obravnave in plačnikih. |
| **`36` / `47` / `62`** | `Odhodi pacientov (36)`, `Prihodi pacientov (47)`, **`Predčasni odhodi gostov iz hotela (62)`** | `ReportOdhodPacientov`, `ReportPredcasniOdhodi` | Dnevne liste prihodov/odhodov ter navzkrižni alarm `OBRAVNAV.DAT_KOBR > DBRECEPC.PRIJAVA.DAT_ODH` (`62`, da se pravočasno sprostijo terapije predčasno odjavljenih hotelskih gostov!). |
| **`68,78,20,119`** | `Rojstni dnevi (68)`, `Število gostov (78)`, `Točke po zdravniku (20)`, `Ponovni obiski (119)` | `ReportRojstniDnevi`, `ReportSteviloGostov`, `ReportZdravnikTock`, `ReportPonovniObiski` | Rojstni dnevi pacientov na zdravljenju, število gostov, realizirane ZZZS točke po zdravnikih. |
| **`14,15,17,118,125`** | Statistični izpisi iz `DialogZbirPodatkov` (`ZBIRPODATKOV`) | `ReportStatistikaPoZavodih/Diagnozah/Obcinah/Odpust/Napotitev` | Poročila NIJZ rehabilitacijske statistike po zavodih, diagnozah, občinah, odpustu in napotitvah. |
| **`115` / `136`** | `Pomoč → Pregled izdaje dokumentov (115)` / `Kartoteke - seznam (136)` | `ReportUrejanjeDoc`, `ReportCRPPDokumenti` | Nadzor izdanih kliničnih dokumentov in statusov oddaje v NIJZ CRPP. |

*(Preostale kode `TipIzpisa` v `FormDnevnikZakl`: `27, 29, 34, 41, 58, 60, 70, 71, 89, 90, 102, 122, 123` so izpisi menijev Delovna mesta / Obračuni; kode `26, 38, 39, 44, 48, 52, 61, 67, 69, 73, 76, 83, 84, 87, 88, 91, 92, 95, 98, 101, 103, 104, 106, 108, 109, 113, 117, 124, 129, 133..135, 137..152` pa so modalni vnosni dialogi za parametre akcij).*

### 12.2 Samostojni analitiki v meniju `Izpisi`
- **`Letna primerjava prometa` ([FormLetoPrimerjavaZDR.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/FormLetoPrimerjavaZDR.pas)):** Tabela in grafikon primerjave `Letos vs. Lani` (indeks rasti) v dveh režimih (**Fakturirano** iz `RACUNI`+`ZAKLANAL` vs. **Koriščeno** iz `URNIKTER`) in 4 agregacijah (po dnevih, po mesecih, po stroškovnih mestih, vsi obrati skupaj).
- **`Kronologija` (`..\Skupni\FormKronolog.pas`):** Revizijski preglednik tabele `DBZDR.KRONOLOGIJA` (`TekociObrat = 1009` `'TERME'`) z dvo-nizovnim iskalnikom `AND/OR` po operaterju, času in opisu operacije.

---

## 13. Meni 12: `Pomoč`, Klinična dokumentacija / CRPP, NIJZ eZdravje (`ros40`) in ZZZS On-line (`IHIS2.dll`)

| # | Menijska postavka v `&Pomoč` (`MAIN.PAS`) | Povezane enote | Bazične tabele in poslovna pravila |
| :-: | :--- | :--- | :--- |
| **12.1 / 12.3** | **Popravki podatkov** (`Popravkipodatkov1Click`) & **Novi podatki** (`Novipodatki1Click`) | [DialogPopravki.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/DialogPopravki.pas) | Naknadno dopolnjevanje NIJZ statističnih/demografskih polj zaključenih obravnav (vključno z dvodelnimi prekinjenimi obravnavami `OBRAVNAVA_ID_PRVI_DEL` + sled `GDPR_OBRAVNAVA`). **Pravilo MKB-10 `Z500..Z509`:** za `DAT_ZOBR >= 01.01.2023` glavna `DIAGNOZA` **ne sme** biti `Z500..Z509`, temveč mora biti `DIAGNOZA_POM = 'Z509'`! |
| **12.2** | **Prenos podatkov** (`Prenospodatkov1Click`) | [DialogZbirPodatkov.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/DialogZbirPodatkov.pas), `EPrenosi.pas` | Priprava **NIJZ Rehabilitacijskega lista (BSO)**: zajem v `ZBIRPODATKOV`, izvedba **35 SQL integritetnih kontrol (`PreveriPodatke1`)**, izvoz v fiksni `.txt` in **UTF-8 XML po NIJZ XSD shemi** (+ sled `GDPR_OBRAVNAVA` in izpisi `14,15,17,118,125`). |
| **12.4** | **Brisanje podatkov** (`Brisanjepodatkov1Click`) | `MAIN.PAS` → `preverjanjebrisanja(..., 1)` | Fizični izbris zaključene obravnave ob izpolnjenih vseh 8 integritetnih pogojih. |
| **12.5** | **eSZBO → Priprava eSZBO** (`PripravaeSZBO1Click`) | [DialogESZBO.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/DialogESZBO.pas), `Unit_POZA.pas`, `Unit_NOST.pas` | Generiranje 3 uradnih NIJZ **eSZBO XML** zbirk iz potrjenih zaključkov (`ZAKLJUCI.STATUS='N'`): **`SZBO_SKUP`** (zunajbolnišnične obravnave, 40-mestni `IDObravnave`), **`SZBO_POZA`** (poškodbe in zastrupitve `S00..T98` + `ZUNANJIVZROK`) in **`NOST`** (19 perinatalnih kazalnikov nosečnosti iz `OBRAVZAV.ESZBO_NOST_*`) + sled v `GDPR_OBRAVNAVA`. |
| **12.6 – 12.10** | **Odpustnica**, **Fizioterapevtsko poročilo**, **Podaljšanje**, **Izvid**, **Nega** | `RTF\formRtfEditor.pas`, `Html\FormHTMLEditor.pas`, `Html\Dokumenti_HTML.pas`, `recepcija\RecpWord.pas`, `ReportFizioPorocilo.pas` | Kreiranje kliničnih dokumentov iz predlog (`DOKUMENTI_SABLONE` / `DOKUMENTI_KATEGORIJE` → `DOKUMENTI` s pozicijskimi značkami `#01..#NN` in `#parameter#`, verzijoniranjem, sliko podpisa zdravnika in pretvorbo v PDF v `DokumentiCRPP\`). |
| **12.11 – 12.13** | **Kartoteke** (`Kartoteke1Click`), **Kartoteke - potrjevanje** (`Ka1Click`), **Kartoteke - seznam** (`TipIzpisa=136`) | [FormPrilogeObravnav.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/FormPrilogeObravnav.pas), [FormKartoteka.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/FormKartoteka.pas), `FormCRPP.pas` | **2-stopenjski klinični delovni tok v `DBZDR.EZ_PRILOGE`:** `V delu` → `'Pripravljeno'` (alarm `RzEKar`) → **`'Potrjeno'` z RIZDDZ avtorsko kontrolo zdravnika** (rumeno opozorilo ob razliki avtor vs. potrditelj + opcijski ReadOnly zaklep datoteke) → digitalni PAdES podpis PDF in oddaja v NIJZ CRPP (`StoreSignedDocumentCrpp` / `ReplaceWithSignedDocumentCrpp` / `RevokeDocumentCrpp` → statusi `'Oddano'` / `'Popravljeno'` / `'Preklicano'`) + **samodejna oddaja openEHR XML diagnoze `CRPP_Primary_Care_Note`** + šifrirano pošiljanje PDF pacientu po e-pošti! |
| **12.14 – 12.15** | **Recept** (`Recept1Click`) & **Izdana zdravila** (`Izdanazdravila1Click`) | [FormRecept.pas](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/ros40/FormRecept.pas), `FormIzdaniRecepti.pas`, `ReportRecept.pas` | Predpisovanje elektronskih receptov v eZdravje (`ERECEPT`: industrijska zdravila iz CBZ in magistralni pripravki, zeleni/beli, obnovljivi, `PripraviPaketReceptov` → podpis → `OddajPaketReceptov`, preklic) in papirni izpis. |
| **12.16** | **Pregled izdaje dokumentov** (`TipIzpisa=115`) | `ReportUrejanjeDoc.pas` | Poročilo o izdanih dokumentih po plačnikih in obdobjih. |
| **12.17 – 12.19** | **Reset razporejanja**, **Preklopi tiskanje online XML**, **Online zdravniki** (`TipIzpisa=106`) | `MAIN.PAS`, `UnitListeZDR`, `UnitKarticaONL` | `Reset razporejanja` sprosti `SEMAFOR := 'X'` in uskladi `AIKNJIZBE` z `MAX(RACUNI.STEV_KNJ)`; `Online zdravniki` poizveduje po RIZDDZ imeniku prek `IHIS2.dll`. |
| **12.20** | **Šablone → Vklopi šablono / Izklopi šablono** | `MAIN.PAS` | Pretvarja vzorčno obravnavo med aktivnim statusom `'0'` (za urejanje) in šablonskim statusom **`'7'` (`OBR_SABLONE`)**. |
| **12.21** | **Zamenjava gesla** (`Zamenjavagesla1Click`) | `NewLib\FormSpremeniGeslo.pas` | Menjava gesla prijavljenega uporabnika v `DBRECEPC.OSEBJE` (`BCrypt` NFKC + kontrola zgodovine v `OSEBJE_GESLA`). |

*(Podrobnosti ostalih integracij orodne vrstice — **eNapotnica / eDN / Opravila** `FormNapotnica.pas` + `FormOpravila.pas`, **MTP naročilnice** `FormMTP.pas`, **ePIZ predlogi imenovanemu zdravniku** `FormPredlogiIzbranemuZdravniku.pas` + `ONLPredlogIZ.pas` z `IHIS2.dll SignXMLElement` ter **eVročanje ZZZS odločb** `FormPregledEVrocanje.pas` s samodejnim kreiranjem hotelske napotnice v `DBRECEPC.NAPOTNICA` — so skupaj z arhitekturo mostov za Web opisane v [ZISWWEB.MD](file:///C:/GeminiCli/RosWebApps/docs/ZISWWEB.MD) in [ZISWWEB_IKLIB_ANALIZA.MD](file:///C:/GeminiCli/RosWebApps/docs/ZISWWEB_IKLIB_ANALIZA.MD)).*

---

## 14. Spremljajoči `.dpr` projekti v `delphap3`, `delphap7_marjan` in `Delphap5`

| Projekt (`.dpr`) | Ključne enote | Baze in tabele | Vloga in razmerje do Web prenove |
| :--- | :--- | :--- | :--- |
| **[Rekreacije.dpr](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo/Rekreacije.dpr)** (`delphap3\zdravstvo`) | `MainTestGrid`, `FormGridZasedenosti`, `FormDnevniGridZasedenosti[2..5]`, `DataZasedba[Osnova]`, `PlaciloTenis`, `CitanjeKartice`, `KodDekodKartice` | `DBZDR` (`DEL_MEST`, `OSN__TAB`, **`TAB__TER`**, **`ZASEDBA`**, `REZ_PRO_OPOMBE`), `DBRECEPC` (`KARTPRIJ`, `PREMESTITEV`, `KUPONI`), `GASTRO` (`CENIKGL`/`VR`) | Rezervacije športnih igrišč, tenisa in savn **nad isto kapacitetno tabelo `TAB__TER`**! Ima 31-dnevno mesečno mrežo (do 4 soigralci) in do 5 hkratno odprtih dnevnih mrež; dvosmerno varuje termine zdravstva (`URNIKTER` rdeči `'Z'` — v Rekreacijah jih ni mogoče sprostiti!). `PlaciloTenis` upošteva presek gostinskega dne ob `05:00` in bremeni hotelsko kartico `KARTPRIJ` (`'R'` → `PREMESTITEV`, `'I'` → odšteje `SALDO`). |
| **[Zasedenost.dpr](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/Zasedenost/Zasedenost.dpr)** (`delphap3\Zasedenost`) | `MainZasedenost`, `FormMrezaZasedenost` | `DBZDR` (`OSN__TAB`, `TAB__TER`, `ZASEDBA`, `URNIKTER`) | Hitri **read-only 15-dnevni koledarski pregledovalnik** za info točke in recepcije (zeleno = prosto, oranžno = `ZASEDBA`, rdeče = `URNIKTER`). |
| **[Zdr_sifrant.DPR](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/zdravstvo_sifrant/Zdr_sifrant.DPR)** (`delphap3\zdravstvo_sifrant`) | 22 šifrantnih trojčkov `Form*`/`Dialog*`/`Data*` | `DBZDR` + `DBRECEPC` (`STORITEV_NAZIVI`) | Vzdrževanje nacionalnih ZZZS/NIJZ klasifikacij, MKB-10 diagnoz, MTP, filtrov `FIL_STOR1`/`FIL_STOR2` in tujih nazivov zdravstvenih storitev (popisano v poglavju 4.2). |
| **[ZIS_CK.dpr](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap7_marjan/Cakalna_knjiga/ZIS_CK.dpr)** (`delphap7_marjan\Cakalna_knjiga`) | `MainCK`, `FormCK`, `DialogCK`, `FormTerminiIVZ*`, `UnitCakalniSeznam_v14` | `DBZDR` (`CAKALNA_KNJIGA*`, `TERMINI_IVZ`, `CK_INI`) + `DBRECEPC` | Samostojna Čakalna knjiga in eNaročanje (`PROJEKT_ID = 55`) za ambulante in klicne centre (popisano v poglavju 8). |
| **[RIP.dpr](file:///C:/GeminiCli/Zdravstvo/Delphi/Delphap5/RIPxml/RIP.dpr)** (`Delphap5\RIPxml`) | `DialogPogoji`, `DialogPripravaRIP`, `UnitIzdatki` (V8.19), `UnitZavObracun_1` | `DBZDR` (`RIP_TBL`, `RACUNI`, `ZAKLJUCI`, `ZAKLANAL*`) | Elektronski obračunski paket **ERIP** za oddajo ZZZS Izdatkov V8.19 in PZZ XML obračunov (popisano v poglavju 11.3). |
| **[ZdravstvoClient.dpr](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/ZdravstvoClient/ZdravstvoClient.dpr)** & **`ZdravstvoServer.dpr`** | `UnitPosljiTipkoProgramu`, `sndkey32` | Indy TCP/IP + `.ini` | TCP most za proženje lokalnega KZZ čitalca iz oddaljene RDP/Citrix seje (`'BK'` → `'##E.O.F##'`). V Web arhitekturi ga nadomesti lokalni HTTP/WS agent **`RosZisBridge.exe` (`127.0.0.1:17443`)**. |
| **[Pr_ros20.dpr](file:///C:/GeminiCli/Zdravstvo/Delphi/delphap3/ros40/Pr_ros20.dpr)**, **`ihis2test.dpr`**, **`TestIhis2.dpr`** | `FormNapotnica`, `FormRecept`, `ROS40_TLB`; `IHIS2.dll` testi | `DBZDR` / COM `ROS40` / `IHIS2.dll` | Razvojno-testne lupine za NIJZ eZdravje in ZZZS `IHIS2.dll` (`FormNapotnica` in `FormRecept` sta direktno vključena v `Zdravstvo.DPR`). |
| **`Izpisplacnikstandard.dpr`**, **`prazniracuni.dpr`**, **`Spool.dpr`** | `izpisplacstan`; `praznirac`; `FormMainSpool` | `DBZDR` + `DBRECEPC` | Pomožni izvoz gostov po plačniku/standardu, servisni čistilec osirotelih praznih zapisov v `RACUNI` ter DB vzdrževalno orodje. |
| **`FidelioROS.dpr`** & **`ros_app.dpr`** (`delphap7_marjan\Cakalna_knjiga`) | `DataFidelioROS`, `FormPrenosFR`; `Main.pas` | `F_FAKT*` → `DBFAKT` | Uvoz faktur iz Micros Fidelio v ROS Fakture (v isti mapi le zaradi skupne MDI šablone `ros_app.dpr`, **ni del ZIS**). |

---

## 15. Dvaset (20) kritičnih domenskih in bazičnih invariant ZIS (obvezna varovala za Web prenovo)

1. **Kodna tabela in polje `SPOL`:** Vse ZIS in HIS baze (`DBZDR`, `DBRECEPC`, `GASTRO`, `DBGKSK`) tečejo v **`EE8MSWIN1250`** (`NLS_LANG=SLOVENIAN_SLOVENIA.EE8MSWIN1250`). V `DBRECEPC.GOST.SPOL` sta dovoljeni izključno vrednosti **`'M'`** in **`'Z'`** (znak `'Ž'` nikoli!).
2. **Tri imenske kolizije šifrantov z `@ros/skupni`:** ZIS uporablja lastne tabele **`DBZDR.VRSTEPLACIL`**, **`DBZDR.POPUST`** in **`DBZDR.DEL_MEST`** — nikoli jih ne zamenjaj z `GASTRO.NACPLAC`, `DBFAKT.POPUST` ali `GASTRO.DELOVNO_MESTO`!
3. **Sinhronizacija storitev v HIS recepcijo:** Vsako dodajanje/urejanje v `DBZDR.STORITVE` mora ohraniti sinhronizacijo (`InterniPrenosNarecepcijo`) z **`DBRECEPC.STORITEV` (`VRSTA_STORITVE = 7`, `STORITEV_ID = SIF_STOR`)** zaradi recepcijskih cenikov in večjezičnih prevodov `STORITEV_NAZIVI`.
4. **Enaka hkratnost in enoten kvant na elementarnem DM:** Sloti v `OSN__TAB` in `TAB__TER` obstajajo le za elementarna DM (`DEL_MEST.TIP__DLM = '1'`). Vse storitve v `STOR_DLM` na istem elementarnem DM morajo imeti **identičen `HKRSTOR`**, vse izmene v `OSN__TAB` za isti `(SIFRADLM, MESECOTB)` pa **identičen kvant `TRAJ_OTB`** (5-minutni največji skupni delitelj trajanj).
5. **Skupna tabela `TAB__TER` med Zdravstvom in Rekreacijami:** Zasedanje/sproščanje kvantov v `TAB__TER` (`HKR__TER`, `FLAG_TER`) mora biti transakcijsko atomarno z rollbackom ter dvosmerno spoštovati zapise v **`URNIKTER`** (Zdravstvo) in **`ZASEDBA`** (Rekreacije) ter arhiviranje v **`ZGODOVINA`** pred brisanjem starega meseca.
6. **Dvojni končni čas v `URNIKTER` (`URA_KON` vs. `URA_KONRAZM`):** `URA_KON = URA_ZAC + TRAJSTOR` zaseda delovno mesto v `TAB__TER`, medtem ko `URA_KONRAZM = URA_ZAC + TRAJSTOR + RAZMSTOR` zaseda pacienta v obe časovni smeri čez vse njegove obravnave (razen virtualnega DM `'99999'`).
7. **Aktivni prostorski filtri so `FIL_STOR1` in `FIL_STOR2`:** Pri `STORITVE.FILTER = 'D'` mora razporejevalnik pred vsako zasedbo preveriti soodvisnost delovnih mest v `FIL_STOR1` (`DM1..DM5`) in globalno kapico ponovitev v `FIL_STOR2` (`DM1..DM20`, `MaxPonovitev`).
8. **Varovalo zdravniškega predpisa (`OSN_URN.ZDRAVNIK_DANE = 1`):** Planer/recepcija vrstice ne sme izbrisati in sme `SIF_STOR` zamenjati le za storitev z identično šifro Zelene knjige (`STORITVE.SZELSTOR`).
9. **Atomarnost avtomatskega razporejanja (`RazporediObravnavo` + `SEMAFOR`):** Samodejno razporejanje celotne obravnave deluje po načelu *vse ali nič* pod zaklepom `SEMAFOR` — ob neuspehu katerekoli storitve se morajo sprostiti vsi začasno rezervirani sloti v `TAB__TER`.
10. **8 referenčnih varoval pred brisanjem obravnave/rezervacije (`preverjanjebrisanja`):** Fizični `DELETE` iz `OBRAVNAV`/`OBRAVZAV` je dovoljen izključno, če za `OBRAVNAVA_ID` ni nobenega zapisa v `OSN_URN`, `ZAKLJUCI`, `MTP_NAROCILNICE`, `ERECEPT`, `EZ_NAPOTNICA`, `CAKALNA_KNJIGA`, `URNIKTER` in `EVROCANJE`.
11. **Revizijska sled Čakalne knjige (`CAKALNA_KNJIGA_LOG`) in 15-mestni `PrereservationID`:** Vsaka sprememba v `CAKALNA_KNJIGA` mora sprožiti posnetek vrstice v `CAKALNA_KNJIGA_LOG` (`ZapisCKVLOG`), identifikator rezervacije za eNaročanje pa mora ohraniti 15-mestni format `LPAD0(SifraIzvajalca,5) + Leto(2) + LPAD0(CAKALNA_AI,8)`.
12. **Prepoved prehitevanja vrste v ČK (`GETFREESLOTS`) in zakonski roki (`30 / 90 / 180` dni):** Izračun prvega prostega termina mora spoštovati zadnjega regularno čakajočega pacienta brez omejitev (`OMEJITEV_VPISA_ID='0'`) glede na `PREHITEVA_IVZ` ter kontrolirati dopustne dobe (`30` dni Zelo hitro, `90` Hitro, `180` Redno / `365` ortopedija `909`) in 10-dnevno obveščanje `V10`/`I10` pri čakanju `> 60` dni.
13. **2-stopenjska RIZDDZ potrditev kliničnih dokumentov pred oddajo v CRPP (`EZ_PRILOGE`):** Pri plačnikih z obveznim potrjevanjem dokumenta v CRPP ni dovoljeno oddati brez statusa `'Potrjeno'` s strani pooblaščenega zdravnika (`REG_ST_ZDRAVNIK`), ob prvi oddaji izvida/odpustnice pa se po pravilih `CRPPDiagnozaSamodejno*` odda tudi strukturirani XML z diagnozami `CRPP_Primary_Care_Note`.
14. **Časovni mejnik ukinitve PZZ (`01.01.2024`) in MKB-10 pravilo `Z509` (`01.01.2023`):** Od `01.01.2024` se storitve z `ODS_ZZZS > 0` obračunajo s `100 %` OZZ brez PZZ; od `01.01.2023` pri rehabilitaciji glavna `DIAGNOZA` ne sme biti `Z500..Z509`, temveč mora biti `DIAGNOZA_POM = 'Z509'`.
15. **Enkratnost obračuna terapije in storno par `ZAKLJUCI ('S' + 'Z')`:** Vsak obračunan termin v `URNIKTER` nosi `ZAKLJUCEK = ZAKLANAL.TEKOCA_ST`. Stornacija potrjenega/fiskaliziranega zaključka ustvari negirani par `'S'` + `'Z'` (neobračunana dobita `STEV_OBRAC = 8888888`) in obvezno vrne `URNIKTER.ZAKLJUCEK := 0`.
16. **10-mestno številčenje `RACUNI.STEV_KNJ` (`PPPYYZZZZZ`) in zneskovna enakost:** Na `RACUNI` mora vedno veljati `VRED_RAC - POPUST - AKONTACIJA = ZA_PLACILO = SUM(RACUNI_PLACILA.ZNESEK)`.
17. **Neizbrisnost fiskaliziranih računov (`FISKALIZACIJA = 1`):** Računa z dodeljenim `F_STEVILKA_RACUNA` / `F_PODPIS` (ZOI) / `F_OZNAKA_DU` (EOR) ni dovoljeno nikoli fizično izbrisati — popravek teče izključno prek fiskaliziranega storno računa.
18. **Toleranca in vezava pri prenosu na HIS hotelsko sobo (`DBRECEPC.PREMESTITEV`):** Pri celotnem (`'R'`) ali delnem (`'O'`) prenosu računa na hotelsko sobo mora vsota postavk in DDV ustrezati `ZA_PLACILO * LKolicnik` znotraj `< 0,20 EUR` in nositi povratno vezavo `POGODBA_ID = StrToInt(RACUNI.STEV_KNJ)`.
19. **Usklajenost Saldakontov (`DBGKSK.GKSK_GL` / `GKSK_VR`):** Prenos `Zapis_V_SK` pretvori `PPPYYZZZZZ` v `TEMELJNICA_ID = PPPZZZZZ` + `LETO` in knjiži v breme (`BREME_DOBRO='B'`, storno kot negativni znesek v breme; potrditev dobropisa `'D' → 'Z'` atomarno zamenja temeljnico na novi datum).
20. **Dvojna revizijska sled (`KRONOLOGIJA` `1009` + `GDPR_*` ZVOP-2):** Vse spremembe šifrantov, terminov, zaključkov, obračunov in stornov se zapisujejo v `DBZDR.KRONOLOGIJA` (`OBRAT_ID = 1009`), vsi vpogledi v zdravstvene podatke brez KZZ, SMS-i, CRPP klici in NIJZ/ZZZS XML izvozi pa v `DBZDR.GDPR_OBRAVNAVA` / `GDPR_CK` / `DBRECEPC.GDPR_GOST`.

---

## 16. Sistematični načrt izvedbe prenove `ROS Web ZIS` *per partes* (Živi kontrolni zapisnik)

Po preverjenem vzoru projekta **Materialno poslovanje** se celoten obseg ZIS (`650 + 184 + 80 + 34` Delphi enot) razdeli na **9 zaključnih, neodvisno testirljivih faz (Faza 0 – Faza 8)**, ki **100-% sočasno delujejo nad obstoječimi produkcijskimi tabelami `DBZDR` in `DBRECEPC` (`EE8MSWIN1250`)** vzporedno z obstoječim Delphi ZIS.

Za vsako fazo z zapisovanjem v bazo se pred prehodom v produkcijo pripravi standardni **4-delni SQL regresijski testni paket** (`01_seed_test_data_*.sql`, `02_snapshot_and_compare.sql`, `03_reset_for_rerun.sql`, `04_cleanup_all_test_data.sql` + avtomatski `node:test` E2E testi) za bitno primerjavo zapisov med Delphi in Web aplikacijo.

| Faza | Naziv sklopa (*Per Partes*) | Pokriti meniji iz te specifikacije | Ponovna uporaba `@ros/core` & `@ros/skupni` + nove komponente | Status |
| :-: | :--- | :--- | :--- | :-: |
| **Faza 0** | **Temeljno ogrodje `ROS Web ZIS` + lokalni most `RosZisBridge.exe` + `.NET x86` mikroservis nad originalnim `IKLib.dll`** | Pogl. 0, Pogl. 1 (`TB_Online` osnova), `ZISWWEB.MD`, `ZISWWEB_IKLIB_ANALIZA.MD` | `@ros/core` (`dbManager` multi-pool `DBZDR`+`DBRECEPC`+`GASTRO`+`DBGKSK`, `authService` BCrypt, `privilegeService` `PROJEKT_ID=51/55` z `allowMenuSync:false`, `sessionMiddleware` Keep-Alive, `readinessService`, `kronologijaService` na `DBZDR` `1009`, `gdprService` razširitev za `GDPR_OBRAVNAVA`/`GDPR_CK`, `seqService` Oracle+MSSQL tabeli). Delphi 32-bit `RosZisBridge.exe` (`127.0.0.1:17443` nad `UnitKarticaONL.pas`/`IHIS2.dll`) + `RosEzdravjeApi` (originalni `IKLib.dll` + `RosPdfCryptoService` za podpis PDF z geslom). | ⏳ Načrtovano |
| **Faza 1** | **Šifranti ZIS, nacionalne klasifikacije (`Zdr_sifrant`) in razširitev `GOST`** | Meni 1 (`Šifranti - splošni`), Meni 3 (`Šifranti - zdravstvo`), `Zdr_sifrant.DPR`, 16 šifrantov ČK | Razširitev `GOST` v `@ros/skupni` z zavihkom *ZIS* (`ZZZSSTEV`, `OBCINA_ID`, `POKLIC_ID`...) in varovali; ločeni ZIS šifranti brez kolizij (`zis-vrste-placil`, `zis-popusti`, `zis-delovna-mesta`), `STORITVE` z 2 zavihkoma in avto-sinhronizacijo v `DBRECEPC.STORITEV (7)` + `STORITEV_NAZIVI`, `STOR_DLM` s kontrolo kvanta in `HKRSTOR`, `PLACNIKI`, `PLA_STOR`, `VREDTOCK`, `DIAGNOZE` (F2 MKB-10), `MTP`, `FIL_STOR1`/`FIL_STOR2`, `CK_INI`. | ⏳ Načrtovano |
| **Faza 2** | **Klinični dokumenti, HTML šablone, TipTap WordPad urejevalnik, dvojni STT narek/diktafon in 2-stopenjska oddaja v NIJZ CRPP** | Orodna vrstica `B_izvid` / `b_kartoteka` / `RzEKar`, Meni 2 (`Zdravniški del`), Meni 8 (`FTH poročilo`), Meni 12 (`Izvid`, `Odpustnica`, `Podaljšanje`, `Nega`, `Kartoteke`) | *Najвиšja dodana vrednost za zdravnike (Pilot iz `ZISWWEB.MD`!):* zamenjava MS Word OLE s TipTap HTML5 A4 urejevalnikom (`#01..#NN` + `{{...}}` šablone iz `DOKUMENTI_SABLONE`, zaklenjena glava pacienta, F2 medicinske fraze/MKB-10), dvojni STT (Cloud Gemini EU / On-Premise `faster-whisper` + `Gemma 4`) za mikrofon in prenosni diktafon, Headless PDF/A-1b, tihi PAdES podpis + zaščita z geslom, 2-stopenjski RIZDDZ tok v `EZ_PRILOGE` + samodejni XML diagnoze v CRPP. | ⏳ Načrtovano |
| **Faza 3** | **Čakalna knjiga in eNaročanje (spletna zamenjava `ZIS_CK.dpr` + ZIS ČK mostovi)** | Meni 7 (`Čakalna knjiga` + `TipIzpisa 1..30` v `DialogVpisPogojev`) & `ZIS_CK.dpr` | Spletni `FormCK` + 4-zavihkovni `DialogCK` z `RosDirtyGuard`, `CAKALNA_KNJIGA_LOG` revizijo, upravljanjem kvot `TERMINI_IVZ` (kopiranje tedna, 8-nivojska kontrola kapacitet), CTE izračunom `GETFREESLOTS` brez prehitevanja vrste, KZZ On-line branjem, prevzemom/sprejemom/zaključkom eNapotnice in FTH eDN (`DialogPrenosVCK`), kontrolo rokov `30/90/180` dni, `V10`/`I10` obveščanjem, SMS in izvozom NIJZ XML `CakalniSeznam_v1.4.xsd`. | ⏳ Načrtovano |
| **Faza 4** | **Sprejem obravnav, Rezervacije in povezava s HIS hotelsko recepcijo** | Meni 8 (`Prijava/Popravki/Brisanje obravnave`, `Izpisi kartončkov`, `Storno konca`), Meni 9 (`Rezervacije` — razen blagajne), Meni 12 (`Šablone '7'`) | Spletni 9-zavihkovni `DialogObravnav` in `DialogHitreRezervacije`, krožni tok `KroznaIzbira`, branje KZZ/TZO/eVročanja, grafični izbor gosta iz HIS hotelske sobe (`DialogHotel`), prenos HIS paketov (`CENIK_SEST`) in HIS rezervacij (`KORISTI_ZDR`), šablonske obravnave (`STAT_OBR='7'`) ter HTML5/PDF tiskanje terapevtskih kartončkov in nalepk (`FormIzbiraIzpisa 1..23`). | ⏳ Načrtovano |
| **Faza 5** | **Kapacitetni termini, Avtomatski razporejevalnik terapij, Mreža zasedenosti in Rekreacije** | Meni 4 (`Delovna mesta`), Meni 5 (`Termini`), Meni 6 (`Urniki`), `Rekreacije.dpr` & `Zasedenost.dpr` | Spletno generiranje `OSN__TAB` → `TAB__TER` (z `IZL__DAN`, *Odstrani dan*, *Premik terminov s terapijami* in arhivom `ZGODOVINA`), `OSN_URN` z varovalom `ZDRAVNIK_DANE=1` in živo analitiko točk/FTH, 100-% identični 7-stopenjski atomarni razporejevalnik `RazporediObravnavo` (`SEMAFOR`, `URA_KON` vs. `URA_KONRAZM`, `FIL_STOR1`/`FIL_STOR2`), interaktivna spletna **Dnevna in 15/31-dnevna Mreža zasedenosti**, vpis terapevtov, `URNIKTER_DEL` in grafi zasedenosti (`Chart.js`). | ⏳ Načrtovano |
| **Faza 6** | **Klinični moduli eZdravja in ZZZS On-line (eRecept, eNapotnica/eDN, MTP, ePIZ, eVročanje)** | Orodna vrstica `RzVrocanje`, `RzEPIZ`, `RzMTP`, `Rz_ezdravje`; Meni 12 (`Recept`, `Izdana zdravila`, `COVID`) | Izdaja/popravek/preklic eNapotnice in eDN (`FormNapotnica` + `FormOpravila`), predpisovanje eReceptov iz CBZ in magistralnih pripravkov (`FormRecept`), On-line MTP naročilnice (`FormMTP`), ePIZ predlogi imenovanemu zdravniku s pripenjanjem CRPP prilog in XML podpisom (`FormPredlogiIzbranemuZdravniku`), pregled eVročanja s kreiranjem HIS napotnic (`FormPregledEVrocanje`). | ⏳ Načrtovano |
| **Faza 7** | **Zaključki obravnav, Virtualna Blagajna, FURS/POS/Boni, Obračuni OZZ/PZZ, GK/SK in ERIP** | Meni 8 (`Zaključki`, `Zaključki samoplačnikov`), Meni 9 (`Brez rezervacije 501`, `Zaključek rez.`), Meni 10 (`Obračuni`), `RIP.dpr` | Izračun `ZAKLJUCI` + `ZAKLANAL` (`4` tipi cenikov, `01.01.2024` OZZ 100 %, `F0001..F0008` + `ZAKLANAL_DODATEK`, Seznam A `ZAKLANAL_DBZA`, CRM popusti in točke), Virtualna blagajna z delitvijo računa (`RACUNI_PLACILA`, POS, SmartGifty/BONI, kuponi, FURS `RFISK` + VKR + QR, celotni/delni `'O'` prenos na HIS sobo `PREMESTITEV`), mesečni zbirni obračun `IzvediObracun` (`TIP_ZAVAROVANCA 18/19`, PZZ provizija `PRO01`), ZZZS pošiljke/cenik `22`, prenos v `DBGKSK` (`Zapis_V_SK`) in spletna integracija **ERIP (ZZZS Izdatki V8.19 & PZZ XML)**. | ⏳ Načrtovano |
| **Faza 8** | **Poročilni center (`Izpisi TipIzpisa 1..136`), Letna primerjava in NIJZ državna poročanja (BSO & eSZBO)** | Meni 11 (`Izpisi`, `Letna primerjava`, `Kronologija`) in Meni 12 (`Popravki podatkov`, `Prenos podatkov` BSO, `Priprava eSZBO`) | Spletni poročilni center (integracija z `ROS Web Report :3040` / `@ros/skupni` `exportService` `.xlsx` + `EE8MSWIN1250` `.csv` + A4 PDF za vseh ~85 aktivnih izpisov `FormDnevnikZakl`), interaktivna `Letna primerjava prometa`, NIJZ Rehabilitacijski list (`ZBIRPODATKOV` s 35 SQL kontrolami in XML izvozom) ter NIJZ **eSZBO (`SZBO_SKUP`, `SZBO_POZA`, `NOST`)**. | ⏳ Načrtovano |

---

### Dnevnik sprememb zapisnika (*Sproti dopolnjevano*)
- **29. 12. 2026 (v1.0):** Izdelana celovita izvorno-preverjena specifikacija obstoječe Delphi kode (`delphap3\zdravstvo`, `zdravstvo_sifrant`, `Rekreacije`, `Zasedenost`, `ros40`, `ihis2`, `psr_gk`, `kartica`, `ZdravstvoClient`, `Delphap5\RIPxml` in `delphap7_marjan\Cakalna_knjiga\ZIS_CK.dpr`) po strukturi `TMainMenu` in `SpeedBar` ter postavljen 9-fazni načrt izvedbe *per partes* (Faze 0–8).
