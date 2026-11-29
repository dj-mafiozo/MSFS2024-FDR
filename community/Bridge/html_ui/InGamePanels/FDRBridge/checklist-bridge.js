/* Passive checklist snapshots.
 * Supports MSFS 2024 EFB AircraftApp pull protocol (GET_CHECKLIST_GROUPS /
 * GET_CHECKLIST_PAGE on JS_LISTENER_CHECKLIST) as well as legacy Coherent
 * ChecklistWholeData / ChecklistCompletion / ChecklistEvaluation events. */
(function(root) {
'use strict';
function text(value) {
  if (typeof value !== 'string') return '';
  if (root.Utils && typeof root.Utils.Translate === 'function')
    value = root.Utils.Translate(value);
  return value.replace(/<[^>]*>/g, '').trim().slice(0, 4096);
}
function label(value) {
  if (!value || typeof value !== 'object') return '';
  for (const key
           of ['sName', 'sTitle', 'sDesc', 'sDescription', 'name', 'title',
               'description']) {
    const result = text(value[key]);
    if (result) return result;
  }
  return '';
}
function id(value, page) {
  if (!value || typeof value !== 'object') return '';
  for (const key of page ? ['nPageId', 'nId', 'id'] :
                           ['nCheckpointId', 'nId', 'id'])
    if (value[key] !== undefined && value[key] !== null)
      return String(value[key]);
  return '';
}
function checked(value) {
  if (!value || typeof value !== 'object') return null;
  let found = false, result = false;
  for (const key
           of ['bChecked', 'bIsChecked', 'bCompleted', 'bIsComplete',
               'bIsCompleted', 'bManualChecked', 'bManualCheck', 'bValidated',
               'bIsValidated', 'checked', 'completed'])
    if (typeof value[key] === 'boolean') {
      found = true;
      result = result || value[key];
    }
  return found ? result : null;
}
function groupPrefix(groupId) {
  if (!groupId || groupId === 'ID_NORMAL') return '';
  if (groupId === 'ID_ABNORMAL') return 'Abnormal: ';
  if (groupId === 'ID_EMERGENCY') return 'Emergency: ';
  return groupId + ': ';
}
function timeout(promise, ms) {
  return new Promise((resolve, reject) => {
    const timer =
        setTimeout(() => reject(new Error('Checklist call timed out')), ms);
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
function createState() {
  let definition = null, groupsSnapshot = null, signature = '', evaluation = {},
      revision = 0;
  const completion = new Map();
  function updateCompletion(node, page, checkpointArray) {
    if (!node || typeof node !== 'object') return;
    if (Array.isArray(node)) {
      node.forEach(item => updateCompletion(item, page, checkpointArray));
      return;
    }
    const pageId = node.nPageId !== undefined ? String(node.nPageId) : page;
    const checkpointId = node.nCheckpointId !== undefined ?
        String(node.nCheckpointId) :
        checkpointArray ? id(node, false) :
                          '';
    const state = checked(node);
    if (pageId !== '' && checkpointId !== '' && state !== null)
      completion.set(pageId + '/' + checkpointId, state);
    for (const key of Object.keys(node)) {
      const child = node[key];
      if (child && typeof child === 'object') {
        if ((key === 'aPages' || key === 'pages') && Array.isArray(child))
          child.forEach(item => updateCompletion(item, id(item, true), false));
        else
          updateCompletion(
              child, pageId,
              key === 'aCheckpoints' || key === 'checkpoints' ||
                  key === 'aChildren' || key === 'children');
      }
    }
  }
  function collectItems(items, pageId, rows, blockPrefix) {
    if (!Array.isArray(items)) return;
    function add(item, itemPath, prefix) {
      if (!item || typeof item !== 'object' || rows.length >= 4096) return;
      const nestedCheckpoints = item.aCheckpoints || item.checkpoints;
      if (Array.isArray(nestedCheckpoints)) {
        nestedCheckpoints.forEach(
            (child, i) => add(child, itemPath + '.' + i, prefix));
        return;
      }
      const nestedChildren = item.aChildren || item.children;
      if (Array.isArray(nestedChildren)) {
        const blockTitle = text(item.sSubject || item.subject) || label(item);
        const nextPrefix =
            blockTitle ? (prefix ? prefix + ' / ' + blockTitle : blockTitle) :
                         prefix;
        nestedChildren.forEach(
            (child, i) => add(child, itemPath + '.' + i, nextPrefix));
        return;
      }
      if (item.bIsActualCheckpoint === false) return;
      const checkpointId = id(item, false) || itemPath;
      const subject = text(item.sSubject || item.subject) || label(item);
      const expectation = text(
          item.sExpectation || item.expectation || item.sValue || item.value);
      if (!subject && !expectation) return;
      const key = pageId + '/' + checkpointId;
      const rawKey =
          pageId.indexOf(':') >= 0 ?
              pageId.slice(pageId.indexOf(':') + 1) + '/' + checkpointId :
              '';
      let itemChecked = checked(item);
      if (completion.has(key))
        itemChecked = completion.get(key);
      else if (rawKey && completion.has(rawKey))
        itemChecked = completion.get(rawKey);
      const line = subject + (expectation ? ' — ' + expectation : '');
      rows.push({
        id: checkpointId,
        text: (prefix ? '[' + prefix + '] ' : '') + line,
        checked: itemChecked
      });
    }
    items.forEach((item, i) => add(item, String(i), blockPrefix || ''));
  }
  function normalizeGroups(data) {
    const lists = [];
    const groups = Array.isArray(data.aGroups) ? data.aGroups : [];
    const seenIds = new Set();
    for (let gi = 0; gi < groups.length && lists.length < 256; gi++) {
      const group = groups[gi];
      if (!group || typeof group !== 'object') continue;
      const groupId = typeof group.sId === 'string' ? group.sId : '';
      const prefix = groupPrefix(groupId);
      const pageMap = new Map();
      const rawPages = Array.isArray(group.aPages) ? group.aPages : [];
      for (let pi = 0; pi < rawPages.length; pi++) {
        const page = rawPages[pi];
        const pid = id(page, true);
        if (pid) pageMap.set(pid, page);
      }
      const orderedPages = [];
      const orderedIds = new Set();
      const steps = Array.isArray(group.aSteps) ? group.aSteps : [];
      for (let si = 0; si < steps.length; si++) {
        const step = steps[si];
        const stepPages =
            step && Array.isArray(step.aPages) ? step.aPages : [];
        for (let pi = 0; pi < stepPages.length; pi++) {
          const sp = stepPages[pi];
          const pid = id(sp, true);
          if (!pid || orderedIds.has(pid)) continue;
          orderedIds.add(pid);
          orderedPages.push({meta: sp, data: pageMap.get(pid) || sp, pid});
        }
      }
      for (let pi = 0; pi < rawPages.length; pi++) {
        const rp = rawPages[pi];
        const pid = id(rp, true);
        if (!pid || orderedIds.has(pid)) continue;
        orderedIds.add(pid);
        orderedPages.push({meta: rp, data: rp, pid});
      }
      for (let pi = 0; pi < orderedPages.length && lists.length < 256; pi++) {
        const entry = orderedPages[pi];
        let listId =
            groupId && groupId !== 'ID_NORMAL' ? groupId + ':' + entry.pid :
                                                 entry.pid;
        if (seenIds.has(listId)) listId = (groupId || ('G' + gi)) + ':' + entry.pid;
        seenIds.add(listId);
        const rows = [];
        const items = (entry.data &&
                       (entry.data.aCheckpoints || entry.data.checkpoints)) ||
            (entry.meta &&
             (entry.meta.aCheckpoints || entry.meta.checkpoints));
        collectItems(items, listId, rows, '');
        if (!rows.length) continue;
        const baseName = label(entry.meta) || label(entry.data) || entry.pid;
        const name = prefix && !baseName.startsWith(prefix) ?
            prefix + baseName :
            baseName;
        lists.push({id: listId, name: name.slice(0, 4096), items: rows});
      }
    }
    return lists;
  }
  function apply(event, data) {
    if (event === 'ChecklistWholeData' && data === null) {
      definition = null;
      groupsSnapshot = null;
      signature = '';
      completion.clear();
      evaluation = {};
      revision++;
      return true;
    }
    if (!data || typeof data !== 'object') return false;
    if (event === 'ChecklistGroups') {
      const lists = normalizeGroups(data);
      const nextSignature = 'groups:' + JSON.stringify(lists);
      if (nextSignature === signature) return false;
      groupsSnapshot = lists;
      definition = null;
      signature = nextSignature;
      revision++;
      return true;
    }
    if (event === 'ChecklistWholeData') {
      const next = data.oChecklist || data.oChecklistData || data;
      const nextSignature = JSON.stringify(next);
      if (nextSignature !== signature) {
        completion.clear();
        evaluation = {};
        signature = nextSignature;
      }
      groupsSnapshot = null;
      definition = next;
      updateCompletion(data.oCompletion || data, '', false);
      if (data.oEvaluation) evaluation = data.oEvaluation;
    } else if (event === 'ChecklistCompletion')
      updateCompletion(data, '', false);
    else if (event === 'ChecklistEvaluation')
      evaluation = data;
    revision++;
    return true;
  }
  function snapshot() {
    if (groupsSnapshot !== null) {
      return {
        schema: 1,
        checklists: groupsSnapshot,
        activeChecklistId: evaluation.nCurrentPageId === undefined ?
            '' :
            String(evaluation.nCurrentPageId)
      };
    }
    const lists = [];
    function walk(node, path, depth) {
      if (!node || typeof node !== 'object' || depth > 16 ||
          lists.length >= 256)
        return;
      if (Array.isArray(node)) {
        node.forEach((child, i) => walk(child, path + '.' + i, depth + 1));
        return;
      }
      const items = node.aCheckpoints || node.checkpoints;
      if (Array.isArray(items)) {
        const pageId = id(node, true) || path;
        const rows = [];
        collectItems(items, pageId, rows, '');
        lists.push({id: pageId, name: label(node) || pageId, items: rows});
        return;
      }
      for (const key of Object.keys(node))
        if (node[key] && typeof node[key] === 'object')
          walk(node[key], path + '.' + key, depth + 1);
    }
    walk(definition, 'root', 0);
    return {
      schema: 1,
      checklists: lists,
      activeChecklistId: evaluation.nCurrentPageId === undefined ?
          '' :
          String(evaluation.nCurrentPageId)
    };
  }
  return {
    apply,
    snapshot,
    get revision() {
      return revision;
    }
  };
}
const state = createState(),
      session =
          Date.now().toString(36) + '-' + Math.random().toString(36).slice(2);
let listener = null, listenerReady = false, subscribed = false,
    running = false, publishTimer = null, refreshTimer = null,
    refreshing = false, hasGroupData = false, sequence = 0;

function callChecklist(name, ...args) {
  if (listener && typeof listener.call === 'function')
    return timeout(listener.call(name, ...args), 3000);
  if (typeof Coherent !== 'undefined' && typeof Coherent.call === 'function')
    return timeout(Coherent.call(name, ...args), 3000);
  return Promise.reject(new Error('Checklist call unavailable'));
}

async function fetchPageCheckpoints(groupId, pageId) {
  try {
    const res = await callChecklist('GET_CHECKLIST_PAGE', groupId, pageId);
    if (res && Array.isArray(res.aCheckpoints)) return res.aCheckpoints;
    if (res && Array.isArray(res.checkpoints)) return res.checkpoints;
  } catch (e) {}
  return null;
}

async function refreshNativeChecklists() {
  refreshTimer = null;
  if (!running || refreshing) return;
  refreshing = true;
  try {
    if (listener || typeof Coherent !== 'undefined') {
      const groupsRes = await callChecklist('GET_CHECKLIST_GROUPS');
      if (groupsRes && Array.isArray(groupsRes.aGroups)) {
        const mergedGroups = [];
        let fetchedPages = 0;
        for (let gi = 0; gi < groupsRes.aGroups.length; gi++) {
          const group = groupsRes.aGroups[gi];
          if (!group || typeof group !== 'object') continue;
          const groupId = typeof group.sId === 'string' ? group.sId : '';
          const existingPages = new Map();
          if (Array.isArray(group.aPages)) {
            for (const p of group.aPages) {
              const pid = id(p, true);
              if (pid) existingPages.set(pid, p);
            }
          }
          const pageIds = [];
          const seen = new Set();
          if (Array.isArray(group.aSteps)) {
            for (const step of group.aSteps) {
              if (!step || !Array.isArray(step.aPages)) continue;
              for (const sp of step.aPages) {
                const pid = id(sp, true);
                if (pid && !seen.has(pid)) {
                  seen.add(pid);
                  pageIds.push({rawId: sp.nPageId, pid});
                }
              }
            }
          }
          for (const pid of existingPages.keys()) {
            if (!seen.has(pid)) {
              seen.add(pid);
              const existing = existingPages.get(pid);
              pageIds.push(
                  {rawId: existing.nPageId !== undefined ? existing.nPageId : pid, pid});
            }
          }
          const mergedPages = [];
          for (let i = 0; i < pageIds.length && fetchedPages < 64; i += 4) {
            const batch = pageIds.slice(i, i + 4);
            const results = await Promise.all(batch.map(async entry => {
              fetchedPages++;
              const existing = existingPages.get(entry.pid);
              const fresh = groupId ?
                  await fetchPageCheckpoints(groupId, entry.rawId) :
                  null;
              const checkpoints =
                  fresh && fresh.length ?
                      fresh :
                      (existing &&
                       (existing.aCheckpoints || existing.checkpoints)) ||
                          [];
              return Object.assign({}, existing || {nPageId: entry.rawId}, {
                nPageId: entry.rawId,
                aCheckpoints: checkpoints
              });
            }));
            for (const pageObj of results) mergedPages.push(pageObj);
          }
          mergedGroups.push({
            sId: groupId,
            aSteps: Array.isArray(group.aSteps) ? group.aSteps : [],
            aPages: mergedPages
          });
        }
        const totalLists = mergedGroups.reduce(
            (sum, g) => sum +
                g.aPages.filter(
                    p => Array.isArray(p.aCheckpoints) && p.aCheckpoints.length)
                    .length,
            0);
        if (totalLists > 0 || hasGroupData) {
          hasGroupData = totalLists > 0;
          state.apply('ChecklistGroups', {aGroups: mergedGroups});
        }
      }
    }
  } catch (e) {
    /* Older builds or menu states may not expose GET_CHECKLIST_GROUPS yet. */
  } finally {
    refreshing = false;
    if (running) scheduleRefresh(listenerReady ? 1500 : 2000);
  }
}

function scheduleRefresh(delayMs) {
  if (!running || refreshTimer !== null) return;
  refreshTimer = setTimeout(refreshNativeChecklists, delayMs);
}

async function publish() {
  publishTimer = null;
  if (!running) return;
  try {
    if (state.revision) {
      const payload = Object.assign(state.snapshot(), {
        session,
        captured_utc: new Date().toISOString(),
        sequence: ++sequence
      });
      const body = JSON.stringify(payload);
      if (new Blob([body]).size <= 2097152) {
        const abort =
            typeof AbortController === 'undefined' ? null : new AbortController();
        const timer =
            abort ? setTimeout(() => abort.abort(), 2500) : null;
        try {
          await fetch(
              'http://127.0.0.1:' + (root.FDRBridgePort || 19787) +
                  '/checklists/state',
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
  } catch (error) { /* The next heartbeat publishes the most recent complete
                       state. */
  } finally {
    if (running) publishTimer = setTimeout(publish, 500);
  }
}
function start() {
  if (running) return;
  running = true;
  if (!subscribed) {
    subscribed = true;
    try {
      // Legacy MSFS checklist Coherent events remain supported alongside the
      // MSFS 2024 GET_CHECKLIST_GROUPS / GET_CHECKLIST_PAGE pull API.
      for (const event
               of ['ChecklistWholeData', 'ChecklistCompletion',
                   'ChecklistEvaluation'])
        Coherent.on(event, data => {
          try {
            state.apply(event, data);
          } catch (error) {
            console.warn('FDR checklist data', error);
          }
        });
      for (const reloadEvent
               of ['ChecklistLoaded', 'AircraftLoaded', 'RELOAD_LOCALISATION'])
        Coherent.on(reloadEvent, () => {
          scheduleRefresh(150);
        });
      listener = RegisterViewListener('JS_LISTENER_CHECKLIST', () => {
        listenerReady = true;
        scheduleRefresh(100);
      });
    } catch (error) {
      console.warn('FDR checklist listener unavailable', error);
    }
  }
  scheduleRefresh(500);
  publish();
}
function stop() {
  running = false;
  if (publishTimer !== null) {
    clearTimeout(publishTimer);
    publishTimer = null;
  }
  if (refreshTimer !== null) {
    clearTimeout(refreshTimer);
    refreshTimer = null;
  }
}
root.FDRChecklistBridge = {createState, start, stop, refreshNativeChecklists};
if (typeof module !== 'undefined') module.exports = {createState};
if (typeof document === 'undefined') return;
if (!root.FDRBridgeManualStart) {
  window.addEventListener('load', start);
}
})(typeof window === 'undefined' ? globalThis : window);
