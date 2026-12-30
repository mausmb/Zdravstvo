'use strict';

const path = require('path');
const core = require('@ros/core');

let initialized = false;

function initZdravstvoConfig() {
  if (initialized) return;

  const configDir = path.resolve(__dirname, '..', '..', 'config');
  core.localConfig.configureAppConfig({
    configDir,
    defaultPort: 4100
  });

  // V skladu s pravili:
  // - authDb = DBRECEPC (OSEBJE, GOST, PRIORITETE_*, KRONOLOGIJA)
  // - dataDb = DBZDR (OBRAVNAV, STORITVE, DEL_MEST, CAKALNA_KNJIGA, CK_INI, EZ_PRILOGE)
  // - kronologija = KRONOLOGIJA (sekvenca KRONOLOG_AI)
  // - STROGA prepoved pisanja v PRIORITETE_PROJEKTOV (brez bootstrapAppPrivileges menu synca!)
  core.initCore({
    authDb: 'DBRECEPC',
    dataDb: 'DBZDR',
    iniTable: 'ZDRINI',
    iniDb: 'DBZDR',
    kronologijaTable: 'KRONOLOGIJA',
    kronologijaSeq: 'KRONOLOG_AI',
    kronologijaDb: 'DBRECEPC',
    defaultProjektId: 1003
  });

  initialized = true;
}

module.exports = {
  initZdravstvoConfig
};
