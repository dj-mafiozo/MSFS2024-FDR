/* Read-only MSFS 2024 EFB flight-plan route bridge (GET_EFB_ROUTE -> /efb-route).
 * Never modifies the simulator planner or avionics route. */
(function(root) {
'use strict';
function timeout(promise, ms) {
  return new Promise((resolve, reject) => {
    const timer =
        setTimeout(() => reject(new Error('EFB route call timed out')), ms);
    Promise.resolve(promise).then(
        v => {
          clearTimeout(timer);
          resolve(v);
        },
        e => {
          clearTimeout(timer);
          reject(e);
        });
  });
}
let listener = null, ready = false, running = false, busy = false,
    pollTimer = null;

function callRoute() {
  if (listener && typeof listener.call === 'function')
    return timeout(listener.call('GET_EFB_ROUTE'), 3000);
  if (typeof Coherent !== 'undefined' && typeof Coherent.call === 'function')
    return timeout(Coherent.call('GET_EFB_ROUTE'), 3000);
  return Promise.reject(new Error('EFB route call unavailable'));
}

async function poll() {
  pollTimer = null;
  if (!running || busy) return;
  busy = true;
  try {
    if (ready || listener) {
      const route = await callRoute();
      if (running && route && typeof route === 'object' &&
          ((route.departureAirport && route.departureAirport.ident) ||
           (route.destinationAirport && route.destinationAirport.ident))) {
        const body = JSON.stringify(route);
        if (new Blob([body]).size <= 1048576) {
          const abort =
              typeof AbortController === 'undefined' ? null :
                                                       new AbortController();
          const timer =
              abort ? setTimeout(() => abort.abort(), 2500) : null;
          try {
            await fetch(
                'http://127.0.0.1:' + (root.FDRBridgePort || 19787) +
                    '/efb-route',
                {
                  method: 'POST',
                  headers: {'Content-Type': 'application/json'},
                  body,
                  signal: abort ? abort.signal : undefined
                });
          } finally {
            if (timer) clearTimeout(timer);
          }
        }
      }
    }
  } catch (e) { /* Retry on next interval when EFB route or recorder is ready. */
  } finally {
    busy = false;
    if (running) pollTimer = setTimeout(poll, 5000);
  }
}

function start() {
  if (running) return;
  running = true;
  if (!listener && typeof RegisterViewListener === 'function') {
    try {
      listener = RegisterViewListener('JS_LISTENER_PLANNEDROUTE', () => {
        ready = true;
      });
    } catch (e) {
      console.warn('FDR EFB route listener unavailable', e);
    }
  }
  poll();
}

function stop() {
  running = false;
  if (pollTimer !== null) {
    clearTimeout(pollTimer);
    pollTimer = null;
  }
}

root.FDRRouteBridge = {start, stop};
if (typeof document === 'undefined') return;
if (!root.FDRBridgeManualStart) {
  window.addEventListener('load', start);
}
})(typeof window === 'undefined' ? globalThis : window);
