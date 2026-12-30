'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const path = require('path');

if (!process.env.NLS_LANG) {
  process.env.NLS_LANG = 'SLOVENIAN_SLOVENIA.EE8MSWIN1250';
}

const core = require('@ros/core');
const skupni = require('@ros/skupni');
const uiAssets = require('@ros/ui-assets');
const { initZdravstvoConfig } = require('../src/config/bootConfig');
const zisDiagService = require('../src/services/zisDiagService');
const pdfReportService = require('../src/services/pdfReportService');
const { createApp } = require('../src/app');

initZdravstvoConfig();

test('T1-Unit: PDF generator izdela veljaven A4 PDF/1.4 z Win1250 šumniki ČŠŽčšž brez MS Worda', () => {
  const pdfBuf = pdfReportService.generateClinicalReportPdf({
    pacientNaziv: 'ČEŠNJA ŠPELA ŽIŽEK',
    gostId: 4412,
    zzzsStev: '045178605',
    diagnoza: 'M54.5 Bolečina v križu — ČŠŽčšž'
  });
  assert.ok(Buffer.isBuffer(pdfBuf));
  assert.ok(pdfBuf.length > 900);
  const head = pdfBuf.subarray(0, 8).toString('ascii');
  assert.equal(head, '%PDF-1.4');
  const fullLatin = pdfBuf.toString('latin1');
  assert.ok(fullLatin.includes('/Ccaron'));
  assert.ok(fullLatin.includes('/Scaron'));
  assert.ok(fullLatin.includes('/Zcaron'));
  assert.ok(fullLatin.includes('%%EOF'));
});

test('T1b-Unit: WordPad Rich-HTML -> PDF izriše ročno urejen HTML (krepko, ležeče, podčrtano, barve, tabele, seznami, #01..#08 in šumniki)', () => {
  const customHtml = [
    '<h1>ROČNO UREJEN ZDRAVNIŠKI IZVID — ČŠŽčšž</h1>',
    '<p>Pacient: <b>#01</b> (roj. <i>#02</i>, <u>#04</u>)</p>',
    '<p style="text-align: center;"><span style="color: #b91c1c; background-color: #fef08a; font-size: 14pt; font-family: Times New Roman;">POUDARJENO OPOZORILO: Alergija na penicilin!</span></p>',
    '<ul><li>Prva točka statusa s <s>prečrtanim</s> besedilom</li><li>Druga točka: gibljivost izboljšana</li></ul>',
    '<table style="width:100%;"><thead><tr><th>Terapija</th><th>Število</th></tr></thead><tbody><tr><td>Kinezioterapija</td><td>10x</td></tr></tbody></table>',
    '<blockquote>Zaključno priporočilo zdravnika specialista.</blockquote>',
    '<hr>'
  ].join('\n');

  const pdfBuf = pdfReportService.generateClinicalReportPdf({
    pacientNaziv: 'ŽAGAR ŠTEFAN ČRT',
    datumRojstvaEu: '02.03.1968',
    zzzsStev: '045178605',
    htmlContent: customHtml
  });

  assert.ok(Buffer.isBuffer(pdfBuf));
  assert.equal(pdfBuf.subarray(0, 8).toString('ascii'), '%PDF-1.4');
  const latin = pdfBuf.toString('latin1');
  assert.ok(latin.includes('/Helvetica-Bold'));
  assert.ok(latin.includes('/Times-Roman'));
  assert.ok(latin.includes('Alergija'));
  assert.ok(latin.includes('Kinezioterapija'));
  assert.ok(latin.includes('02.03.1968'));

  // Preveri tudi preostali 2 šabloni (odpustnica in podaljsanje)
  const odpHtml = pdfReportService.buildClinicalReportHtml({ pacientNaziv: 'TEST ODPUST' }, 'odpustnica');
  assert.ok(odpHtml.includes('ODPUSTNICA'));
  const odpPdf = pdfReportService.generateClinicalReportPdf({ htmlContent: odpHtml });
  assert.equal(odpPdf.subarray(0, 8).toString('ascii'), '%PDF-1.4');
});

test('T2-Unit: UI standardi (SKILLS.md & UI_STANDARDI.md) — gumbi levo zgoraj, data-grid-filter, data-ros-date, F2 modal, brez alert/type=date', () => {
  const viewsDir = path.join(__dirname, '..', 'views');
  const prototipEjs = fs.readFileSync(path.join(viewsDir, 'prototip', 'index.ejs'), 'utf8');
  const setupEjs = fs.readFileSync(path.join(viewsDir, 'setup', 'index.ejs'), 'utf8');
  const mainEjs = fs.readFileSync(path.join(viewsDir, 'layouts', 'main.ejs'), 'utf8');
  const appJs = fs.readFileSync(path.join(__dirname, '..', 'src', 'app.js'), 'utf8');

  // 1. Prepoved nativnih <input type="date"> in brskalniških alert(/confirm(/prompt(
  for (const [name, content] of [['prototip/index.ejs', prototipEjs], ['setup/index.ejs', setupEjs], ['layouts/main.ejs', mainEjs]]) {
    assert.ok(!/type=["']date["']/i.test(content), `${name} ne sme vsebovati <input type="date">`);
    assert.ok(!/type=["']datetime-local["']/i.test(content), `${name} ne sme vsebovati <input type="datetime-local">`);
    assert.ok(!/\b(window\.)?(alert|confirm|prompt)\s*\(/.test(content), `${name} ne sme klicati alert/confirm/prompt`);
  }

  // 2. Obvezni atributi: justify-start, data-grid-filter="true", data-ros-date="true", data-dirty-guard="true", rosOpenF2Lookup
  assert.ok(prototipEjs.includes('justify-start'));
  assert.ok(prototipEjs.includes('data-grid-filter="true"'));
  assert.ok(prototipEjs.includes('data-ros-date="true"'));
  assert.ok(prototipEjs.includes('data-dirty-guard="true"'));
  assert.ok(prototipEjs.includes('rosOpenF2Lookup'));
  assert.ok(mainEjs.includes('partials/uiDialogs'));
  assert.ok(mainEjs.includes('partials/sharedF2LookupModal'));
  assert.ok(mainEjs.includes('/vendor/ros-dirty-guard.js'));
  assert.ok(mainEjs.includes('/vendor/ros-html-editor.js'));
  assert.ok(prototipEjs.includes('zis-html-editor-mount'));
  assert.ok(uiAssets.ROS_HTML_EDITOR_JS && fs.existsSync(uiAssets.ROS_HTML_EDITOR_JS));
  const editorJs = fs.readFileSync(uiAssets.ROS_HTML_EDITOR_JS, 'utf8');
  assert.ok(!/\b(window\.)?(alert|confirm|prompt)\s*\(/.test(editorJs), 'ros-html-editor.js ne sme klicati alert/confirm/prompt');

  // 3. Stroga varnostna pavza pisanja v PRIORITETE_PROJEKTOV
  assert.ok(appJs.includes('allowMenuSync: false'));
  assert.ok(!appJs.includes('bootstrapAppPrivileges'));
});

test('T3-Unit: Delphi izvorne datoteke v RosZisBridge so v Windows-1250 brez UTF-8 BOM', () => {
  const bridgeDir = path.join(__dirname, '..', 'RosZisBridge');
  const files = fs.readdirSync(bridgeDir).filter((f) => /\.(pas|dfm|dpr)$/i.test(f));
  assert.ok(files.length >= 8);
  for (const f of files) {
    const raw = fs.readFileSync(path.join(bridgeDir, f));
    const hasUtf8Bom = raw.length >= 3 && raw[0] === 0xef && raw[1] === 0xbb && raw[2] === 0xbf;
    assert.equal(hasUtf8Bom, false, `${f} ne sme imeti UTF-8 BOM!`);
  }
});

test('T4-Live-Bridge: RosZisBridge.exe (127.0.0.1:17443) — 401 brez žetona, PNA CORS, IHIS2, IKLib PDF+Geslo, Payten TCP :18250 in Worldline timapi.dll', async () => {
  const bridgeAuth = zisDiagService.issueBridgeToken({ osebaId: 1, username: 'e2e_test' });
  const baseUrl = bridgeAuth.bridgeUrl;
  const authHeaders = {
    'Content-Type': 'application/json',
    Origin: 'http://localhost:4100',
    'X-Ros-Bridge-Token': bridgeAuth.token
  };

  // 1. Javni /health
  const rHealth = await fetch(`${baseUrl}/health`);
  assert.equal(rHealth.status, 200);
  const hJson = await rHealth.json();
  assert.equal(hJson.ok, true);
  assert.equal(hJson.port, 17443);

  // 2. Zavrnitev klica brez X-Ros-Bridge-Token (401)
  const rUnauth = await fetch(`${baseUrl}/api/status`, { headers: { Origin: 'http://localhost:4100' } });
  assert.equal(rUnauth.status, 401);
  assert.equal(rUnauth.headers.get('access-control-allow-private-network'), 'true');
  assert.equal(rUnauth.headers.get('access-control-allow-origin'), 'http://localhost:4100');

  // 3. Uspešen PNA CORS klic z veljavnim X-Ros-Bridge-Token (200)
  const rStatus = await fetch(`${baseUrl}/api/status`, { headers: authHeaders });
  assert.equal(rStatus.status, 200);
  const st = await rStatus.json();
  assert.equal(st.ok, true);
  assert.equal(st.ihis2.dllLoaded, true);
  assert.equal(st.iklib.ikLibLoaded, true);
  assert.equal(st.iklib.ikLibVersion, '3.4.4.0');
  assert.equal(st.payten.simulatorActive, true);
  assert.equal(st.worldline.capiVerified, true);

  // 4. IHIS2.dll: VerifySystem, ListCertificates, SignXML (sim) in ReadKZZ (sim)
  const rIhisVer = await fetch(`${baseUrl}/api/ihis/verify-system`, {
    method: 'POST',
    headers: authHeaders,
    body: JSON.stringify({ verifyType: 1 })
  });
  const ihisVer = await rIhisVer.json();
  assert.equal(ihisVer.ok, true);
  assert.equal(ihisVer.dllCalled, true);

  const rSignXml = await fetch(`${baseUrl}/api/ihis/sign-xml`, {
    method: 'POST',
    headers: authHeaders,
    body: JSON.stringify({ tagName: 'ONL', certificateName: 'Ros ZdravnikSpecialist', simulate: true })
  });
  const signXml = await rSignXml.json();
  assert.equal(signXml.ok, true);
  assert.ok(signXml.signedXml.includes('<Signature'));

  // 5. IKLib.dll (in-proc CLR brez RegAsm): vsi 3 načini PDF iz ročno urejenega WordPad Rich-HTML (sign, encrypt, sign_and_encrypt) + kriptografska verifikacija
  const basePdfB64 = pdfReportService
    .generateClinicalReportPdf({
      pacientNaziv: 'ČEŠNJA ŠPELA ŽIŽEK',
      zzzsStev: '045178605',
      diagnoza: 'M54.5 Bolečina v križu',
      htmlContent:
        '<h1>IZVID IZ WORDPAD HTML UREJEVALNIKA</h1>' +
        '<p>Pacientka: <b>ČEŠNJA ŠPELA ŽIŽEK</b>, <u>ZZZS: 045178605</u></p>' +
        '<table><tr><th>Postopek</th><th>Status</th></tr><tr><td>Balneoterapija</td><td><i>Opravljeno</i></td></tr></table>'
    })
    .toString('base64');

  // 5a) Samo PAdES podpis
  const rSignOnly = await fetch(`${baseUrl}/api/iklib/sign-pdf`, {
    method: 'POST',
    headers: authHeaders,
    body: JSON.stringify({ mode: 'sign', pdfBase64: basePdfB64 })
  });
  const jSignOnly = await rSignOnly.json();
  assert.equal(jSignOnly.ok, true);
  assert.equal(jSignOnly.verification.isEncrypted, false);
  assert.equal(jSignOnly.verification.signatureCount, 1);
  assert.equal(jSignOnly.verification.allSignaturesValid, true);

  // 5b) Samo zaščita z geslom
  const rEncOnly = await fetch(`${baseUrl}/api/iklib/sign-pdf`, {
    method: 'POST',
    headers: authHeaders,
    body: JSON.stringify({ mode: 'encrypt', userPassword: '045178605', pdfBase64: basePdfB64 })
  });
  const jEncOnly = await rEncOnly.json();
  assert.equal(jEncOnly.ok, true);
  assert.equal(jEncOnly.verification.isEncrypted, true);
  assert.equal(jEncOnly.verification.signatureCount, 0);

  // 5c) PAdES podpis + zaščita PDF z geslom (Single-Pass)
  const rBoth = await fetch(`${baseUrl}/api/iklib/sign-pdf`, {
    method: 'POST',
    headers: authHeaders,
    body: JSON.stringify({ mode: 'sign_and_encrypt', userPassword: '045178605', pdfBase64: basePdfB64 })
  });
  const jBoth = await rBoth.json();
  assert.equal(jBoth.ok, true);
  assert.equal(jBoth.verification.isEncrypted, true);
  assert.equal(jBoth.verification.openedWithPassword, true);
  assert.equal(jBoth.verification.signatureCount, 1);
  assert.equal(jBoth.verification.allSignaturesValid, true);

  // 6. Payten ECR250a TCP/IP Loopback (:18250): polni binarni STX/ETX/LRC/ACK Nakup + Storno
  const rPaySale = await fetch(`${baseUrl}/api/pos/payten/transaction`, {
    method: 'POST',
    headers: authHeaders,
    body: JSON.stringify({ useSimulator: true, transType: '1', amount: '48.90', reference: '000512' })
  });
  const paySale = await rPaySale.json();
  assert.equal(paySale.ok, true);
  assert.equal(paySale.success, true);
  assert.equal(paySale.responseCode, '01');
  assert.equal(paySale.outputAmount, '48.90');
  assert.ok(paySale.rrn && paySale.rrn.length >= 10);
  assert.ok(paySale.slipText.includes('ODOBRENO'));

  const rPayVoid = await fetch(`${baseUrl}/api/pos/payten/transaction`, {
    method: 'POST',
    headers: authHeaders,
    body: JSON.stringify({ useSimulator: true, transType: '10', amount: '48.90', reference: '000512', rrn: paySale.rrn })
  });
  const payVoid = await rPayVoid.json();
  assert.equal(payVoid.success, true);
  assert.ok(payVoid.slipText.includes('STORNO'));

  // 7. Worldline TIM API (timapi.dll): čisti timeout ob nedosegljivem IP-ju brez blokade + simuliran nakup
  const t0 = Date.now();
  const rWlTimeout = await fetch(`${baseUrl}/api/pos/worldline/transaction`, {
    method: 'POST',
    headers: authHeaders,
    body: JSON.stringify({ useSimulator: false, host: '127.0.0.1', port: 59998, connectTimeoutMs: 400, action: 'state' })
  });
  const wlTimeout = await rWlTimeout.json();
  const elapsed = Date.now() - t0;
  assert.equal(wlTimeout.ok, true);
  assert.equal(wlTimeout.capiVerified, true);
  assert.equal(wlTimeout.success, false);
  assert.ok(elapsed < 4000, `Worldline timeout mora biti hiter (<4s), trajal je ${elapsed} ms`);

  const rWlSim = await fetch(`${baseUrl}/api/pos/worldline/transaction`, {
    method: 'POST',
    headers: authHeaders,
    body: JSON.stringify({ useSimulator: true, action: 'purchase', amount: '64.00', invoiceNum: 'ZIS-2026-01' })
  });
  const wlSim = await rWlSim.json();
  assert.equal(wlSim.success, true);
  assert.equal(wlSim.amount, '64.00');
  assert.ok(wlSim.merchantReceipt.includes('WORLDLINE'));
});

test('T5-Live-DualDB: Oracle ROS (DBRECEPC=RCPS + DBZDR=ZDR1MATEJ/ZDR0MATEJ) — EE8MSWIN1250 šumniki, GOST F2 in ZIS tabele', async () => {
  if (!core.localConfig.isConfigured()) {
    return;
  }
  await core.dbManager.initPools(true);
  try {
    const overview1 = await zisDiagService.loadDualDbOverview({});
    assert.equal(overview1.errors.length, 0, `DB napake: ${overview1.errors.join(' | ')}`);
    assert.equal(overview1.sumnikiRecepc.exactMatch, true);
    assert.equal(overview1.sumnikiZdr.exactMatch, true);
    assert.ok(overview1.counts.gost > 0);
    assert.ok(overview1.counts.obravnav > 4000);
    assert.ok(overview1.counts.cakalnaKnjiga > 400);
    assert.ok(overview1.obravnave.length > 0);

    // Preizkus skupnega @ros/skupni gostService F2 iskanja
    const gosti = await skupni.gostService.searchGosti({ q: '', limit: 10, db: 'DBRECEPC' });
    assert.ok(gosti.length > 0);
    assert.ok(gosti[0].GOST_ID > 0);

    // Preizkus preklopa ZDR0MATEJ -> ZDR1MATEJ
    await zisDiagService.switchOracleZdrPreset('ZDR0MATEJ');
    const overview0 = await zisDiagService.loadDualDbOverview({});
    assert.equal(overview0.activeZdrUser, 'ZDR0MATEJ');
    assert.ok(overview0.counts.obravnav > 4000);

    // Vrni nazaj na privzeto ZDR1MATEJ
    await zisDiagService.switchOracleZdrPreset('ZDR1MATEJ');
    const overviewBack = await zisDiagService.loadDualDbOverview({});
    assert.equal(overviewBack.activeZdrUser, 'ZDR1MATEJ');
    assert.ok(overviewBack.counts.obravnav > 5000);

    // Preizkus Express HTTP strežnika (/health in /api/ready)
    core.readinessService.markReady('E2E OK');
    const app = createApp({ skipConfigInit: true });
    const srv = await new Promise((resolve) => {
      const s = app.listen(0, '127.0.0.1', () => resolve(s));
    });
    try {
      const port = srv.address().port;
      const rh = await fetch(`http://127.0.0.1:${port}/health`);
      assert.equal(rh.status, 200);
      const hj = await rh.json();
      assert.equal(hj.dbReady, true);
      assert.equal(hj.allowMenuSync, false);
    } finally {
      await new Promise((resolve) => srv.close(resolve));
    }
  } finally {
    await core.dbManager.closePools();
  }
});
