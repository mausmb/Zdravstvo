'use strict';

const express = require('express');
const { gostService } = require('@ros/skupni');
const { queryRunner, rosBridgeService, kronologijaService } = require('@ros/core');
const zisDiagService = require('../services/zisDiagService');
const pdfReportService = require('../services/pdfReportService');

function createPrototipRoutes() {
  const router = express.Router();

  // Glavni 4-zavihčni prototipni pogled
  router.get('/', async (req, res, next) => {
    try {
      const activeTab = ['db', 'ihis2', 'iklib', 'pos'].includes(String(req.query.tab || '').toLowerCase())
        ? String(req.query.tab).toLowerCase()
        : 'db';
      const gostId = Number(req.query.gostId || 0);
      const overview = await zisDiagService.loadDualDbOverview({ gostId });

      // ZVOP-2 revizijska sled dostopa do zdravstvenih podatkov (KRONOLOGIJA, OBRAT_ID = 1919)
      if (gostId > 0 || (overview.obravnave && overview.obravnave.length > 0)) {
        const u = req.session?.user;
        await kronologijaService.logKronologija({
          osebaId: u?.osebaId || u?.id || 0,
          obratId: 1919,
          opis: `ZVOP-2 ZIS pregled: gostId=${gostId || 0}, obravnave=${overview.obravnave?.length || 0}, cakalna=${overview.cakalnaKnjiga?.length || 0}`,
          force: true
        }).catch(() => {});
      }
      const bridgeAuth = zisDiagService.issueBridgeToken(req.session?.user);
      const bridgeCfg = zisDiagService.getBridgeSettings();

      const firstObr = overview.obravnave[0] || null;
      const selGost = overview.selectedGost || null;
      const initialEditorHtml = pdfReportService.buildClinicalReportHtml(
        {
          pacientNaziv: selGost?.NAZIV || firstObr?.PRIIMEKIME || 'VZOREC JANEZ',
          gostId: selGost?.GOST_ID || firstObr?.GOST_ID || 1,
          zzzsStev: selGost?.ZZZSSTEV || '045178605',
          datumRojstvaEu: selGost?.DAT_ROJSTVA_EU || '14.05.1975',
          naslovPacienta: [selGost?.NAS_ULICA, selGost?.EXTRA].filter(Boolean).join(', ') || 'Slovenija',
          obravnavaId: firstObr?.OBRAVNAVA_ID || 1001,
          datumObravnaveEu: firstObr?.DAT_PREG_EU || zisDiagService.formatEuDate(new Date()),
          datumPrihodaEu: firstObr?.DAT_ZOBR_EU || firstObr?.DAT_PREG_EU || zisDiagService.formatEuDate(new Date()),
          datumOdhodaEu: firstObr?.DAT_KOBR_EU || firstObr?.DAT_PREG_EU || zisDiagService.formatEuDate(new Date()),
          diagnoza: firstObr?.DIAGNOZA || 'M54.5 Bolečina v križu',
          anamnezaInStatus:
            [firstObr?.ANAMNEZA, firstObr?.ZAZNAMEK].filter(Boolean).join('\n') ||
            'Pacient prihaja na kontrolni pregled. Klinični status ugoden, šumniki ČŠŽčšž preverjeni.',
          zdravnik: req.session?.user?.naziv || req.session?.user?.name || 'dr. med. Specialist ZIS'
        },
        'izvid'
      );

      res.render('prototip/index', {
        title: 'ROS Web Zdravstvo (ZIS Prototip :4100)',
        activeTab,
        overview,
        firstObr,
        initialEditorHtml,
        bridgeAuth,
        bridgeCfg,
        flashMsg: req.query.msg || null,
        flashErr: req.query.err || null
      });
    } catch (err) {
      return next(err);
    }
  });

  // Skupne RosBridge rute (/api/bridge/token, /api/bridge/config) iz @ros/core
  router.use('/api/bridge', rosBridgeService.createRosBridgeRoutes());

  // Preklop testne Oracle ZIS sheme — samo za administratorje (XXL) in izklopljeno v produkciji
  router.post('/api/db/switch-zdr', async (req, res) => {
    const u = req.session?.user;
    if (!u || (!u.isAdmin && !u.isXXL)) {
      return res.status(403).json({ ok: false, error: 'Preklop sheme DBZDR je dovoljen samo administratorjem (XXL).' });
    }
    if (process.env.NODE_ENV === 'production') {
      return res.status(403).json({ ok: false, error: 'Preklop testnih shem DBZDR je v produkciji onemogočen.' });
    }
    try {
      const schema = String(req.body?.schema || '').trim().toUpperCase();
      const pools = await zisDiagService.switchOracleZdrPreset(schema);
      if (req.headers.accept && req.headers.accept.includes('application/json')) {
        return res.json({ ok: true, schema, pools });
      }
      return res.redirect(`/?tab=db&msg=${encodeURIComponent('Preklopljena ZIS baza DBZDR na shemo ' + schema)}`);
    } catch (err) {
      if (req.headers.accept && req.headers.accept.includes('application/json')) {
        return res.status(400).json({ ok: false, error: err.message });
      }
      return res.redirect(`/?tab=db&err=${encodeURIComponent(err.message)}`);
    }
  });

  async function resolveClinicalReportParams(req) {
    const b = req.body || {};
    const gostId = Number(b.gostId || 0);
    const obravnavaId = Number(b.obravnavaId || 0);

    let gost = null;
    if (gostId > 0) {
      gost = await gostService.getGostById(gostId, { db: 'DBRECEPC' }).catch(() => null);
    }

    let obr = null;
    if (obravnavaId > 0) {
      obr = await queryRunner
        .queryOne(
          `SELECT OBRAVNAVA_ID, GOST_ID, PRIIMEKIME, DIAGNOZA, ZDR_LEC, DAT_PREG, DAT_ZOBR, DAT_KOBR, ANAMNEZA, ZAZNAMEK
           FROM OBRAVNAV WHERE OBRAVNAVA_ID = :obravnavaId`,
          { obravnavaId },
          { db: 'DBZDR', skipAudit: true }
        )
        .catch(() => null);
    }

    // Če je bil prek F2 izbran drug pacient (gostId), ki se ne ujema s staro obravnavaId, poiščemo zadnjo obravnavo tega pacienta
    if (gostId > 0 && obr && obr.GOST_ID && Number(obr.GOST_ID) !== gostId) {
      obr = null;
    }
    if (gostId > 0 && !obr) {
      const rows = await queryRunner
        .query(
          `SELECT OBRAVNAVA_ID, GOST_ID, PRIIMEKIME, DIAGNOZA, ZDR_LEC, DAT_PREG, DAT_ZOBR, DAT_KOBR, ANAMNEZA, ZAZNAMEK
           FROM OBRAVNAV WHERE GOST_ID = :gostId ORDER BY OBRAVNAVA_ID DESC`,
          { gostId },
          { db: 'DBZDR', skipAudit: true }
        )
        .catch(() => []);
      obr = rows && rows.length > 0 ? rows[0] : null;
    }

    if (!gost && obr?.GOST_ID) {
      gost = await gostService.getGostById(obr.GOST_ID, { db: 'DBRECEPC' }).catch(() => null);
    }

    const pacientNaziv = String(b.pacientNaziv || gost?.NAZIV || obr?.PRIIMEKIME || 'VZOREC JANEZ').trim();
    const zzzsStev = String(b.zzzsStev || gost?.ZZZSSTEV || '045178605').trim();
    const datumRojstvaEu = String(b.datumRojstvaEu || gost?.DAT_ROJSTVA_EU || '14.05.1975').trim();
    const naslovPacienta = String(
      b.naslovPacienta || [gost?.NAS_ULICA, gost?.EXTRA].filter(Boolean).join(', ') || 'Slovenija'
    ).trim();
    const datumObravnaveEu = String(
      b.datumObravnaveEu || zisDiagService.formatEuDate(obr?.DAT_PREG || obr?.DAT_ZOBR) || zisDiagService.formatEuDate(new Date())
    ).trim();
    const datumPrihodaEu = String(
      b.datumPrihodaEu || zisDiagService.formatEuDate(obr?.DAT_ZOBR) || datumObravnaveEu
    ).trim();
    const datumOdhodaEu = String(
      b.datumOdhodaEu || zisDiagService.formatEuDate(obr?.DAT_KOBR) || datumObravnaveEu
    ).trim();
    const diagnoza = String(b.diagnoza || obr?.DIAGNOZA || 'M54.5 Bolečina v križu').trim();
    const anamnezaInStatus = String(
      b.anamnezaInStatus ||
        [obr?.ANAMNEZA, obr?.ZAZNAMEK].filter(Boolean).join('\n') ||
        'Klinični pregled opravljen v ambulanti ZIS. Stanje stabilno, šumniki ČŠŽčšž preverjeni.'
    ).trim();
    const terapijaInMnenje = String(
      b.terapijaInMnenje ||
        'Nadaljevanje fizikalne in balneoterapije po programu. Izvid pripravljen za PAdES digitalni podpis in šifriranje z geslom.'
    ).trim();
    const zdravnik = String(
      b.zdravnik || req.session?.user?.naziv || req.session?.user?.name || 'dr. med. Specialist ZIS'
    ).trim();

    return {
      pacientNaziv,
      gostId: gost?.GOST_ID || gostId || obr?.GOST_ID || 1,
      zzzsStev,
      datumRojstvaEu,
      naslovPacienta,
      obravnavaId: obr?.OBRAVNAVA_ID || obravnavaId || 1,
      datumObravnaveEu,
      datumPrihodaEu,
      datumOdhodaEu,
      diagnoza,
      zdravnik,
      anamnezaInStatus,
      terapijaInMnenje,
      templateKey: String(b.templateKey || 'izvid').trim().toLowerCase(),
      htmlContent: typeof b.htmlContent === 'string' ? b.htmlContent : ''
    };
  }

  // Priprava / osvežitev HTML vsebine iz klinične šablone (izvid / odpustnica / podaljsanje ali spajanje #01..#08)
  router.post('/api/pdf/build-html', async (req, res, next) => {
    try {
      const resolved = await resolveClinicalReportParams(req);
      const html =
        resolved.htmlContent && resolved.htmlContent.trim()
          ? pdfReportService.replaceClinicalTokens(resolved.htmlContent, resolved)
          : pdfReportService.buildClinicalReportHtml(resolved, resolved.templateKey);

      return res.json({
        ok: true,
        templateKey: resolved.templateKey,
        html,
        meta: {
          pacientNaziv: resolved.pacientNaziv,
          zzzsStev: resolved.zzzsStev,
          datumRojstvaEu: resolved.datumRojstvaEu,
          obravnavaId: resolved.obravnavaId,
          diagnoza: resolved.diagnoza
        }
      });
    } catch (err) {
      return next(err);
    }
  });

  // Generiranje A4 PDF izvida iz ročno urejenega HTML-ja (WordPad) ali iz podatkov DBRECEPC.GOST + DBZDR.OBRAVNAV
  router.post('/api/pdf/generate-izvid', async (req, res, next) => {
    try {
      const resolved = await resolveClinicalReportParams(req);
      const usedCustomHtml = Boolean(resolved.htmlContent && resolved.htmlContent.trim());
      const effectiveHtml = usedCustomHtml
        ? pdfReportService.replaceClinicalTokens(resolved.htmlContent, resolved)
        : pdfReportService.buildClinicalReportHtml(resolved, resolved.templateKey);

      const pdfBuf = pdfReportService.generateClinicalReportPdf({
        ...resolved,
        htmlContent: effectiveHtml
      });

      // ZVOP-2 revizijska sled izvoza/generiranja kliničnega izvida (PDF)
      const u = req.session?.user;
      await kronologijaService.logKronologija({
        osebaId: u?.osebaId || u?.id || 0,
        obratId: 1919,
        opis: `ZVOP-2 ZIS izvid PDF: obravnavaId=${resolved.obravnavaId || 0}, gostId=${req.body?.gostId || 0}`,
        force: true
      }).catch(() => {});

      return res.json({
        ok: true,
        fileName: `Izvid_OBR_${resolved.obravnavaId || 'TEST'}.pdf`,
        sizeBytes: pdfBuf.length,
        usedCustomHtml,
        suggestedPassword: resolved.zzzsStev || '045178605',
        meta: {
          pacientNaziv: resolved.pacientNaziv,
          zzzsStev: resolved.zzzsStev,
          datumRojstvaEu: resolved.datumRojstvaEu,
          obravnavaId: resolved.obravnavaId,
          diagnoza: resolved.diagnoza
        },
        html: effectiveHtml,
        pdfBase64: pdfBuf.toString('base64')
      });
    } catch (err) {
      return next(err);
    }
  });

  return router;
}

module.exports = {
  createPrototipRoutes
};
