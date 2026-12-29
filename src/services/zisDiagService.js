'use strict';

const crypto = require('crypto');
const { localConfig, dbManager, queryRunner } = require('@ros/core');
const { gostService } = require('@ros/skupni');

function formatEuDate(val) {
  return gostService.formatEuDate(val);
}

function getBridgeSettings() {
  const cfg = localConfig.loadConfig();
  const b = cfg.bridge || {};
  return {
    url: String(b.url || 'http://127.0.0.1:17443').replace(/\/+$/, ''),
    sharedSecret: String(b.sharedSecret || 'RosZisBridge_Dev_HMAC_Secret_2026!'),
    tokenTtlSec: Number(b.tokenTtlSec || 900),
    paytenSimPort: Number(b.paytenSimPort || 18250),
    defaultCertPath: String(b.defaultCertPath || ''),
    defaultCertPass: String(b.defaultCertPass || 'RosDevTest2026!')
  };
}

function issueBridgeToken(user = null) {
  const settings = getBridgeSettings();
  const nowSec = Math.floor(Date.now() / 1000);
  const exp = nowSec + settings.tokenTtlSec;
  const payloadObj = {
    uid: Number(user?.osebaId || user?.operaterId || user?.id || 1),
    usr: String(user?.username || user?.uporabniskoIme || 'zis_web'),
    iat: nowSec,
    exp
  };
  const payloadB64 = Buffer.from(JSON.stringify(payloadObj), 'utf8').toString('base64url');
  const sigHex = crypto
    .createHmac('sha256', settings.sharedSecret)
    .update(payloadB64)
    .digest('hex');

  return {
    token: `${payloadB64}.${sigHex}`,
    expiresAtUnix: exp,
    bridgeUrl: settings.url,
    paytenSimPort: settings.paytenSimPort
  };
}

async function testSumnikiOnPool(dbAlias) {
  const dialect = dbManager.getActiveDialect(dbAlias);
  const sql = dialect.name === 'MSSQL'
    ? "SELECT 'ČŠŽčšž ĐđĆć' AS TEST_NIZ"
    : "SELECT 'ČŠŽčšž ĐđĆć' AS TEST_NIZ FROM DUAL";
  const row = await queryRunner.queryOne(sql, {}, { db: dbAlias, skipAudit: true });
  const val = String(row?.TEST_NIZ || '');
  return {
    dbAlias,
    dialect: dialect.name,
    returned: val,
    exactMatch: val === 'ČŠŽčšž ĐđĆć'
  };
}

async function loadDualDbOverview({ gostId = 0, q = '' } = {}) {
  const statuses = dbManager.getPoolStatus();
  const cfg = localConfig.loadConfig();
  const activeZdrUser = String(cfg.connections?.DBZDR?.user || '').toUpperCase();

  const result = {
    statuses,
    activeZdrUser,
    sumnikiRecepc: null,
    sumnikiZdr: null,
    counts: {
      gost: 0,
      obravnav: 0,
      storitve: 0,
      delMest: 0,
      cakalnaKnjiga: 0,
      ckIni: 0
    },
    selectedGost: null,
    sampleGosti: [],
    obravnave: [],
    cakalnaKnjiga: [],
    storitve: [],
    delMest: [],
    ckIni: [],
    errors: []
  };

  if (!dbManager.isDbReady()) {
    result.errors.push('Baze podatkov še niso inicializirane — preverite /setup.');
    return result;
  }

  // 1. DBRECEPC (RCPS) poizvedbe
  try {
    result.sumnikiRecepc = await testSumnikiOnPool('DBRECEPC');
    const cGost = await queryRunner.queryOne('SELECT COUNT(*) AS CNT FROM GOST', {}, { db: 'DBRECEPC', skipAudit: true });
    result.counts.gost = Number(cGost?.CNT || 0);

    result.sampleGosti = await gostService.searchGosti({
      q: q || '',
      activeOnly: true,
      limit: 25,
      db: 'DBRECEPC'
    });

    if (Number(gostId) > 0) {
      result.selectedGost = await gostService.getGostById(Number(gostId), { db: 'DBRECEPC' });
    }
    if (!result.selectedGost && result.sampleGosti.length > 0) {
      const withZzzs = result.sampleGosti.find((g) => g.ZZZSSTEV && g.ZZZSSTEV.length >= 9);
      result.selectedGost = withZzzs || result.sampleGosti[0];
    }
  } catch (err) {
    result.errors.push(`DBRECEPC: ${err.message}`);
  }

  // 2. DBZDR (ZDR1MATEJ / ZDR0MATEJ) poizvedbe — brez tihega fallbacka na DBRECEPC!
  try {
    const zdrDialect = dbManager.getActiveDialect('DBZDR');
    result.sumnikiZdr = await testSumnikiOnPool('DBZDR');

    const [cObr, cStor, cDm, cCk, cCkIni] = await Promise.all([
      queryRunner.queryOne('SELECT COUNT(*) AS CNT FROM OBRAVNAV', {}, { db: 'DBZDR', skipAudit: true }),
      queryRunner.queryOne('SELECT COUNT(*) AS CNT FROM STORITVE', {}, { db: 'DBZDR', skipAudit: true }),
      queryRunner.queryOne('SELECT COUNT(*) AS CNT FROM DEL_MEST', {}, { db: 'DBZDR', skipAudit: true }),
      queryRunner.queryOne('SELECT COUNT(*) AS CNT FROM CAKALNA_KNJIGA', {}, { db: 'DBZDR', skipAudit: true }),
      queryRunner.queryOne('SELECT COUNT(*) AS CNT FROM CK_INI', {}, { db: 'DBZDR', skipAudit: true })
    ]);

    result.counts.obravnav = Number(cObr?.CNT || 0);
    result.counts.storitve = Number(cStor?.CNT || 0);
    result.counts.delMest = Number(cDm?.CNT || 0);
    result.counts.cakalnaKnjiga = Number(cCk?.CNT || 0);
    result.counts.ckIni = Number(cCkIni?.CNT || 0);

    const obrBinds = {};
    const obrWhere = ['O.OBRAVNAVA_ID > 0'];
    if (Number(gostId) > 0) {
      obrBinds.gostId = Number(gostId);
      obrWhere.push('O.GOST_ID = :gostId');
    }

    const obrSql = zdrDialect.limitQuery(
      `SELECT
          O.OBRAVNAVA_ID,
          O.GOST_ID,
          O.PRIIMEKIME,
          O.DIAGNOZA,
          O.ZDR_LEC,
          O.DAT_PREG,
          O.DAT_ZOBR,
          O.DAT_KOBR,
          O.STAT_OBR,
          O.SOBA,
          O.ANAMNEZA,
          O.ZAZNAMEK,
          O.SLUZBA
       FROM OBRAVNAV O
       WHERE ${obrWhere.join(' AND ')}
       ORDER BY O.OBRAVNAVA_ID DESC`,
      40
    );
    let obrRows = await queryRunner.query(obrSql, obrBinds, { db: 'DBZDR', skipAudit: true });
    // Če izbrani GOST_ID v tej testni shemi nima obravnav, prikaži zadnjih 40 obravnav v shemi
    if (obrRows.length === 0 && Number(gostId) > 0) {
      const fallbackObrSql = zdrDialect.limitQuery(
        `SELECT
            O.OBRAVNAVA_ID,
            O.GOST_ID,
            O.PRIIMEKIME,
            O.DIAGNOZA,
            O.ZDR_LEC,
            O.DAT_PREG,
            O.DAT_ZOBR,
            O.DAT_KOBR,
            O.STAT_OBR,
            O.SOBA,
            O.ANAMNEZA,
            O.ZAZNAMEK,
            O.SLUZBA
         FROM OBRAVNAV O
         ORDER BY O.OBRAVNAVA_ID DESC`,
        40
      );
      obrRows = await queryRunner.query(fallbackObrSql, {}, { db: 'DBZDR', skipAudit: true });
    }

    result.obravnave = (obrRows || []).map((r) => ({
      ...r,
      DAT_PREG_EU: formatEuDate(r.DAT_PREG || r.DAT_ZOBR),
      DAT_ZOBR_EU: formatEuDate(r.DAT_ZOBR),
      DAT_KOBR_EU: formatEuDate(r.DAT_KOBR)
    }));

    // Če uporabnik ni ročno izbral GOST_ID, poskusi uskladiti selectedGost z prvo obravnavo, ki obstaja v RCPS.GOST
    if (!Number(gostId) && result.obravnave.length > 0 && result.obravnave[0].GOST_ID) {
      const matched = await gostService.getGostById(result.obravnave[0].GOST_ID, { db: 'DBRECEPC' }).catch(() => null);
      if (matched) {
        result.selectedGost = matched;
      }
    }

    const [ckRows, storRows, dmRows, ckIniRows] = await Promise.all([
      queryRunner.query(
        zdrDialect.limitQuery(
          `SELECT
              CK.CAKALNA_AI,
              CK.LETO,
              CK.NAZIV_GOSTA,
              CK.ZZZS_STEVILKA,
              CK.STEVILKA_NAPOTNICE,
              CK.STOPNJA_NUJNOSTI_ID,
              CK.VRSTA_STORITVE_ID,
              CK.CAS_VPISA,
              CK.PREDVIDEN_DATUM_IZVEDBE,
              CK.STATUS_VPISA_ID,
              CK.OBRAVNAVA_ID
           FROM CAKALNA_KNJIGA CK
           ORDER BY CK.CAKALNA_AI DESC`,
          30
        ),
        {},
        { db: 'DBZDR', skipAudit: true }
      ),
      queryRunner.query(
        zdrDialect.limitQuery(
          `SELECT
              S.SIF_STOR,
              S.OPISSTOR,
              S.TOCKSTOR,
              S.TRAJSTOR,
              S.SKUPSTOR,
              S.SIFRA_VZS,
              COALESCE(S.V_UPORABI, 1) AS V_UPORABI
           FROM STORITVE S
           ORDER BY S.SIF_STOR ASC`,
          40
        ),
        {},
        { db: 'DBZDR', skipAudit: true }
      ),
      queryRunner.query(
        zdrDialect.limitQuery(
          `SELECT
              D.SIFRADLM,
              D.OPIS_DLM,
              D.SIFRASTM,
              D.TIP__DLM,
              D.OZNAKA,
              D.TERAPEVT,
              D.OSEBA_ID,
              D.IME,
              D.PRIIMEK
           FROM DEL_MEST D
           ORDER BY D.SIFRADLM ASC`,
          40
        ),
        {},
        { db: 'DBZDR', skipAudit: true }
      ),
      queryRunner.query(
        zdrDialect.limitQuery(
          `SELECT KLJUC, VREDNOST FROM CK_INI ORDER BY KLJUC ASC`,
          40
        ),
        {},
        { db: 'DBZDR', skipAudit: true }
      )
    ]);

    result.cakalnaKnjiga = (ckRows || []).map((r) => ({
      ...r,
      CAS_VPISA_EU: formatEuDate(r.CAS_VPISA),
      PREDVIDEN_DATUM_EU: formatEuDate(r.PREDVIDEN_DATUM_IZVEDBE)
    }));
    result.storitve = storRows || [];
    result.delMest = dmRows || [];
    result.ckIni = ckIniRows || [];
  } catch (err) {
    result.errors.push(`DBZDR: ${err.message}`);
  }

  return result;
}

async function switchOracleZdrPreset(schemaName) {
  const clean = String(schemaName || '').trim().toUpperCase();
  if (!['ZDR1MATEJ', 'ZDR0MATEJ'].includes(clean)) {
    throw new Error('Dovoljeni prednastavitvi za prototip sta ZDR1MATEJ in ZDR0MATEJ.');
  }
  const existing = localConfig.loadConfig(true);
  localConfig.saveConfig({
    ...existing,
    connections: {
      ...(existing.connections || {}),
      DBZDR: {
        ...(existing.connections?.DBZDR || {}),
        dbType: 'ORACLE',
        sameAs: '',
        user: clean,
        plainPassword: clean.toLowerCase(),
        connectString: existing.connections?.DBZDR?.connectString || 'ROS'
      }
    }
  });
  await dbManager.initPools(true);
  return dbManager.getPoolStatus();
}

module.exports = {
  getBridgeSettings,
  issueBridgeToken,
  testSumnikiOnPool,
  loadDualDbOverview,
  switchOracleZdrPreset,
  formatEuDate
};
