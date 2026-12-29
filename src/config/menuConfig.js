'use strict';

function getSidebarMenu(user) {
  const isAdmin = Boolean(user && (user.isAdmin || user.isXXL));
  const groups = [
    {
      label: 'ZIS Prototip & Diagnostika',
      icon: '🏥',
      defaultOpen: true,
      items: [
        { menuKey: 'ZIS_TAB_DB', label: '1. Baze (DBRECEPC & DBZDR)', href: '/?tab=db' },
        { menuKey: 'ZIS_TAB_IHIS2', label: '2. ZZZS IHIS2.dll & KZZ', href: '/?tab=ihis2' },
        { menuKey: 'ZIS_TAB_IKLIB', label: '3. NIJZ IKLib & PDF + Geslo', href: '/?tab=iklib' },
        { menuKey: 'ZIS_TAB_POS', label: '4. POS Terminala (TCP/IP)', href: '/?tab=pos' }
      ]
    },
    {
      label: 'Skupni Šifranti',
      icon: '📚',
      defaultOpen: false,
      items: [
        { menuKey: 'ZIS_SIF_OSEBJE', label: 'Osebje (DBRECEPC)', href: '/sifranti/osebje' },
        { menuKey: 'ZIS_SIF_POSTE', label: 'Pošte', href: '/sifranti/poste' },
        { menuKey: 'ZIS_SIF_DRZAVE', label: 'Države', href: '/sifranti/drzave' }
      ]
    }
  ];

  if (isAdmin) {
    groups.push({
      label: 'Skrbništvo',
      icon: '⚙️',
      defaultOpen: false,
      items: [
        { menuKey: 'ZIS_SETUP', label: 'Povezave DB & Bridge (/setup)', href: '/setup' },
        { menuKey: 'ZIS_PRIORITETE', label: 'Prioritete (Read-Only Sync OFF)', href: '/admin/prioritete' }
      ]
    });
  }

  return groups;
}

function getMenuDefinitionsForPrioritete() {
  return [
    { key: 'ZIS_TAB_DB', caption: 'ZIS Diagnostika: Baze DBRECEPC in DBZDR', type: 'menu' },
    { key: 'ZIS_TAB_IHIS2', caption: 'ZIS Diagnostika: ZZZS IHIS2.dll in KZZ', type: 'menu' },
    { key: 'ZIS_TAB_IKLIB', caption: 'ZIS Diagnostika: NIJZ IKLib.dll in PDF podpis z geslom', type: 'menu' },
    { key: 'ZIS_TAB_POS', caption: 'ZIS Diagnostika: POS Payten in Worldline TCP/IP', type: 'menu' }
  ];
}

module.exports = {
  getSidebarMenu,
  getMenuDefinitionsForPrioritete
};
