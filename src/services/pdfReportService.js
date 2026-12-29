'use strict';

// Deterministični generator A4 PDF izvida z Win1250 slovenskimi šumniki (Č, Š, Ž, Ć, Đ)
// brez odvisnosti od MS Word OLE ali zunanjih binarnih programov.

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
  'đ': 0xF0
};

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

function wrapLines(text, maxChars = 84) {
  const rawLines = String(text || '').replace(/\r\n/g, '\n').split('\n');
  const out = [];
  for (const rl of rawLines) {
    const trimmed = rl.trim();
    if (!trimmed) {
      out.push('');
      continue;
    }
    const words = trimmed.split(/\s+/);
    let cur = '';
    for (const w of words) {
      if (!cur) {
        cur = w;
      } else if (cur.length + 1 + w.length <= maxChars) {
        cur += ' ' + w;
      } else {
        out.push(cur);
        cur = w;
      }
    }
    if (cur) out.push(cur);
  }
  return out;
}

function generateClinicalReportPdf({
  ustanova = 'ZDRAVSTVENI INFORMACIJSKI SISTEM — ROS Web ZIS (Prototip)',
  naslovDokumenta = 'SPECIALISTIČNI ZDRAVNIŠKI IZVID',
  pacientNaziv = 'VZOREC JANEZ',
  gostId = 1,
  zzzsStev = '045178605',
  datumRojstvaEu = '14.05.1975',
  naslovPacienta = 'Ljubljana',
  obravnavaId = 1001,
  datumObravnaveEu = '29.12.2026',
  diagnoza = 'M54.5 Bolečina v križu (lumbalgija)',
  zdravnik = 'dr. med. Specialist ZIS',
  anamnezaInStatus = 'Pacient prihaja na kontrolni fiziatrični pregled. Gibljivost hrbtenice izboljšana, nevrološki izvid brez izpadov. Priporočamo nadaljevanje balneoterapije in vaj za stabilizacijo trupa.',
  terapijaInMnenje = 'Nadaljevanje rehabilitacije po programu ZZZS, kontrola po zaključku terapij. Dokument pripravljen za PAdES digitalni podpis in varno pošiljanje.'
} = {}) {
  const cmds = [];

  // Zgornja modra glava ustanove
  cmds.push('0.10 0.22 0.45 rg');
  cmds.push('36 778 523 40 re f');
  cmds.push('1 1 1 rg');
  cmds.push('BT /F2 12 Tf 48 801 Td ' + encodePdfWin1250Literal(ustanova) + ' Tj ET');
  cmds.push('BT /F1 9 Tf 48 786 Td ' + encodePdfWin1250Literal('Izpis iz baze DBZDR / DBRECEPC (kodna tabela EE8MSWIN1250 — ČŠŽčšž)') + ' Tj ET');

  // Naslov izvida
  cmds.push('0.08 0.10 0.16 rg');
  cmds.push('BT /F2 15 Tf 36 750 Td ' + encodePdfWin1250Literal(naslovDokumenta) + ' Tj ET');

  // Okvir s podatki pacienta in obravnave
  cmds.push('0.95 0.97 0.99 rg');
  cmds.push('36 654 523 82 re f');
  cmds.push('0.75 0.82 0.90 RG 0.8 w');
  cmds.push('36 654 523 82 re S');

  cmds.push('0.08 0.10 0.16 rg');
  cmds.push('BT /F2 10 Tf 46 720 Td ' + encodePdfWin1250Literal(`Pacient: ${pacientNaziv}  (GOST_ID: ${gostId})`) + ' Tj ET');
  cmds.push('BT /F1 9.5 Tf 46 704 Td ' + encodePdfWin1250Literal(`ZZZS številka: ${zzzsStev || '-'}    Datum rojstva: ${datumRojstvaEu || '-'}`) + ' Tj ET');
  cmds.push('BT /F1 9.5 Tf 46 688 Td ' + encodePdfWin1250Literal(`Naslov: ${naslovPacienta || '-'}`) + ' Tj ET');
  cmds.push('BT /F2 9.5 Tf 46 668 Td ' + encodePdfWin1250Literal(`Št. obravnave (OBRAVNAVA_ID): ${obravnavaId}    Datum: ${datumObravnaveEu}    Diagnoza: ${diagnoza || '-'}`) + ' Tj ET');

  let y = 626;
  const writeSection = (heading, bodyText) => {
    cmds.push('0.10 0.22 0.45 rg');
    cmds.push(`BT /F2 10.5 Tf 36 ${y} Td ${encodePdfWin1250Literal(heading)} Tj ET`);
    y -= 6;
    cmds.push('0.75 0.82 0.90 RG 0.6 w');
    cmds.push(`36 ${y} m 559 ${y} l S`);
    y -= 15;
    cmds.push('0.10 0.12 0.18 rg');
    const lines = wrapLines(bodyText, 86);
    for (const ln of lines) {
      if (y < 140) break;
      if (ln) {
        cmds.push(`BT /F1 9.5 Tf 36 ${y} Td ${encodePdfWin1250Literal(ln)} Tj ET`);
      }
      y -= 14;
    }
    y -= 10;
  };

  writeSection('1. Klinična diagnoza (MKB-10)', diagnoza || 'Brez navedene diagnoze');
  writeSection('2. Anamneza, klinični status in potek obravnave', anamnezaInStatus);
  writeSection('3. Terapija, zaključno mnenje in navodila', terapijaInMnenje);

  // Podpis zdravnika + prostor za PAdES žig (spodaj levo 36,36 -> 290,96)
  cmds.push('0.30 0.35 0.42 rg');
  cmds.push(`BT /F1 8.5 Tf 320 78 Td ${encodePdfWin1250Literal('Odgovorni zdravnik / avtor izvida:')} Tj ET`);
  cmds.push('0.08 0.10 0.16 rg');
  cmds.push(`BT /F2 10 Tf 320 62 Td ${encodePdfWin1250Literal(zdravnik)} Tj ET`);
  cmds.push('0.45 0.50 0.58 rg');
  cmds.push(`BT /F1 8 Tf 320 46 Td ${encodePdfWin1250Literal('Izdelano v ROS Web ZIS brez MS Word OLE')} Tj ET`);

  const contentStream = cmds.join('\n');
  const contentBuf = Buffer.from(contentStream, 'latin1');

  // Win1250 Differences za Type1 Helvetica / Helvetica-Bold
  const encodingObj =
    '<< /Type /Encoding /BaseEncoding /WinAnsiEncoding /Differences [ ' +
    '138 /Scaron 142 /Zcaron 154 /scaron 158 /zcaron ' +
    '198 /Cacute 200 /Ccaron 208 /Dcroat ' +
    '230 /cacute 232 /ccaron 240 /dcroat ] >>';

  const objects = [
    '1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n',
    '2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n',
    '3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 4 0 R /F2 5 0 R >> >> /Contents 7 0 R >>\nendobj\n',
    '4 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding 6 0 R >>\nendobj\n',
    '5 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding 6 0 R >>\nendobj\n',
    `6 0 obj\n${encodingObj}\nendobj\n`
  ];

  const headerBuf = Buffer.from('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n', 'binary');
  const parts = [headerBuf];
  const offsets = [0];
  let cursor = headerBuf.length;

  for (const objStr of objects) {
    offsets.push(cursor);
    const b = Buffer.from(objStr, 'latin1');
    parts.push(b);
    cursor += b.length;
  }

  // Object 7: Content stream
  offsets.push(cursor);
  const obj7Head = Buffer.from(`7 0 obj\n<< /Length ${contentBuf.length} >>\nstream\n`, 'latin1');
  const obj7Tail = Buffer.from('\nendstream\nendobj\n', 'latin1');
  parts.push(obj7Head, contentBuf, obj7Tail);
  cursor += obj7Head.length + contentBuf.length + obj7Tail.length;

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

module.exports = {
  generateClinicalReportPdf
};
