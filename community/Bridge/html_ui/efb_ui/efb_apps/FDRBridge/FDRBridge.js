/* Automatic MSFS 2024 EFB background host for MSFS24-FDR-Bridge.
 * Loaded automatically by MSFS 2024 without opening any toolbar window.
 * Read-only: METAR/TAF, native ATC and checklists. */
(function(root) {
'use strict';

const PANEL_BASE = 'coui://html_ui/InGamePanels/FDRBridge/';
const EFB_BASE = 'coui://html_ui/efb_ui/efb_apps/FDRBridge/';
const sdk = root.msfssdk;

let bridgeStarted = false;
let currentStatus = 'Starting automatic MSFS24-FDR background bridge...';
const statusSubject =
    sdk && sdk.Subject ? sdk.Subject.create(currentStatus) : null;

function publishStatus(text) {
  currentStatus = String(text || '');
  if (statusSubject) statusSubject.set(currentStatus);
}

function loadScript(url) {
  if (root.EFB_API && typeof root.EFB_API.loadJs === 'function') {
    return root.EFB_API.loadJs(url).catch(() => {});
  }
  return new Promise((resolve) => {
    if (typeof document === 'undefined') {
      resolve();
      return;
    }
    const existing = document.querySelector('script[src="' + url + '"]');
    if (existing) {
      resolve();
      return;
    }
    const el = document.createElement('script');
    el.type = 'text/javascript';
    el.src = url;
    el.onload = () => resolve();
    el.onerror = () => resolve();
    document.head.appendChild(el);
  });
}

async function startBackgroundBridge() {
  if (bridgeStarted) return;
  bridgeStarted = true;
  root.FDRBridgeManualStart = true;
  root.FDRBridgeClient = 'efb';
  root.FDRBridgeOnStatus = publishStatus;
  try {
    await loadScript(PANEL_BASE + 'weather-config.js');
    await loadScript(PANEL_BASE + 'weather-bridge.js');
    await loadScript(PANEL_BASE + 'route-bridge.js');
    await loadScript(PANEL_BASE + 'atc-bridge.js');
    await loadScript(PANEL_BASE + 'checklist-bridge.js');
    if (root.FDRBridgeBridge && typeof root.FDRBridgeBridge.start === 'function')
      root.FDRBridgeBridge.start();
    if (root.FDRRouteBridge && typeof root.FDRRouteBridge.start === 'function')
      root.FDRRouteBridge.start();
    if (root.FDRATCBridge && typeof root.FDRATCBridge.start === 'function')
      root.FDRATCBridge.start();
    if (root.FDRChecklistBridge &&
        typeof root.FDRChecklistBridge.start === 'function')
      root.FDRChecklistBridge.start();
  } catch (e) {
    publishStatus('Background bridge error: ' + String(e.message || e));
  }
}

if (sdk && sdk.DisplayComponent && sdk.FSComponent && root.EFB_API &&
    typeof root.EFB_API.use === 'function') {
  class FDRBridgeEfbView extends sdk.DisplayComponent {
    onOpen() {}
    onClose() {}
    onResume() {}
    onPause() {}
    onUpdate() {}
    render() {
      const port = String(root.FDRBridgePort || 19787);
      return sdk.FSComponent.buildComponent(
          'div', {class: 'fdr-efb-app'},
          sdk.FSComponent.buildComponent(
              'div', {class: 'fdr-efb-card'},
              sdk.FSComponent.buildComponent(
                  'h2', {class: 'fdr-efb-title'}, 'MSFS24-FDR Bridge'),
              sdk.FSComponent.buildComponent(
                  'p', {class: 'fdr-efb-subtitle'},
                  'Automatic background bridge (no toolbar window required).'),
              sdk.FSComponent.buildComponent(
                  'div', {class: 'fdr-efb-row'},
                  sdk.FSComponent.buildComponent(
                      'span', {class: 'fdr-efb-label'}, 'Status: '),
                  sdk.FSComponent.buildComponent(
                      'span', {class: 'fdr-efb-value'}, statusSubject)),
              sdk.FSComponent.buildComponent(
                  'div', {class: 'fdr-efb-row'},
                  sdk.FSComponent.buildComponent(
                      'span', {class: 'fdr-efb-label'}, 'Port: '),
                  sdk.FSComponent.buildComponent(
                      'span', {class: 'fdr-efb-value'}, port)),
              sdk.FSComponent.buildComponent(
                  'p', {class: 'fdr-efb-note'},
                  'Read-only METAR/TAF, native ATC and checklists forwarded to 127.0.0.1:' +
                      port + '.')));
    }
  }

  class FDRBridgeApp {
    constructor() {
      this._isInstalled = false;
      this._isReady = false;
      this._favoriteIndex = -1;
      this.available = sdk.Subject.create(true);
      this.BootMode = 0; // COLD
      this.SuspendMode = 0; // SLEEP
    }

    async _install(props) {
      if (this._isInstalled) return Promise.reject('App already installed.');
      this._isInstalled = true;
      this.bus = props.bus;
      this._unitsSettingsManager = props.unitsSettingManager;
      this._efbSettingsManager = props.efbSettingsManager;
      this._notificationManager = props.notificationManager;
      this._onboardingManager = props.onboardingManager;
      this._favoriteIndex =
          props.favoriteIndex !== undefined ? props.favoriteIndex : -1;
      this.options = props.options || {};
      await this.install(props);
      this._isReady = true;
      if (typeof Coherent !== 'undefined' && Coherent && Coherent.trigger) {
        Coherent.trigger(
            'EFB_APP_INSTALLED', this.name, this.internalName, '1.0.3',
            this.getVersion());
      }
      return Promise.resolve();
    }

    async install() {
      if (root.EFB_API && typeof root.EFB_API.loadCss === 'function') {
        root.EFB_API.loadCss(EFB_BASE + 'FDRBridge.css').catch(() => {});
      }
      await startBackgroundBridge();
    }

    get isReady() { return this._isReady; }
    get internalName() { return 'FDRBridgeApp'; }
    get name() { return 'MSFS24-FDR'; }
    get icon() { return EFB_BASE + 'icon.svg'; }
    get compatibleAircraftModels() { return undefined; }
    get favoriteIndex() { return this._favoriteIndex; }
    set favoriteIndex(v) { this._favoriteIndex = v; }
    getIsSearchable() { return true; }
    getIsFavoritable() { return true; }
    getVersion() { return '1.1.0'; }
    render() {
      return sdk.FSComponent.buildComponent(FDRBridgeEfbView, {bus: this.bus});
    }
  }

  try {
    root.EFB_API.use(FDRBridgeApp);
  } catch (e) {
    console.warn('MSFS24-FDR EFB registration failed, starting standalone:', e);
    startBackgroundBridge();
  }
} else {
  startBackgroundBridge();
}
})(typeof window === 'undefined' ? globalThis : window);
