'use strict';

const fs = require('fs');
const express = require('express');
const { localConfig, dbManager, iniService } = require('@ros/core');

const router = express.Router();

router.get('/', (req, res) => {
  const cfg = localConfig.loadConfig();
  res.render('setup/index', {
    layout: false,
    title: 'Začetna nastavitev baz in mostu — ROS Web Zdravstvo (:4100)',
    cfg,
    statuses: dbManager.getPoolStatus(),
    message: req.query.msg || null,
    error: req.query.err || null
  });
});

router.post('/save', async (req, res) => {
  try {
    const existing = localConfig.loadConfig(true);
    const b = req.body || {};

    const globalDbType = String(b.dbType || existing.dbType || 'ORACLE').toUpperCase();

    const buildConn = (alias, defUser = '', defDb = 'ROSC') => {
      const cur = existing.connections?.[alias] || {};
      const connDbType = String(b[`${alias}_dbType`] || cur.dbType || globalDbType).toUpperCase();
      const sameAs = String(b[`${alias}_sameAs`] ?? cur.sameAs ?? '').trim();
      const user = String(b[`${alias}_user`] ?? cur.user ?? defUser).trim();
      const passInput = String(b[`${alias}_password`] ?? '');
      const connectString = String(b[`${alias}_connectString`] || cur.connectString || 'ROS').trim();
      const host = String(b[`${alias}_host`] || cur.host || '192.168.3.9').trim();
      const port = Number(b[`${alias}_port`] || cur.port || 1433);
      const database = String(b[`${alias}_database`] || cur.database || defDb).trim();

      const out = {
        ...cur,
        dbType: connDbType,
        sameAs,
        user,
        connectString,
        host,
        port,
        database
      };
      if (passInput !== '') {
        out.plainPassword = passInput;
      } else {
        out.password = '********';
      }
      return out;
    };

    localConfig.saveConfig({
      ...existing,
      appPort: Number(b.appPort || existing.appPort || 4100),
      dbType: globalDbType,
      geslomix: Number(b.geslomix ?? existing.geslomix ?? 0) ? 1 : 0,
      oracle: {
        ...(existing.oracle || {}),
        clientMode: '64bit',
        clientPath64: String(b.clientPath64 || existing.oracle?.clientPath64 || 'C:\\oracle\\instantclient_19_24').trim(),
        tnsAdmin: String(b.tnsAdmin || existing.oracle?.tnsAdmin || '').trim()
      },
      mssql: {
        ...(existing.mssql || {}),
        host: String(b.DBZDR_host || existing.mssql?.host || '192.168.3.9').trim(),
        port: Number(b.DBZDR_port || existing.mssql?.port || 1433)
      },
      connections: {
        ...(existing.connections || {}),
        DBRECEPC: buildConn('DBRECEPC', 'RCPS', 'ROSRECEPC'),
        DBZDR: buildConn('DBZDR', 'ZDR1MATEJ', 'ROSZDR')
      },
      bridge: {
        ...(existing.bridge || {}),
        url: String(b.bridgeUrl || existing.bridge?.url || 'http://127.0.0.1:17443').trim(),
        sharedSecret: String(b.bridgeSecret || existing.bridge?.sharedSecret || 'RosZisBridge_Dev_HMAC_Secret_2026!').trim(),
        paytenSimPort: Number(b.paytenSimPort || existing.bridge?.paytenSimPort || 18250)
      }
    });

    await dbManager.initPools(true);

    const iniImportPath = String(b.importIniPath || '').trim();
    let extraMsg = '';
    if (iniImportPath && fs.existsSync(iniImportPath) && typeof localConfig.parseDelphiIniBuffer === 'function') {
      const sections = localConfig.parseDelphiIniBuffer(fs.readFileSync(iniImportPath));
      if (typeof iniService.ensureIniTableAndSeed === 'function') {
        await iniService.ensureIniTableAndSeed(sections);
        extraMsg = ` Uvoženi INI parametri iz ${iniImportPath}.`;
      }
    } else {
      await iniService.loadIniFromDatabase().catch(() => {});
    }

    return res.redirect('/setup?msg=' + encodeURIComponent(`Nastavitve DBRECEPC in DBZDR so shranjene in povezave osvežene.${extraMsg}`));
  } catch (err) {
    return res.redirect('/setup?err=' + encodeURIComponent(err.message));
  }
});

module.exports = router;
