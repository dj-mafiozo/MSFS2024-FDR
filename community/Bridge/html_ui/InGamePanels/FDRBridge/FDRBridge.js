/* Native MSFS 2024 InGamePanel wrapper with status view and fallback bridge. */
(function(root) {
'use strict';

class IngamePanelFDRBridge extends UIElement {
  constructor() {
    super(...arguments);
    this.ingameUi = null;
    this.fallbackActive = false;
    this.statusTimer = null;
    this.disposed = false;
  }

  connectedCallback() {
    super.connectedCallback();
    this.disposed = false;
    this.ingameUi = this.querySelector('ingame-ui');
    const portEl = document.getElementById('bridge-port');
    if (portEl) portEl.textContent = String(root.FDRBridgePort || 19787);
    if (this.ingameUi) {
      this.ingameUi.addEventListener('panelActive', () => {
        this.pollStatus();
      });
      this.ingameUi.addEventListener('panelInactive', () => {
        /* Keep fallback listeners running only when EFB host is absent. */
      });
    }
    this.pollStatus();
  }

  disconnectedCallback() {
    this.disposed = true;
    if (this.statusTimer !== null) {
      clearTimeout(this.statusTimer);
      this.statusTimer = null;
    }
    this.stopFallback();
    super.disconnectedCallback();
  }

  setMode(text) {
    const el = document.getElementById('bridge-mode');
    if (el) el.textContent = text;
  }

  setStatus(text) {
    const el = document.getElementById('bridge-status');
    if (el) el.textContent = text;
  }

  startFallback() {
    if (this.fallbackActive) return;
    this.fallbackActive = true;
    if (root.FDRBridgeBridge && typeof root.FDRBridgeBridge.start === 'function')
      root.FDRBridgeBridge.start();
    if (root.FDRRouteBridge && typeof root.FDRRouteBridge.start === 'function')
      root.FDRRouteBridge.start();
    if (root.FDRATCBridge && typeof root.FDRATCBridge.start === 'function')
      root.FDRATCBridge.start();
    if (root.FDRChecklistBridge && typeof root.FDRChecklistBridge.start === 'function')
      root.FDRChecklistBridge.start();
  }

  stopFallback() {
    if (!this.fallbackActive) return;
    this.fallbackActive = false;
    if (root.FDRBridgeBridge && typeof root.FDRBridgeBridge.stop === 'function')
      root.FDRBridgeBridge.stop();
    if (root.FDRRouteBridge && typeof root.FDRRouteBridge.stop === 'function')
      root.FDRRouteBridge.stop();
    if (root.FDRATCBridge && typeof root.FDRATCBridge.stop === 'function')
      root.FDRATCBridge.stop();
    if (root.FDRChecklistBridge && typeof root.FDRChecklistBridge.stop === 'function')
      root.FDRChecklistBridge.stop();
  }

  async pollStatus() {
    if (this.disposed) return;
    if (this.statusTimer !== null) {
      clearTimeout(this.statusTimer);
      this.statusTimer = null;
    }
    const base = 'http://127.0.0.1:' + (root.FDRBridgePort || 19787);
    try {
      const controller =
          typeof AbortController === 'undefined' ? null : new AbortController();
      const timer =
          controller ? setTimeout(() => controller.abort(), 2000) : null;
      let response;
      try {
        response = await fetch(base + '/bridge/status', {
          cache: 'no-store',
          signal: controller ? controller.signal : undefined
        });
      } finally {
        if (timer) clearTimeout(timer);
      }
      if (!response.ok) throw new Error('Recorder HTTP ' + response.status);
      const data = await response.json();
      if (data && data.efb_active) {
        this.stopFallback();
        this.setMode('Automatic (MSFS 2024 EFB background host)');
        this.setStatus(
            'Connected to MSFS24-FDR. Background bridge active (pending weather: ' +
            Number(data.weather_pending || 0) + ').');
      } else {
        this.setMode('Toolbar panel fallback');
        this.startFallback();
      }
    } catch (e) {
      this.setMode('Waiting for MSFS24-FDR');
      this.startFallback();
      this.setStatus('Recorder unavailable: ' + String(e.message || e));
    } finally {
      if (!this.disposed) {
        this.statusTimer = setTimeout(() => this.pollStatus(), 2000);
      }
    }
  }
}

window.customElements.define('ingamepanel-fdr-bridge', IngamePanelFDRBridge);
if (typeof checkAutoload === 'function') {
  checkAutoload();
}
})(typeof window === 'undefined' ? globalThis : window);
