'use strict';

const path = require('path');
const express = require('express');
const session = require('express-session');
const helmet = require('helmet');
const compression = require('compression');
const ejs = require('ejs');
const {
  localConfig,
  dbManager,
  iniService,
  queryRunner,
  seqService,
  authMiddleware,
  sessionMiddleware,
  kronologijaService,
  readinessService,
  errorHandler,
  securityMiddleware
} = require('@ros/core');
const rosSkupni = require('@ros/skupni');
const rosUiAssets = require('@ros/ui-assets');

const { initZdravstvoConfig } = require('./config/bootConfig');
const { getSidebarMenu, getMenuDefinitionsForPrioritete } = require('./config/menuConfig');
const setupRoutes = require('./routes/setupRoutes');
const { createPrototipRoutes } = require('./routes/prototipRoutes');

const LOCAL_SIFRANTI_SLUGS = ['osebje', 'drzave', 'poste', 'regije'];
function getLocalSifrantBySlug(slug) {
  const def = rosSkupni.getSharedSifrantBySlug(slug);
  if (!def) return null;
  if (!LOCAL_SIFRANTI_SLUGS.includes(def.slug)) return null;
  return { ...def, db: 'DBRECEPC' };
}
function getAllLocalSifrantiDefs() {
  return LOCAL_SIFRANTI_SLUGS.map((s) => getLocalSifrantBySlug(s)).filter(Boolean);
}

function createApp(options = {}) {
  if (!options.skipConfigInit) {
    initZdravstvoConfig();
  }

  const app = express();
  const viewsRoot = path.join(__dirname, '..', 'views');
  const viewRoots = [viewsRoot, rosSkupni.VIEWS_DIR];
  const layoutFile = path.join(viewsRoot, 'layouts', 'main.ejs');

  app.set('trust proxy', 1);
  app.set('views', viewRoots);
  app.set('view engine', 'ejs');
  app.set('view cache', false);

  app.use(
    helmet({
      contentSecurityPolicy: false,
      crossOriginEmbedderPolicy: false,
      crossOriginOpenerPolicy: false,
      strictTransportSecurity: false
    })
  );
  app.use(securityMiddleware.createSecurityHeadersMiddleware());
  app.use(securityMiddleware.createLoginRateLimiter());
  app.use(compression());
  app.use(express.urlencoded({ extended: true, limit: '25mb' }));
  app.use(express.json({ limit: '25mb' }));

  // Skupne offline UI knjižnice (@ros/ui-assets)
  app.use('/vendor', express.static(rosUiAssets.VENDOR_DIR));

  // Trajna shramba sej FileSessionStore s per-SID zaklepom + Keep-Alive + Idle Timeout
  const appSessionMiddleware = sessionMiddleware.createSessionMiddleware({
    session,
    cookieName: 'zdravstvo.sid'
  });
  app.use(appSessionMiddleware);
  app.use(sessionMiddleware.enforceIdleTimeout);

  // EJS Layout middleware
  app.use((req, res, next) => {
    const origRender = res.render.bind(res);
    res.render = (view, renderOpts = {}, cb) => {
      const opts = { ...renderOpts };
      const skipLayout =
        opts.layout === false ||
        Boolean(req.headers['hx-request']) ||
        String(view).startsWith('auth/') ||
        String(view).startsWith('setup/');
      if (skipLayout) {
        return origRender(view, opts, cb);
      }
      return origRender(view, opts, (err, bodyHtml) => {
        if (err) {
          if (cb) return cb(err);
          return next(err);
        }
        const layoutLocals = {
          ...res.locals,
          ...opts,
          body: bodyHtml
        };
        ejs.renderFile(layoutFile, layoutLocals, { views: viewRoots }, (lErr, fullHtml) => {
          if (lErr) {
            if (cb) return cb(lErr);
            return next(lErr);
          }
          if (cb) return cb(null, fullHtml);
          return res.send(fullHtml);
        });
      });
    };
    next();
  });

  // Globalne spremenljivke za EJS predloge
  app.use((req, res, next) => {
    const user = req.session?.user || null;
    res.locals.user = user;
    res.locals.currentUser = user;
    res.locals.currentPath = req.path;
    res.locals.currentUrl = req.originalUrl;
    res.locals.basePath = localConfig.getBasePath() || '';
    res.locals.sidebarMenu = getSidebarMenu(user);
    res.locals.dbStatuses = dbManager.getPoolStatus();
    res.locals.iniParams = iniService.getParams() || {};
    next();
  });

  // Healthcheck in Readiness (/api/ready za zaslon "Nalaganje aplikacije…")
  app.get('/health', (req, res) => {
    res.json(securityMiddleware.sanitizeHealthPayload({
      ok: true,
      app: 'ros-web-zdravstvo',
      port: Number(localConfig.loadConfig()?.appPort || 4100),
      projektId: 1003,
      allowMenuSync: false,
      configured: localConfig.isConfigured(),
      dbReady: dbManager.isDbReady(),
      dbType: dbManager.getDbType(),
      pools: dbManager.getPoolStatus(),
      timestamp: new Date().toISOString()
    }, req));
  });

  app.get('/api/ready', (_req, res) => {
    const st = readinessService.getReadinessStatus({ requireDb: true });
    res.status(st.ready ? 200 : 503).json(st);
  });

  // /setup zaslon za DBRECEPC, DBZDR (Oracle / MS SQL) in RosZisBridge (zaščiteno po prvi nastavitvi)
  app.use('/setup', securityMiddleware.createSetupGuardMiddleware(), setupRoutes);

  // Enotna prijava, menjava gesla, odjava in Keep-Alive (@ros/skupni)
  app.use(
    '/',
    rosSkupni.createSharedAuthRoutes({
      appBadge: 'ROS WEB ZIS',
      appTitle: 'Prijava — ROS Web Zdravstvo (:4100)',
      appSubtitle: 'Zdravstveni informacijski sistem (DBRECEPC + DBZDR + RosZisBridge IHIS2/IKLib/POS)',
      defaultRedirect: '/',
      tabStorageKey: 'zdravstvo_tab_active'
    })
  );

  // Vse ostale poti zahtevajo prijavo in pripravljenost baz
  app.use(authMiddleware.requireAuth);
  app.use(
    readinessService.createReadinessMiddleware({
      appTitle: 'ROS Web Zdravstvo (ZIS Prototip)',
      requireDb: true
    })
  );

  // Skupni F2 iskalniki (@ros/skupni: /lookup/gosti, /lookup/osebje, /lookup/partners, ...)
  app.use(
    '/lookup',
    rosSkupni.createSkupniLookupRoutes({
      queryRunner,
      defaultDb: 'DBRECEPC',
      authDb: 'DBRECEPC',
      gostDb: 'DBRECEPC',
      getIniParams: iniService.getParams
    })
  );

  // Skupni šifranti (DBRECEPC)
  const sifrantiService = rosSkupni.createSharedSifrantiService({
    getDefBySlug: getLocalSifrantBySlug,
    defaultDb: 'DBRECEPC',
    seqService,
    logKronologija: kronologijaService.logKronologija
  });

  app.use(
    '/sifranti',
    rosSkupni.createSharedSifrantiRoutes({
      service: sifrantiService,
      getDefBySlug: getLocalSifrantBySlug,
      getAllDefinitions: getAllLocalSifrantiDefs,
      projektIdResolver: () => 1003,
      prioriteteDb: 'DBRECEPC',
      basePath: '/sifranti',
      overviewTitle: 'Skupni šifranti (DBRECEPC)',
      overviewSubtitle: 'Osebje, Države, Pošte in Regije'
    })
  );

  // Skrbniški pregled prioritet — STROGO allowMenuSync: false (brez pisanja menijev v PRIORITETE_PROJEKTOV!)
  const requireAdmin = (req, _res, next) => {
    const u = req.session?.user;
    if (u && (u.isAdmin || u.isXXL)) return next();
    const err = new Error('Dostop do skrbniških nastavitev je dovoljen samo skrbnikom (XXL).');
    err.status = 403;
    return next(err);
  };

  app.use(
    '/admin/prioritete',
    requireAdmin,
    rosSkupni.createSharedPrioriteteRoutes({
      appTitle: 'ROS Web Zdravstvo',
      basePath: '/admin/prioritete',
      authDb: 'DBRECEPC',
      allowMenuSync: false,
      getProjektId: () => 1003,
      menuDefinitions: getMenuDefinitionsForPrioritete()
    })
  );

  // 4 interaktivni diagnostični zavihki prototipa
  app.use('/', createPrototipRoutes());

  // 404
  app.use((req, res) => {
    res.status(404).render('errors/404', {
      title: 'Stran ne obstaja',
      url: req.originalUrl
    });
  });

  // Globalni error handler (HTMX / JSON / HTML — nikoli surov stack-trace)
  app.use(errorHandler.createErrorHandler({ homeHref: '/' }));

  return app;
}

module.exports = {
  createApp
};
