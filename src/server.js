'use strict';

const path = require('path');
const explicitPort = process.env.PORT || process.env.APP_PORT;
require('dotenv').config();
const localPort = process.env.PORT || process.env.APP_PORT;
require('dotenv').config({ path: path.resolve(__dirname, '..', '..', 'RosWebApps', '.env') });

if (!process.env.NLS_LANG) {
  process.env.NLS_LANG = 'SLOVENIAN_SLOVENIA.EE8MSWIN1250';
}

const { initZdravstvoConfig } = require('./config/bootConfig');
const { localConfig, dbManager, iniService, readinessService } = require('@ros/core');
const { createApp } = require('./app');

async function start() {
  readinessService.beginBoot('ROS Web Zdravstvo (ZIS Prototip)');
  initZdravstvoConfig();
  const cfg = localConfig.loadConfig(true);

  const app = createApp({ skipConfigInit: true });
  const port = Number(explicitPort || localPort || cfg.appPort || 4100);
  const host = cfg.appHost || '0.0.0.0';

  const server = app.listen(port, host, () => {
    console.log(`[ZIS] ROS Web Zdravstvo teče na http://localhost:${port}`);
  });

  if (localConfig.isConfigured()) {
    (async () => {
      try {
        readinessService.setPhase('CONNECTING_DB', 'Povezovanje z bazama DBRECEPC in DBZDR...');
        await dbManager.initPools(true);
        const statuses = dbManager.getPoolStatus();
        console.log(
          `[ZIS] DB povezave (${dbManager.getDbType()}): ` +
            statuses
              .map((s) => `${s.alias}=${s.ready ? 'OK' : 'ERR'}${s.sharedWith ? `(->${s.sharedWith})` : `(${s.user}@${s.target})`}`)
              .join(', ')
        );
        readinessService.setPhase('LOADING_INI', 'Nalaganje ZIS nastavitev...');
        await iniService.loadIniFromDatabase().catch(() => {});
        readinessService.markReady('ROS Web Zdravstvo (ZIS Prototip) je pripravljen.');
      } catch (err) {
        readinessService.markDegraded(`Inicializacija baz ni uspela: ${err.message}`);
        console.warn('[ZIS] Opozorilo: inicializacija DB povezav ni uspela (preverite /setup):', err.message);
      }
    })();
  } else {
    readinessService.markReady('Konfiguracija baz še ni nastavljena — odprite /setup.');
    console.log('[ZIS] Konfiguracija baz še ni nastavljena — odprite /setup.');
  }

  const shutdown = async () => {
    console.log('[ZIS] Zapiranje strežnika in DB povezav...');
    server.close(async () => {
      await dbManager.closePools().catch(() => {});
      process.exit(0);
    });
  };

  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);

  return server;
}

if (require.main === module) {
  start().catch((err) => {
    console.error('[ZIS] Kritična napaka zagona:', err);
    process.exit(1);
  });
}

module.exports = { start };
