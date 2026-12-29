'use strict';

const express = require('express');
const { gostService } = require('@ros/skupni');
const { queryRunner } = require('@ros/core');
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
      const bridgeAuth = zisDiagService.issueBridgeToken(req.session?.user);
      const bridgeCfg = zisDiagService.getBridgeSettings();

      const firstObr = overview.obravnave[0] || null;

      res.render('prototip/index', {
        title: 'ROS Web Zdravstvo (ZIS Prototip :4100)',
        activeTab,
        overview,
        firstObr,
        bridgeAuth,
        bridgeCfg,
        flashMsg: req.query.msg || null,
        flashErr: req.query.err || null
      });
    } catch (err) {
      return next(err);
    }
  });

  // Kratkoživi HMAC žeton X-Ros-Bridge-Token za klice brskalnik -> http://127.0.0.1:17443
  router.get('/api/bridge/token', (req, res) => {
    const info = zisDiagService.issueBridgeToken(req.session?.user);
    res.json({ ok: true, ...info });
  });

  // Preklop testne Oracle ZIS sheme ZDR1MATEJ <-> ZDR0MATEJ
  router.post('/api/db/switch-zdr', async (req, res) => {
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

  // Generiranje A4 PDF izvida iz realnih podatkov DBRECEPC.GOST + DBZDR.OBRAVNAV (brez MS Worda)
  router.post('/api/pdf/generate-izvid', async (req, res, next) => {
    try {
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
            `SELECT OBRAVNAVA_ID, GOST_ID, PRIIMEKIME, DIAGNOZA, ZDR_LEC, DAT_PREG, DAT_ZOBR, ANAMNEZA, ZAZNAMEK
             FROM OBRAVNAV WHERE OBRAVNAVA_ID = :obravnavaId`,
            { obravnavaId },
            { db: 'DBZDR', skipAudit: true }
          )
          .catch(() => null);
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

      const pdfBuf = pdfReportService.generateClinicalReportPdf({
        pacientNaziv,
        gostId: gost?.GOST_ID || gostId || obr?.GOST_ID || 1,
        zzzsStev,
        datumRojstvaEu,
        naslovPacienta,
        obravnavaId: obr?.OBRAVNAVA_ID || obravnavaId || 1,
        datumObravnaveEu,
        diagnoza,
        zdravnik,
        anamnezaInStatus,
        terapijaInMnenje
      });

      return res.json({
        ok: true,
        fileName: `Izvid_OBR_${obr?.OBRAVNAVA_ID || obravnavaId || 'TEST'}.pdf`,
        sizeBytes: pdfBuf.length,
        suggestedPassword: zzzsStev || '045178605',
        meta: {
          pacientNaziv,
          zzzsStev,
          datumRojstvaEu,
          obravnavaId: obr?.OBRAVNAVA_ID || obravnavaId || 1,
          diagnoza
        },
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
