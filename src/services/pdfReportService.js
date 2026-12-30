'use strict';

// Deterministični, 100 % vgrajen Rich-HTML -> A4 PDF/1.4 pogon (brez MS Word OLE in brez ločene namestitve)
// Podpira polno "WordPad" HTML oblikovanje:
//   - Naslove (H1-H3), odstavke, poravnave (left/center/right/justify), zamike in navedke (blockquote)
//   - Krepko, ležeče, podčrtano, prečrtano, pisave (Helvetica/Arial, Times, Courier), velikosti v pt/px
//   - Barve besedila, barvne označevalce ozadja (highlight), barvne bloke/okvirje in vodoravne črte (<hr>)
//   - Oštevilčene in označene sezname (<ul>, <ol>, <li>) ter večstolpčne tabele (<table>, <tr>, <th>, <td>)
//   - Večstranski A4 prelom in slovenske šumnike (Č, Š, Ž, Ć, Đ) v kodni tabeli Windows-1250
//   - ZIS pozicijske žetone (#01..#08) in klinične HTML šablone (Izvid, Odpustnica, Podaljšanje)

const WIN1250_MAP = {
  'Č': 0xC8,
  'č': 0xE8,
  'Š': 0x8A,
  'š': 0x9A,
  'Ž': 0x8E,
  'ž': 0x9E,
  'Ć': 0xC6,
  'ć': 0xE6,
  'Đ': 0xD0,
  'đ': 0xF0,
  '€': 0x80,
  '–': 0x96,
  '—': 0x97,
  '•': 0x95
};

const NAMED_COLORS = {
  black: [0.06, 0.09, 0.16],
  white: [1, 1, 1],
  red: [0.73, 0.11, 0.11],
  darkred: [0.6, 0.08, 0.08],
  blue: [0.12, 0.23, 0.54],
  navy: [0.1, 0.22, 0.45],
  teal: [0.05, 0.46, 0.43],
  green: [0.08, 0.5, 0.24],
  gray: [0.39, 0.45, 0.55],
  grey: [0.39, 0.45, 0.55],
  yellow: [1.0, 0.94, 0.54]
};

function escapeHtml(str) {
  return String(str ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function decodeHtmlEntities(str) {
  return String(str ?? '')
    .replace(/&nbsp;/gi, ' ')
    .replace(/&bull;/gi, '•')
    .replace(/&ndash;/gi, '–')
    .replace(/&mdash;/gi, '—')
    .replace(/&euro;/gi, '€')
    .replace(/&deg;/gi, '°')
    .replace(/&times;/gi, '×')
    .replace(/&quot;/gi, '"')
    .replace(/&#39;|&apos;/gi, "'")
    .replace(/&lt;/gi, '<')
    .replace(/&gt;/gi, '>')
    .replace(/&#x([0-9a-f]+);/gi, (_, hex) => String.fromCodePoint(parseInt(hex, 16)))
    .replace(/&#(\d+);/g, (_, dec) => String.fromCodePoint(parseInt(dec, 10)))
    .replace(/&amp;/gi, '&');
}

function encodePdfWin1250Literal(text) {
  const str = String(text ?? '');
  let out = '(';
  for (let i = 0; i < str.length; i++) {
    const ch = str[i];
    if (ch === '\\' || ch === '(' || ch === ')') {
      out += '\\' + ch;
      continue;
    }
    if (Object.prototype.hasOwnProperty.call(WIN1250_MAP, ch)) {
      const code = WIN1250_MAP[ch];
      out += '\\' + code.toString(8).padStart(3, '0');
      continue;
    }
    const cp = str.charCodeAt(i);
    if (cp >= 32 && cp <= 126) {
      out += ch;
    } else if (cp >= 160 && cp <= 255) {
      out += '\\' + cp.toString(8).padStart(3, '0');
    } else {
      out += ' ';
    }
  }
  out += ')';
  return out;
}

function parseCssColor(raw) {
  if (!raw) return null;
  const s = String(raw).trim().toLowerCase();
  if (!s || s === 'transparent' || s === 'none' || s === 'inherit' || s === 'initial') return null;
  if (NAMED_COLORS[s]) return NAMED_COLORS[s];

  const hex6 = s.match(/^#([0-9a-f]{6})$/i);
  if (hex6) {
    const h = hex6[1];
    return [
      parseInt(h.slice(0, 2), 16) / 255,
      parseInt(h.slice(2, 4), 16) / 255,
      parseInt(h.slice(4, 6), 16) / 255
    ];
  }
  const hex3 = s.match(/^#([0-9a-f]{3})$/i);
  if (hex3) {
    const h = hex3[1];
    return [
      parseInt(h[0] + h[0], 16) / 255,
      parseInt(h[1] + h[1], 16) / 255,
      parseInt(h[2] + h[2], 16) / 255
    ];
  }
  const rgb = s.match(/^rgba?\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)(?:\s*,\s*([0-9.]+))?\s*\)$/i);
  if (rgb) {
    if (rgb[4] !== undefined && parseFloat(rgb[4]) === 0) return null;
    return [
      Math.min(255, parseInt(rgb[1], 10)) / 255,
      Math.min(255, parseInt(rgb[2], 10)) / 255,
      Math.min(255, parseInt(rgb[3], 10)) / 255
    ];
  }
  return null;
}

function fmtRgb(rgb) {
  return rgb.map((v) => Number(v).toFixed(3)).join(' ');
}

function parseFontSizePt(val, fallbackPt) {
  if (!val) return fallbackPt;
  const s = String(val).trim().toLowerCase();
  const ptMatch = s.match(/^([0-9.]+)\s*pt$/);
  if (ptMatch) return Math.max(6, Math.min(36, parseFloat(ptMatch[1])));
  const pxMatch = s.match(/^([0-9.]+)\s*px$/);
  if (pxMatch) return Math.max(6, Math.min(36, parseFloat(pxMatch[1]) * 0.75));
  const emMatch = s.match(/^([0-9.]+)\s*(?:em|rem)$/);
  if (emMatch) return Math.max(6, Math.min(36, parseFloat(emMatch[1]) * fallbackPt));
  const legacyMap = { '1': 9, '2': 10, '3': 11, '4': 12, '5': 14, '6': 16, '7': 18 };
  if (legacyMap[s]) return legacyMap[s];
  return fallbackPt;
}

// Izbira enega od 12 vgrajenih PDF Type1 fontov (/F1 .. /F12)
function resolvePdfFontRef(family, bold, italic) {
  const fam = String(family || 'sans').toLowerCase();
  let baseIdx = 1; // 1..4 Helvetica, 5..8 Times, 9..12 Courier
  if (fam.includes('times') || fam.includes('georgia') || fam === 'serif') {
    baseIdx = 5;
  } else if (fam.includes('courier') || fam.includes('mono') || fam.includes('consolas')) {
    baseIdx = 9;
  }
  let offset = 0;
  if (bold && italic) offset = 3;
  else if (italic) offset = 2;
  else if (bold) offset = 1;
  return '/F' + (baseIdx + offset);
}

// Natančna ocena širine znaka za proporcionalne (Helvetica / Times) in monospace (Courier) pisave
function measureTextWidthPt(text, fontSize, family, bold) {
  const str = String(text || '');
  if (!str) return 0;
  const fam = String(family || 'sans').toLowerCase();
  if (fam.includes('courier') || fam.includes('mono') || fam.includes('consolas')) {
    return str.length * fontSize * 0.6;
  }
  const isSerif = fam.includes('times') || fam === 'serif';
  let units = 0;
  for (let i = 0; i < str.length; i++) {
    const ch = str[i];
    if ('iIlj1!.,:;\'| '.includes(ch)) units += ch === ' ' ? 0.28 : 0.27;
    else if ('ftrt()-[]"{}'.includes(ch)) units += 0.35;
    else if ('mwMW@%—'.includes(ch)) units += 0.84;
    else if (ch >= 'A' && ch <= 'Z') units += 0.67;
    else if ('ČŠŽĆĐ'.includes(ch)) units += 0.68;
    else if ('čšžćđ'.includes(ch)) units += 0.52;
    else if (ch >= '0' && ch <= '9') units += 0.55;
    else units += isSerif ? 0.50 : 0.53;
  }
  if (bold) units *= 1.05;
  return units * fontSize;
}

// Zamenjava pozicijskih žetonov (#01..#08 iz Delphi Sablone\IZVID.htm & ODPUSTNICA.htm) in {{...}} značk
function replaceClinicalTokens(html, params = {}) {
  const p = normalizeReportParams(params);
  return String(html || '')
    .replace(/#01\b|\{\{\s*pacient\.imePriimek\s*\}\}|\{\{\s*pacientNaziv\s*\}\}/gi, escapeHtml(p.pacientNaziv))
    .replace(/#02\b|\{\{\s*pacient\.datumRojstva\s*\}\}|\{\{\s*datumRojstvaEu\s*\}\}/gi, escapeHtml(p.datumRojstvaEu))
    .replace(/#03\b|\{\{\s*pacient\.naslov\s*\}\}|\{\{\s*naslovPacienta\s*\}\}/gi, escapeHtml(p.naslovPacienta))
    .replace(/#04\b|\{\{\s*pacient\.zzzsStevilka\s*\}\}|\{\{\s*zzzsStev\s*\}\}/gi, escapeHtml(`ZZZS: ${p.zzzsStev}`))
    .replace(/#05\b|\{\{\s*obravnava\.datumPrihoda\s*\}\}/gi, escapeHtml(p.datumPrihodaEu || p.datumObravnaveEu))
    .replace(/#06\b|\{\{\s*obravnava\.datumOdhoda\s*\}\}/gi, escapeHtml(p.datumOdhodaEu || p.datumObravnaveEu))
    .replace(/#07\b|\{\{\s*obravnava\.diagnoza\s*\}\}|\{\{\s*diagnoza\s*\}\}/gi, escapeHtml(p.diagnoza))
    .replace(/#08\b|\{\{\s*obravnava\.terapija\s*\}\}|\{\{\s*terapijaInMnenje\s*\}\}/gi, escapeHtml(p.terapijaInMnenje));
}

function normalizeReportParams(raw = {}) {
  return {
    ustanova: String(raw.ustanova || 'ZDRAVSTVENI INFORMACIJSKI SISTEM — ROS Web ZIS').trim(),
    naslovDokumenta: String(raw.naslovDokumenta || 'SPECIALISTIČNI ZDRAVNIŠKI IZVID').trim(),
    pacientNaziv: String(raw.pacientNaziv || 'VZOREC JANEZ').trim(),
    gostId: raw.gostId ?? 1,
    zzzsStev: String(raw.zzzsStev || '045178605').trim(),
    datumRojstvaEu: String(raw.datumRojstvaEu || '14.05.1975').trim(),
    naslovPacienta: String(raw.naslovPacienta || 'Slovenija').trim(),
    obravnavaId: raw.obravnavaId ?? 1001,
    datumObravnaveEu: String(raw.datumObravnaveEu || '29.12.2026').trim(),
    datumPrihodaEu: String(raw.datumPrihodaEu || raw.datumObravnaveEu || '15.12.2026').trim(),
    datumOdhodaEu: String(raw.datumOdhodaEu || raw.datumObravnaveEu || '29.12.2026').trim(),
    diagnoza: String(raw.diagnoza || 'M54.5 Bolečina v križu (lumbalgija)').trim(),
    zdravnik: String(raw.zdravnik || 'dr. med. Specialist ZIS').trim(),
    anamnezaInStatus: String(
      raw.anamnezaInStatus ||
        'Pacient prihaja na kontrolni fiziatrični pregled. Gibljivost hrbtenice izboljšana, nevrološki izvid brez izpadov. Priporočamo nadaljevanje balneoterapije in vaj za stabilizacijo trupa.'
    ).trim(),
    terapijaInMnenje: String(
      raw.terapijaInMnenje ||
        'Nadaljevanje rehabilitacije po programu ZZZS, kontrola po zaključku terapij. Dokument pripravljen za PAdES digitalni podpis in varno pošiljanje.'
    ).trim()
  };
}

// Predpripravljene ZIS HTML šablone za vgrajeni WordPad urejevalnik
function buildClinicalReportHtml(rawParams = {}, templateKey = 'izvid') {
  const p = normalizeReportParams(rawParams);
  const tpl = String(templateKey || 'izvid').trim().toLowerCase();
  const anamnezaHtml = escapeHtml(p.anamnezaInStatus).replace(/\r?\n/g, '<br>');
  const terapijaHtml = escapeHtml(p.terapijaInMnenje).replace(/\r?\n/g, '<br>');

  if (tpl === 'odpustnica') {
    return [
      `<div style="background-color: #193873; color: #ffffff; padding: 8px 12px;">`,
      `  <p style="margin: 0; font-size: 12pt;"><b>${escapeHtml(p.ustanova)}</b></p>`,
      `  <p style="margin: 0; font-size: 8.5pt;">ZDRAVILIŠKA / REHABILITACIJSKA ODPUSTNICA (ZIS šablona #01–#08)</p>`,
      `</div>`,
      `<h1>ODPUSTNO PISMO / ZDRAVNIŠKA ODPUSTNICA</h1>`,
      `<table style="width: 100%; border-collapse: collapse;">`,
      `  <tbody>`,
      `    <tr>`,
      `      <th style="width: 24%; background-color: #f1f5f9; border: 1px solid #94a3b8; padding: 5px;">Pacient (#01)</th>`,
      `      <td style="width: 42%; border: 1px solid #94a3b8; padding: 5px;"><b>${escapeHtml(p.pacientNaziv)}</b> (ID: ${escapeHtml(p.gostId)})</td>`,
      `      <th style="width: 16%; background-color: #f1f5f9; border: 1px solid #94a3b8; padding: 5px;">Rojen (#02)</th>`,
      `      <td style="width: 18%; border: 1px solid #94a3b8; padding: 5px;">${escapeHtml(p.datumRojstvaEu)}</td>`,
      `    </tr>`,
      `    <tr>`,
      `      <th style="background-color: #f1f5f9; border: 1px solid #94a3b8; padding: 5px;">Naslov (#03)</th>`,
      `      <td style="border: 1px solid #94a3b8; padding: 5px;">${escapeHtml(p.naslovPacienta)}</td>`,
      `      <th style="background-color: #f1f5f9; border: 1px solid #94a3b8; padding: 5px;">ZZZS št. (#04)</th>`,
      `      <td style="border: 1px solid #94a3b8; padding: 5px;"><b>${escapeHtml(p.zzzsStev)}</b></td>`,
      `    </tr>`,
      `    <tr>`,
      `      <th style="background-color: #f1f5f9; border: 1px solid #94a3b8; padding: 5px;">Prihod (#05)</th>`,
      `      <td style="border: 1px solid #94a3b8; padding: 5px;">${escapeHtml(p.datumPrihodaEu)} (Obravnava #${escapeHtml(p.obravnavaId)})</td>`,
      `      <th style="background-color: #f1f5f9; border: 1px solid #94a3b8; padding: 5px;">Odhod (#06)</th>`,
      `      <td style="border: 1px solid #94a3b8; padding: 5px;">${escapeHtml(p.datumOdhodaEu)}</td>`,
      `    </tr>`,
      `  </tbody>`,
      `</table>`,
      `<h2>1. DIAGNOZA OB ODPUSTU (#07)</h2>`,
      `<p><b>${escapeHtml(p.diagnoza)}</b></p>`,
      `<h2>2. ANAMNEZA IN KLINIČNI STATUS OB SPREJEMU</h2>`,
      `<div data-zis-section="anamneza"><p>${anamnezaHtml}</p></div>`,
      `<h2>3. OPRAVLJENE TERAPIJE (#08)</h2>`,
      `<div data-zis-section="status">`,
      `<table style="width: 100%; border-collapse: collapse;">`,
      `  <thead>`,
      `    <tr>`,
      `      <th style="width: 55%; background-color: #f1f5f9; border: 1px solid #94a3b8; padding: 4px;">Vrsta fizikalne / balneo terapije</th>`,
      `      <th style="width: 20%; background-color: #f1f5f9; border: 1px solid #94a3b8; padding: 4px;">Število</th>`,
      `      <th style="width: 25%; background-color: #f1f5f9; border: 1px solid #94a3b8; padding: 4px;">Odziv / opomba</th>`,
      `    </tr>`,
      `  </thead>`,
      `  <tbody>`,
      `    <tr><td style="border: 1px solid #94a3b8; padding: 4px;">Individualna medicinska telovadba (kinezioterapija)</td><td style="border: 1px solid #94a3b8; padding: 4px;">10 ×</td><td style="border: 1px solid #94a3b8; padding: 4px;">Dobro prenaša</td></tr>`,
      `    <tr><td style="border: 1px solid #94a3b8; padding: 4px;">Hidroterapija v termalnem bazenu</td><td style="border: 1px solid #94a3b8; padding: 4px;">10 ×</td><td style="border: 1px solid #94a3b8; padding: 4px;">Izboljšana gibljivost</td></tr>`,
      `    <tr><td style="border: 1px solid #94a3b8; padding: 4px;">Protibolečinska elektroterapija (IF / TENS)</td><td style="border: 1px solid #94a3b8; padding: 4px;">8 ×</td><td style="border: 1px solid #94a3b8; padding: 4px;">Zmanjšanje bolečine</td></tr>`,
      `  </tbody>`,
      `</table>`,
      `</div>`,
      `<h2>4. STANJE OB ODHODU IN NAVODILA ZA OSEBNEGA ZDRAVNIKA</h2>`,
      `<div data-zis-section="mnenje"><p>${terapijaHtml}</p></div>`,
      `<hr>`,
      `<p style="text-align: right;">Odgovorni zdravnik specialist:<br><b>${escapeHtml(p.zdravnik)}</b></p>`
    ].join('\n');
  }

  if (tpl === 'podaljsanje') {
    return [
      `<div style="background-color: #0f766e; color: #ffffff; padding: 8px 12px;">`,
      `  <p style="margin: 0; font-size: 12pt;"><b>${escapeHtml(p.ustanova)}</b></p>`,
      `  <p style="margin: 0; font-size: 8.5pt;">PREDLOG IMENOVANEMU ZDRAVNIKU ZZZS ZA PODALJŠANJE REHABILITACIJE</p>`,
      `</div>`,
      `<h1>PREDLOG ZA PODALJŠANJE ZDRAVILIŠKEGA ZDRAVLJENJA</h1>`,
      `<p><b>Zavarovana oseba:</b> ${escapeHtml(p.pacientNaziv)} (ZZZS št.: <b>${escapeHtml(p.zzzsStev)}</b>, roj. ${escapeHtml(p.datumRojstvaEu)})<br>`,
      `<b>Naslov:</b> ${escapeHtml(p.naslovPacienta)} · <b>Št. obravnave:</b> ${escapeHtml(p.obravnavaId)} · <b>Datum:</b> ${escapeHtml(p.datumObravnaveEu)}</p>`,
      `<h2>1. Vodilna diagnoza (MKB-10)</h2>`,
      `<p><b>${escapeHtml(p.diagnoza)}</b></p>`,
      `<h2>2. Anamneza, dosedanji potek rehabilitacije in funkcionalni status</h2>`,
      `<div data-zis-section="anamneza"><p>${anamnezaHtml}</p></div>`,
      `<h2>3. Strokovna utemeljitev podaljšanja in mnenje</h2>`,
      `<div data-zis-section="mnenje">`,
      `<ul>`,
      `  <li>Dosežen merljiv funkcionalni napredek, vendar rehabilitacijski cilji še niso v celoti zaključeni.</li>`,
      `  <li>Predlagamo podaljšanje strnjene stacionarne rehabilitacije za <b>7 dni</b> po standardu ZZZS.</li>`,
      `</ul>`,
      `<p>${terapijaHtml}</p>`,
      `</div>`,
      `<hr>`,
      `<p style="text-align: right;">Lečeči zdravnik specialist:<br><b>${escapeHtml(p.zdravnik)}</b></p>`
    ].join('\n');
  }

  // Privzeta šablona: Specialistični zdravniški izvid ('izvid')
  return [
    `<div style="background-color: #193873; color: #ffffff; padding: 8px 12px;">`,
    `  <p style="margin: 0; font-size: 12pt;"><b>${escapeHtml(p.ustanova)}</b></p>`,
    `  <p style="margin: 0; font-size: 8.5pt;">Izpis iz baze DBZDR / DBRECEPC (kodna tabela EE8MSWIN1250 — ČŠŽčšž)</p>`,
    `</div>`,
    `<h1>${escapeHtml(p.naslovDokumenta)}</h1>`,
    `<table style="width: 100%; border-collapse: collapse;">`,
    `  <tbody>`,
    `    <tr>`,
    `      <th style="width: 24%; background-color: #f1f5f9; border: 1px solid #cbd5e1; padding: 5px;">Pacient</th>`,
    `      <td style="width: 42%; border: 1px solid #cbd5e1; padding: 5px;"><b>${escapeHtml(p.pacientNaziv)}</b> (GOST_ID: ${escapeHtml(p.gostId)})</td>`,
    `      <th style="width: 18%; background-color: #f1f5f9; border: 1px solid #cbd5e1; padding: 5px;">ZZZS številka</th>`,
    `      <td style="width: 16%; border: 1px solid #cbd5e1; padding: 5px;"><b>${escapeHtml(p.zzzsStev || '-')}</b></td>`,
    `    </tr>`,
    `    <tr>`,
    `      <th style="background-color: #f1f5f9; border: 1px solid #cbd5e1; padding: 5px;">Naslov</th>`,
    `      <td style="border: 1px solid #cbd5e1; padding: 5px;">${escapeHtml(p.naslovPacienta || '-')}</td>`,
    `      <th style="background-color: #f1f5f9; border: 1px solid #cbd5e1; padding: 5px;">Datum rojstva</th>`,
    `      <td style="border: 1px solid #cbd5e1; padding: 5px;">${escapeHtml(p.datumRojstvaEu || '-')}</td>`,
    `    </tr>`,
    `    <tr>`,
    `      <th style="background-color: #f1f5f9; border: 1px solid #cbd5e1; padding: 5px;">Št. obravnave</th>`,
    `      <td style="border: 1px solid #cbd5e1; padding: 5px;"><b>#${escapeHtml(p.obravnavaId)}</b></td>`,
    `      <th style="background-color: #f1f5f9; border: 1px solid #cbd5e1; padding: 5px;">Datum izvida</th>`,
    `      <td style="border: 1px solid #cbd5e1; padding: 5px;">${escapeHtml(p.datumObravnaveEu)}</td>`,
    `    </tr>`,
    `  </tbody>`,
    `</table>`,
    `<h2>1. Klinična diagnoza (MKB-10)</h2>`,
    `<p><b>${escapeHtml(p.diagnoza || 'Brez navedene diagnoze')}</b></p>`,
    `<h2>2. Anamneza (vnos zdravnika ali narek prek mikrofona)</h2>`,
    `<div data-zis-section="anamneza"><p>${anamnezaHtml}</p></div>`,
    `<h2>3. Klinični status in izvidi</h2>`,
    `<div data-zis-section="status"><p>Pacient neprizadet, afebrilen, kardiorespiratorno kompenziran. Gibljivost izboljšana, brez svežih nevroloških izpadov.</p></div>`,
    `<h2>4. Terapija, zaključno mnenje in navodila</h2>`,
    `<div data-zis-section="mnenje"><p>${terapijaHtml}</p></div>`,
    `<hr>`,
    `<p style="text-align: right;">Odgovorni zdravnik / avtor izvida:<br><b>${escapeHtml(p.zdravnik)}</b></p>`
  ].join('\n');
}

// --- LAHEK VGRADNI HTML DOM TOKENIZER & AST RAZČLENJEVALNIK ---
const VOID_TAGS = new Set(['br', 'hr', 'img', 'meta', 'link', 'input', 'col']);

function parseAttributes(attrText) {
  const attrs = {};
  if (!attrText) return attrs;
  const re = /([a-zA-Z0-9_:-]+)(?:\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'=<>`]+)))?/g;
  let m;
  while ((m = re.exec(attrText)) !== null) {
    const key = m[1].toLowerCase();
    const val = m[2] !== undefined ? m[2] : m[3] !== undefined ? m[3] : m[4] !== undefined ? m[4] : '';
    attrs[key] = decodeHtmlEntities(val);
  }
  return attrs;
}

function parseInlineStyle(styleStr) {
  const map = {};
  if (!styleStr) return map;
  for (const part of String(styleStr).split(';')) {
    const idx = part.indexOf(':');
    if (idx <= 0) continue;
    const k = part.slice(0, idx).trim().toLowerCase();
    const v = part.slice(idx + 1).trim();
    if (k && v) map[k] = v;
  }
  return map;
}

function parseHtmlToAst(rawHtml) {
  let src = String(rawHtml || '')
    .replace(/<!--[\s\S]*?-->/g, '')
    .replace(/<!\[if[\s\S]*?<!\[endif\]>/gi, '')
    .replace(/<script[\s\S]*?<\/script>/gi, '')
    .replace(/<style[\s\S]*?<\/style>/gi, '')
    .replace(/<xml[\s\S]*?<\/xml>/gi, '')
    .replace(/<\/?(?:o|w|v):[a-z0-9_-]+[^>]*>/gi, '');

  const bodyMatch = src.match(/<body[^>]*>([\s\S]*?)<\/body>/i);
  if (bodyMatch) src = bodyMatch[1];

  const root = { type: 'element', tag: 'root', attrs: {}, style: {}, children: [] };
  const stack = [root];

  const tokenRe = /<\/?([a-zA-Z0-9:_-]+)([^>]*)>|([^<]+)/g;
  let match;
  while ((match = tokenRe.exec(src)) !== null) {
    const full = match[0];
    if (match[3] !== undefined) {
      const rawTxt = match[3];
      if (rawTxt) {
        stack[stack.length - 1].children.push({
          type: 'text',
          text: decodeHtmlEntities(rawTxt)
        });
      }
      continue;
    }

    const tagName = match[1].toLowerCase();
    const attrPart = match[2] || '';
    const isClosing = full.startsWith('</');
    const isSelfClosing = VOID_TAGS.has(tagName) || /\/\s*>$/.test(full);

    if (isClosing) {
      for (let i = stack.length - 1; i > 0; i--) {
        if (stack[i].tag === tagName) {
          stack.length = i;
          break;
        }
      }
      continue;
    }

    // Samodejno zapiranje odprtih <p>, <li>, <td>, <th>, <tr> pred sorodnim elementom
    const curTop = stack[stack.length - 1];
    if (tagName === 'li' && curTop.tag === 'li') stack.pop();
    if ((tagName === 'td' || tagName === 'th') && (curTop.tag === 'td' || curTop.tag === 'th')) stack.pop();
    if (tagName === 'tr') {
      while (stack.length > 1 && (stack[stack.length - 1].tag === 'td' || stack[stack.length - 1].tag === 'th' || stack[stack.length - 1].tag === 'tr')) {
        const popped = stack.pop();
        if (popped.tag === 'tr') break;
      }
    }

    const attrs = parseAttributes(attrPart);
    const node = {
      type: 'element',
      tag: tagName,
      attrs,
      style: parseInlineStyle(attrs.style),
      children: []
    };
    stack[stack.length - 1].children.push(node);
    if (!isSelfClosing) {
      stack.push(node);
    }
  }

  return root;
}

// --- POSTAVITEV IN IZRIS RICH-HTML AST V A4 PDF/1.4 STRANI ---
const BLOCK_TAGS = new Set([
  'p',
  'div',
  'h1',
  'h2',
  'h3',
  'h4',
  'blockquote',
  'ul',
  'ol',
  'li',
  'table',
  'hr',
  'pre',
  'section',
  'article',
  'header',
  'footer'
]);

function deriveChildInlineState(baseState, el) {
  const st = { ...baseState };
  const tag = el.tag;
  const css = el.style || {};
  const attrs = el.attrs || {};

  if (tag === 'b' || tag === 'strong' || tag === 'th') st.bold = true;
  if (tag === 'i' || tag === 'em') st.italic = true;
  if (tag === 'u' || tag === 'ins') st.underline = true;
  if (tag === 's' || tag === 'strike' || tag === 'del') st.strike = true;
  if (tag === 'code' || tag === 'pre') st.family = 'Courier';
  if (tag === 'small') st.fontSize = Math.max(7.5, st.fontSize * 0.86);
  if (tag === 'mark') st.bgColor = [1.0, 0.94, 0.54];

  if (tag === 'font') {
    if (attrs.color) {
      const c = parseCssColor(attrs.color);
      if (c) st.color = c;
    }
    if (attrs.face) st.family = attrs.face;
    if (attrs.size) st.fontSize = parseFontSizePt(attrs.size, st.fontSize);
  }

  if (css['font-weight']) {
    const fw = css['font-weight'].toLowerCase();
    if (fw === 'bold' || fw === 'bolder' || parseInt(fw, 10) >= 600) st.bold = true;
    else if (fw === 'normal' || parseInt(fw, 10) < 500) st.bold = false;
  }
  if (css['font-style']) {
    const fs = css['font-style'].toLowerCase();
    if (fs === 'italic' || fs === 'oblique') st.italic = true;
    else if (fs === 'normal') st.italic = false;
  }
  if (css['text-decoration'] || css['text-decoration-line']) {
    const td = (css['text-decoration'] || css['text-decoration-line']).toLowerCase();
    if (td.includes('underline')) st.underline = true;
    if (td.includes('line-through')) st.strike = true;
  }
  if (css['font-family']) {
    st.family = css['font-family'];
  }
  if (css['font-size']) {
    st.fontSize = parseFontSizePt(css['font-size'], st.fontSize);
  }
  if (css.color) {
    const c = parseCssColor(css.color);
    if (c) st.color = c;
  }
  if (css['background-color'] || css.background) {
    const bg = parseCssColor(css['background-color'] || css.background);
    if (bg) st.bgColor = bg;
  }

  return st;
}

function collectInlineRuns(nodes, inlineState, outRuns = []) {
  for (const n of nodes) {
    if (n.type === 'text') {
      const normalized = n.text.replace(/\r?\n/g, ' ').replace(/[ \t]+/g, ' ');
      if (normalized) {
        outRuns.push({ type: 'text', text: normalized, style: { ...inlineState } });
      }
      continue;
    }
    if (n.type !== 'element') continue;
    if (n.tag === 'br') {
      outRuns.push({ type: 'br', style: { ...inlineState } });
      continue;
    }
    const nextState = deriveChildInlineState(inlineState, n);
    collectInlineRuns(n.children, nextState, outRuns);
  }
  return outRuns;
}

// Razdeli inline runs v vrstice glede na maxWidthPt (z ohranitvijo posameznih slogov besed)
function wrapRunsIntoLines(runs, maxWidthPt) {
  const tokens = [];
  for (const r of runs) {
    if (r.type === 'br') {
      tokens.push({ type: 'br', style: r.style });
      continue;
    }
    const parts = r.text.match(/\S+|\s+/g) || [];
    for (const part of parts) {
      const isSpace = /^\s+$/.test(part);
      const txt = isSpace ? ' ' : part;
      const w = measureTextWidthPt(txt, r.style.fontSize, r.style.family, r.style.bold);
      tokens.push({
        type: isSpace ? 'space' : 'word',
        text: txt,
        width: w,
        style: r.style
      });
    }
  }

  const lines = [];
  let curItems = [];
  let curWidth = 0;

  const pushCurrentLine = (isHardBreak) => {
    while (curItems.length > 0 && curItems[curItems.length - 1].type === 'space') {
      const popped = curItems.pop();
      curWidth -= popped.width;
    }
    let maxFont = 10;
    for (const it of curItems) {
      if (it.style && it.style.fontSize > maxFont) maxFont = it.style.fontSize;
    }
    lines.push({
      items: curItems,
      width: Math.max(0, curWidth),
      maxFontSize: maxFont,
      lineHeight: Math.max(12.5, maxFont * 1.35),
      isLastInPara: Boolean(isHardBreak)
    });
    curItems = [];
    curWidth = 0;
  };

  for (const tok of tokens) {
    if (tok.type === 'br') {
      pushCurrentLine(true);
      continue;
    }
    if (tok.type === 'space') {
      if (curItems.length === 0) continue;
      curItems.push(tok);
      curWidth += tok.width;
      continue;
    }
    // Word token
    if (curItems.length > 0 && curWidth + tok.width > maxWidthPt) {
      pushCurrentLine(false);
    }
    curItems.push(tok);
    curWidth += tok.width;
  }

  if (curItems.length > 0 || lines.length === 0) {
    pushCurrentLine(true);
  } else if (lines.length > 0) {
    lines[lines.length - 1].isLastInPara = true;
  }

  return lines;
}

function drawStyledLine(cmds, line, xStart, yBaseline, availWidth, align) {
  if (!line || line.items.length === 0) return;

  const spaceIndices = [];
  for (let i = 0; i < line.items.length; i++) {
    if (line.items[i].type === 'space') spaceIndices.push(i);
  }

  let x = xStart;
  let extraPerSpace = 0;
  const leftover = Math.max(0, availWidth - line.width);
  if (align === 'center') {
    x += leftover / 2;
  } else if (align === 'right') {
    x += leftover;
  } else if (align === 'justify' && !line.isLastInPara && spaceIndices.length > 0 && leftover < availWidth * 0.35) {
    extraPerSpace = leftover / spaceIndices.length;
  }

  // Združi zaporedne elemente z enakim slogom (kadar ni justify dodatnega razmika), da je PDF koda kompaktna
  for (const item of line.items) {
    const st = item.style;
    const itemW = item.width + (item.type === 'space' ? extraPerSpace : 0);

    if (st.bgColor) {
      cmds.push(`${fmtRgb(st.bgColor)} rg`);
      cmds.push(`${x.toFixed(2)} ${(yBaseline - st.fontSize * 0.22).toFixed(2)} ${itemW.toFixed(2)} ${(st.fontSize * 1.18).toFixed(2)} re f`);
    }

    if (item.type !== 'space' || st.underline || st.strike) {
      const fontRef = resolvePdfFontRef(st.family, st.bold, st.italic);
      cmds.push(`${fmtRgb(st.color)} rg`);
      if (item.type !== 'space') {
        cmds.push(`BT ${fontRef} ${st.fontSize.toFixed(2)} Tf ${x.toFixed(2)} ${yBaseline.toFixed(2)} Td ${encodePdfWin1250Literal(item.text)} Tj ET`);
      }
      if (st.underline) {
        cmds.push(`${fmtRgb(st.color)} RG ${Math.max(0.5, st.fontSize * 0.06).toFixed(2)} w`);
        const uy = yBaseline - st.fontSize * 0.14;
        cmds.push(`${x.toFixed(2)} ${uy.toFixed(2)} m ${(x + itemW).toFixed(2)} ${uy.toFixed(2)} l S`);
      }
      if (st.strike) {
        cmds.push(`${fmtRgb(st.color)} RG ${Math.max(0.5, st.fontSize * 0.06).toFixed(2)} w`);
        const sy = yBaseline + st.fontSize * 0.28;
        cmds.push(`${x.toFixed(2)} ${sy.toFixed(2)} m ${(x + itemW).toFixed(2)} ${sy.toFixed(2)} l S`);
      }
    }

    x += itemW;
  }
}

function hasDirectBlockChildren(el) {
  return (el.children || []).some((c) => c.type === 'element' && BLOCK_TAGS.has(c.tag));
}

function extractTableRows(tableEl) {
  const rows = [];
  const visit = (node) => {
    for (const ch of node.children || []) {
      if (ch.type !== 'element') continue;
      if (ch.tag === 'tr') {
        const cells = (ch.children || []).filter((c) => c.type === 'element' && (c.tag === 'td' || c.tag === 'th'));
        if (cells.length > 0) rows.push(cells);
      } else if (ch.tag === 'thead' || ch.tag === 'tbody' || ch.tag === 'tfoot') {
        visit(ch);
      }
    }
  };
  visit(tableEl);
  return rows;
}

function parsePercentWidth(el) {
  const raw = (el.style && el.style.width) || (el.attrs && el.attrs.width) || '';
  const m = String(raw).trim().match(/^([0-9.]+)\s*%$/);
  return m ? parseFloat(m[1]) : null;
}

function renderRichHtmlToPdfBuffer(rawHtml, footerMeta = {}) {
  const PAGE_W = 595;
  const PAGE_H = 842;
  const MARGIN_L = 40;
  const MARGIN_R = 40;
  const MARGIN_TOP = 40;
  const MARGIN_BOTTOM = 74; // spodaj prostor za nogo in PAdES digitalni žig
  const CONTENT_W = PAGE_W - MARGIN_L - MARGIN_R;

  const ast = parseHtmlToAst(rawHtml);

  const pages = [[]];
  let curPageIdx = 0;
  let cursorY = PAGE_H - MARGIN_TOP;

  const curCmds = () => pages[curPageIdx];

  const startNewPage = () => {
    pages.push([]);
    curPageIdx = pages.length - 1;
    cursorY = PAGE_H - MARGIN_TOP;
  };

  const ensureSpace = (neededHeight) => {
    if (cursorY - neededHeight < MARGIN_BOTTOM && cursorY < PAGE_H - MARGIN_TOP - 10) {
      startNewPage();
    }
  };

  const defaultInline = {
    family: 'Helvetica',
    fontSize: 10,
    bold: false,
    italic: false,
    underline: false,
    strike: false,
    color: [0.08, 0.1, 0.16],
    bgColor: null
  };

  function resolveAlign(el, fallback = 'left') {
    const a = ((el.style && el.style['text-align']) || (el.attrs && el.attrs.align) || fallback).trim().toLowerCase();
    if (a === 'center' || a === 'right' || a === 'justify') return a;
    return 'left';
  }

  function renderParagraphLike(el, baseInline, ctx) {
    const tag = el.tag;
    let st = deriveChildInlineState(baseInline, el);
    let spaceBefore = 2;
    let spaceAfter = 5;
    let bottomBorderColor = null;
    let boxBg = parseCssColor((el.style && (el.style['background-color'] || el.style.background)) || (el.attrs && el.attrs.bgcolor));
    let leftAccent = null;
    let padX = boxBg ? 8 : 0;
    let padY = boxBg ? 6 : 0;

    if (tag === 'h1') {
      st.fontSize = parseFontSizePt(el.style && el.style['font-size'], 15);
      st.bold = true;
      if (!el.style || !el.style.color) st.color = [0.06, 0.09, 0.16];
      spaceBefore = 8;
      spaceAfter = 6;
    } else if (tag === 'h2') {
      st.fontSize = parseFontSizePt(el.style && el.style['font-size'], 11.5);
      st.bold = true;
      if (!el.style || !el.style.color) st.color = [0.1, 0.22, 0.45];
      bottomBorderColor = [0.76, 0.82, 0.9];
      spaceBefore = 9;
      spaceAfter = 5;
    } else if (tag === 'h3' || tag === 'h4') {
      st.fontSize = parseFontSizePt(el.style && el.style['font-size'], 10.5);
      st.bold = true;
      spaceBefore = 6;
      spaceAfter = 4;
    } else if (tag === 'blockquote') {
      if (!boxBg) boxBg = [0.94, 0.99, 0.98];
      leftAccent = [0.05, 0.58, 0.53];
      padX = 10;
      padY = 6;
      spaceBefore = 5;
      spaceAfter = 6;
    }

    const runs = collectInlineRuns(el.children || [], st);
    const hasContent = runs.some((r) => r.type === 'br' || (r.text && r.text.trim().length > 0));
    if (!hasContent && !ctx.bulletPrefix) {
      cursorY -= 6;
      return;
    }

    const xLeft = ctx.x + padX;
    const availW = Math.max(60, ctx.width - padX * 2);
    const lines = wrapRunsIntoLines(runs, availW);
    const align = resolveAlign(el, ctx.align || 'left');

    const totalLinesH = lines.reduce((acc, ln) => acc + ln.lineHeight, 0);
    const boxTotalH = totalLinesH + padY * 2;

    cursorY -= spaceBefore;
    if (boxBg) {
      ensureSpace(boxTotalH + 4);
      const boxBottom = cursorY - boxTotalH;
      curCmds().push(`${fmtRgb(boxBg)} rg`);
      curCmds().push(`${ctx.x.toFixed(2)} ${boxBottom.toFixed(2)} ${ctx.width.toFixed(2)} ${boxTotalH.toFixed(2)} re f`);
      if (leftAccent) {
        curCmds().push(`${fmtRgb(leftAccent)} rg`);
        curCmds().push(`${ctx.x.toFixed(2)} ${boxBottom.toFixed(2)} 2.60 ${boxTotalH.toFixed(2)} re f`);
      }
      cursorY -= padY;
    }

    for (let idx = 0; idx < lines.length; idx++) {
      const ln = lines[idx];
      if (!boxBg) {
        ensureSpace(ln.lineHeight + 2);
      }
      const baseline = cursorY - ln.maxFontSize * 0.88;
      if (idx === 0 && ctx.bulletPrefix) {
        const bFont = resolvePdfFontRef(st.family, true, false);
        curCmds().push(`${fmtRgb(st.color)} rg`);
        curCmds().push(
          `BT ${bFont} ${st.fontSize.toFixed(2)} Tf ${(xLeft - 14).toFixed(2)} ${baseline.toFixed(2)} Td ${encodePdfWin1250Literal(ctx.bulletPrefix)} Tj ET`
        );
      }
      drawStyledLine(curCmds(), ln, xLeft, baseline, availW, align);
      cursorY -= ln.lineHeight;
    }

    if (boxBg) {
      cursorY -= padY;
    }

    if (bottomBorderColor) {
      curCmds().push(`${fmtRgb(bottomBorderColor)} RG 0.70 w`);
      const by = cursorY + 1.5;
      curCmds().push(`${ctx.x.toFixed(2)} ${by.toFixed(2)} m ${(ctx.x + ctx.width).toFixed(2)} ${by.toFixed(2)} l S`);
      cursorY -= 3;
    }

    cursorY -= spaceAfter;
  }

  function renderTable(tableEl, baseInline, ctx) {
    const rows = extractTableRows(tableEl);
    if (rows.length === 0) return;

    const colCount = rows.reduce((mx, r) => Math.max(mx, r.length), 1);
    const pctWidths = new Array(colCount).fill(null);
    for (const r of rows) {
      for (let c = 0; c < r.length; c++) {
        if (pctWidths[c] === null) {
          const pw = parsePercentWidth(r[c]);
          if (pw && pw > 0) pctWidths[c] = pw;
        }
      }
    }

    let sumKnownPct = 0;
    let unknownCount = 0;
    for (let c = 0; c < colCount; c++) {
      if (pctWidths[c] !== null) sumKnownPct += pctWidths[c];
      else unknownCount++;
    }
    const remPct = Math.max(10, 100 - sumKnownPct);
    const colWidths = pctWidths.map((pw) => {
      const pct = pw !== null ? pw : remPct / Math.max(1, unknownCount);
      return (pct / (sumKnownPct + (unknownCount > 0 ? remPct : 0))) * ctx.width;
    });

    cursorY -= 3;
    const cellPadX = 5;
    const cellPadY = 4;

    for (const cells of rows) {
      const preparedCells = [];
      let rowHeight = 18;

      for (let c = 0; c < colCount; c++) {
        const cell = cells[c] || { tag: 'td', attrs: {}, style: {}, children: [] };
        const isHeader = cell.tag === 'th';
        const cellInline = deriveChildInlineState(
          {
            ...baseInline,
            fontSize: 9.2,
            bold: isHeader
          },
          cell
        );
        const cellBg =
          parseCssColor((cell.style && (cell.style['background-color'] || cell.style.background)) || (cell.attrs && cell.attrs.bgcolor)) ||
          (isHeader ? [0.945, 0.96, 0.976] : null);
        const w = colWidths[c];
        const innerW = Math.max(24, w - cellPadX * 2);
        const runs = collectInlineRuns(cell.children || [], cellInline);
        const lines = wrapRunsIntoLines(runs, innerW);
        const h = lines.reduce((acc, ln) => acc + ln.lineHeight, 0) + cellPadY * 2;
        if (h > rowHeight) rowHeight = h;
        preparedCells.push({
          cell,
          w,
          innerW,
          lines,
          cellBg,
          align: resolveAlign(cell, 'left')
        });
      }

      ensureSpace(rowHeight + 2);
      const rowTop = cursorY;
      const rowBottom = rowTop - rowHeight;
      let cx = ctx.x;

      for (const pc of preparedCells) {
        if (pc.cellBg) {
          curCmds().push(`${fmtRgb(pc.cellBg)} rg`);
          curCmds().push(`${cx.toFixed(2)} ${rowBottom.toFixed(2)} ${pc.w.toFixed(2)} ${rowHeight.toFixed(2)} re f`);
        }
        curCmds().push('0.62 0.68 0.76 RG 0.60 w');
        curCmds().push(`${cx.toFixed(2)} ${rowBottom.toFixed(2)} ${pc.w.toFixed(2)} ${rowHeight.toFixed(2)} re S`);

        let ly = rowTop - cellPadY;
        for (const ln of pc.lines) {
          const baseline = ly - ln.maxFontSize * 0.86;
          drawStyledLine(curCmds(), ln, cx + cellPadX, baseline, pc.innerW, pc.align);
          ly -= ln.lineHeight;
        }
        cx += pc.w;
      }

      cursorY = rowBottom;
    }

    cursorY -= 6;
  }

  function renderBlockNodes(nodes, baseInline, ctx) {
    let inlineBuffer = [];

    const flushInlineBuffer = () => {
      if (inlineBuffer.length === 0) return;
      const hasNonWs = inlineBuffer.some((n) => (n.type === 'text' ? n.text.trim().length > 0 : true));
      if (hasNonWs) {
        renderParagraphLike({ tag: 'p', attrs: {}, style: {}, children: inlineBuffer }, baseInline, ctx);
      }
      inlineBuffer = [];
    };

    for (const node of nodes) {
      if (node.type === 'text') {
        inlineBuffer.push(node);
        continue;
      }
      if (node.type !== 'element') continue;

      if (!BLOCK_TAGS.has(node.tag)) {
        inlineBuffer.push(node);
        continue;
      }

      flushInlineBuffer();
      const tag = node.tag;

      if (tag === 'hr') {
        ensureSpace(12);
        cursorY -= 4;
        curCmds().push('0.65 0.71 0.79 RG 0.75 w');
        curCmds().push(`${ctx.x.toFixed(2)} ${cursorY.toFixed(2)} m ${(ctx.x + ctx.width).toFixed(2)} ${cursorY.toFixed(2)} l S`);
        cursorY -= 7;
        continue;
      }

      if (tag === 'table') {
        renderTable(node, baseInline, ctx);
        continue;
      }

      if (tag === 'ul' || tag === 'ol') {
        const isOrdered = tag === 'ol';
        let idxCounter = 1;
        for (const li of node.children || []) {
          if (li.type !== 'element' || li.tag !== 'li') continue;
          const prefix = isOrdered ? `${idxCounter}.` : '•';
          idxCounter++;
          const liCtx = {
            ...ctx,
            x: ctx.x + 18,
            width: Math.max(80, ctx.width - 18),
            bulletPrefix: prefix
          };
          if (hasDirectBlockChildren(li)) {
            renderBlockNodes(li.children, deriveChildInlineState(baseInline, li), liCtx);
          } else {
            renderParagraphLike(li, baseInline, liCtx);
          }
        }
        cursorY -= 2;
        continue;
      }

      // Obdelava barvnega okvirja <div> (npr. modra glava ustanove z več <p> znotraj <div>)
      if ((tag === 'div' || tag === 'section' || tag === 'header' || tag === 'blockquote') && hasDirectBlockChildren(node)) {
        const divInline = deriveChildInlineState(baseInline, node);
        const divBg = parseCssColor((node.style && (node.style['background-color'] || node.style.background)) || (node.attrs && node.attrs.bgcolor));
        if (divBg) {
          // Združimo otroke z <br> v enotni barvni blok, da se ozadje nariše v enem kosu
          const mergedChildren = [];
          const blockKids = (node.children || []).filter((k) => k.type === 'element' || (k.type === 'text' && k.text.trim()));
          blockKids.forEach((k, idx) => {
            if (idx > 0) mergedChildren.push({ type: 'element', tag: 'br', attrs: {}, style: {}, children: [] });
            if (k.type === 'element') {
              const kidNode = { ...k, tag: 'span' };
              mergedChildren.push(kidNode);
            } else {
              mergedChildren.push(k);
            }
          });
          renderParagraphLike(
            {
              tag: tag === 'blockquote' ? 'blockquote' : 'div',
              attrs: node.attrs,
              style: node.style,
              children: mergedChildren
            },
            divInline,
            ctx
          );
        } else {
          const indentPt = node.style && node.style['margin-left'] ? parseFontSizePt(node.style['margin-left'], 0) : 0;
          renderBlockNodes(node.children || [], divInline, {
            ...ctx,
            x: ctx.x + indentPt,
            width: Math.max(80, ctx.width - indentPt),
            align: resolveAlign(node, ctx.align)
          });
        }
        continue;
      }

      renderParagraphLike(node, baseInline, ctx);
    }

    flushInlineBuffer();
  }

  renderBlockNodes(ast.children, defaultInline, {
    x: MARGIN_L,
    width: CONTENT_W,
    align: 'left'
  });

  // Dodaj diskretno nogo s številko strani na vsako stran (desno spodaj, da levo spodaj ostane prostor za PAdES žig)
  const totalPages = pages.length;
  const footerNote = footerMeta.footerNote || 'Izdelano v ROS Web ZIS (vgrajeni HTML urejevalnik -> PDF brez MS Word OLE)';
  for (let pIdx = 0; pIdx < totalPages; pIdx++) {
    const pCmds = pages[pIdx];
    pCmds.push('0.48 0.53 0.61 rg');
    pCmds.push(
      `BT /F1 7.8 Tf 260 28 Td ${encodePdfWin1250Literal(`${footerNote}  ·  Stran ${pIdx + 1} / ${totalPages}`)} Tj ET`
    );
  }

  return assemblePdf14FromPages(pages, PAGE_W, PAGE_H);
}

// Sestavi veljaven večstranski PDF-1.4 dokument z 12 Type1 pisavami in Win1250 kodno tabelo
function assemblePdf14FromPages(pageCommandArrays, pageW = 595, pageH = 842) {
  const FONT_NAMES = [
    'Helvetica',
    'Helvetica-Bold',
    'Helvetica-Oblique',
    'Helvetica-BoldOblique',
    'Times-Roman',
    'Times-Bold',
    'Times-Italic',
    'Times-BoldItalic',
    'Courier',
    'Courier-Bold',
    'Courier-Oblique',
    'Courier-BoldOblique'
  ];

  // Razpored objektov:
  // 1: Catalog
  // 2: Pages
  // 3: Win1250 Encoding
  // 4..15: 12 pisav (/F1 .. /F12)
  // Za vsako stran i (0..N-1):
  //   pageObjId = 16 + i*2
  //   contentObjId = 17 + i*2
  const encodingObj =
    '<< /Type /Encoding /BaseEncoding /WinAnsiEncoding /Differences [ ' +
    '128 /Euro 138 /Scaron 142 /Zcaron 149 /bullet 150 /endash 151 /emdash 154 /scaron 158 /zcaron ' +
    '198 /Cacute 200 /Ccaron 208 /Dcroat ' +
    '230 /cacute 232 /ccaron 240 /dcroat ] >>';

  const fontResEntries = FONT_NAMES.map((_, idx) => `/F${idx + 1} ${4 + idx} 0 R`).join(' ');
  const pageCount = pageCommandArrays.length;
  const kidsRefs = [];
  for (let i = 0; i < pageCount; i++) {
    kidsRefs.push(`${16 + i * 2} 0 R`);
  }

  const rawObjects = [];
  rawObjects.push(Buffer.from('1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n', 'latin1'));
  rawObjects.push(
    Buffer.from(`2 0 obj\n<< /Type /Pages /Kids [${kidsRefs.join(' ')}] /Count ${pageCount} >>\nendobj\n`, 'latin1')
  );
  rawObjects.push(Buffer.from(`3 0 obj\n${encodingObj}\nendobj\n`, 'latin1'));

  FONT_NAMES.forEach((baseFont, idx) => {
    const objId = 4 + idx;
    rawObjects.push(
      Buffer.from(
        `${objId} 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /${baseFont} /Encoding 3 0 R >>\nendobj\n`,
        'latin1'
      )
    );
  });

  for (let i = 0; i < pageCount; i++) {
    const pageObjId = 16 + i * 2;
    const contentObjId = 17 + i * 2;
    const pageDict =
      `${pageObjId} 0 obj\n` +
      `<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${pageW} ${pageH}] ` +
      `/Resources << /Font << ${fontResEntries} >> >> /Contents ${contentObjId} 0 R >>\n` +
      `endobj\n`;
    rawObjects.push(Buffer.from(pageDict, 'latin1'));

    const streamStr = pageCommandArrays[i].join('\n');
    const streamBuf = Buffer.from(streamStr, 'latin1');
    const headBuf = Buffer.from(`${contentObjId} 0 obj\n<< /Length ${streamBuf.length} >>\nstream\n`, 'latin1');
    const tailBuf = Buffer.from('\nendstream\nendobj\n', 'latin1');
    rawObjects.push(Buffer.concat([headBuf, streamBuf, tailBuf]));
  }

  const headerBuf = Buffer.from('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n', 'binary');
  const parts = [headerBuf];
  const offsets = [0];
  let cursor = headerBuf.length;

  for (const objBuf of rawObjects) {
    offsets.push(cursor);
    parts.push(objBuf);
    cursor += objBuf.length;
  }

  const xrefOffset = cursor;
  const totalObjs = offsets.length;
  let xref = `xref\n0 ${totalObjs}\n0000000000 65535 f \n`;
  for (let i = 1; i < totalObjs; i++) {
    xref += String(offsets[i]).padStart(10, '0') + ' 00000 n \n';
  }
  xref += `trailer\n<< /Size ${totalObjs} /Root 1 0 R >>\nstartxref\n${xrefOffset}\n%%EOF\n`;
  parts.push(Buffer.from(xref, 'latin1'));

  return Buffer.concat(parts);
}

function generateClinicalReportPdf(options = {}) {
  const normalized = normalizeReportParams(options);
  const customHtml = typeof options.htmlContent === 'string' && options.htmlContent.trim().length > 0
    ? replaceClinicalTokens(options.htmlContent, normalized)
    : buildClinicalReportHtml(normalized, options.templateKey || 'izvid');

  return renderRichHtmlToPdfBuffer(customHtml, {
    footerNote: 'Izdelano v ROS Web ZIS (HTML WordPad -> PDF brez MS Word OLE)'
  });
}

module.exports = {
  buildClinicalReportHtml,
  replaceClinicalTokens,
  renderRichHtmlToPdfBuffer,
  generateClinicalReportPdf
};
