/* Receive only: never selects ATC options or transmits radio messages. */
(function(root) {
'use strict';
function lineText(args) {
  const lines = [];
  function take(v) {
    if (typeof v === 'string' && v.trim())
      lines.push(v.trim());
    else if (v && typeof v === 'object') {
      for (const key
               of ['text', 'Text', 'message', 'Message', 'line', 'Line',
                   'content', 'Content'])
        if (typeof v[key] === 'string' && v[key].trim()) {
          lines.push(v[key].trim());
          break;
        }
    }
  }
  args.forEach(take);
  return lines.join(' ').replace(/<[^>]*>/g, '').slice(0, 8192);
}
const queue = [],
      session =
          Date.now().toString(36) + '-' + Math.random().toString(36).slice(2);
let seq = 0, listener = null, running = false, flushTimer = null;
async function flush() {
  flushTimer = null;
  if (!running) return;
  try {
    if (queue.length) {
      const controller =
          typeof AbortController === 'undefined' ? null : new AbortController();
      const timer =
          controller ? setTimeout(() => controller.abort(), 2500) : null;
      try {
        const response = await fetch(
            'http://127.0.0.1:' + (root.FDRBridgePort || 19787) +
                '/atc/messages',
            {
              method: 'POST',
              headers: {'Content-Type': 'application/json'},
              body: JSON.stringify(queue[0]),
              signal: controller ? controller.signal : undefined
            });
        if (response.ok || response.status === 400 || response.status === 413)
          queue.shift();
      } finally {
        if (timer) clearTimeout(timer);
      }
    }
  } catch (e) { /* Keep bounded queue until recorder is available. */
  } finally {
    if (running) flushTimer = setTimeout(flush, 100);
  }
}
function start() {
  if (running) return;
  running = true;
  if (!listener) {
    try {
      listener = RegisterViewListener('JS_LISTENER_ATC', () => {}, true);
      if (listener && typeof listener.on === 'function') {
        listener.on('ATCDialogLine', (...args) => {
          if (!running) return;
          let raw;
          try {
            raw = JSON.stringify(args);
          } catch (e) {
            return;
          }
          if (raw.length > 24000) return;
          if (queue.length === 256) queue.shift();
          queue.push({
            id: session + ':' + (++seq),
            event: 'ATCDialogLine',
            captured_utc: new Date().toISOString(),
            text: lineText(args),
            raw: args
          });
        });
      }
    } catch (e) {
      console.warn('FDR ATC listener unavailable', e);
    }
  }
  flush();
}
function stop() {
  running = false;
  queue.length = 0;
  if (flushTimer !== null) {
    clearTimeout(flushTimer);
    flushTimer = null;
  }
}
root.FDRATCBridge = {lineText, start, stop};
if (typeof module !== 'undefined') module.exports = {lineText};
if (typeof document === 'undefined') return;
if (!root.FDRBridgeManualStart) {
  window.addEventListener('load', start);
}
})(typeof window === 'undefined' ? globalThis : window);
