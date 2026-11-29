// Input/output fixture only. Assertions are owned by VerifyChecklists.dpr
// (DUnitX).
const fs = require('fs');
const vm = require('vm');
const source = fs.readFileSync(
    require('path').join(
        __dirname,
        '../community/Bridge/html_ui/InGamePanels/FDRBridge/checklist-bridge.js'),
    'utf8');
const handlers = {}, subscriptions = [], sent = [], coherentCalls = [],
      coherentTriggers = [];
let onload, readyCallback = null, checkedPhase = false;
const window = {
  addEventListener: (event, callback) => {
    if (event === 'load') onload = callback;
  }
};
const listenerObj = {
  call: async (name, ...args) => {
    coherentCalls.push([name, ...args]);
    if (name === 'GET_CHECKLIST_GROUPS') {
      return {
        aGroups: [
          {
            sId: 'ID_NORMAL',
            aSteps: [{aPages: [{nPageId: 101, sDesc: 'BEFORE START'}]}],
            aPages: []
          },
          {
            sId: 'ID_ABNORMAL',
            aSteps: [{aPages: [{nPageId: 201, sDesc: 'ENGINE FIRE'}]}],
            aPages: [{
              nPageId: 201,
              aCheckpoints: [{
                nCheckpointId: 301,
                bIsActualCheckpoint: true,
                sSubject: 'Thrust lever',
                sExpectation: 'IDLE',
                bIsChecked: false
              }]
            }]
          }
        ]
      };
    }
    if (name === 'GET_CHECKLIST_PAGE') {
      const [groupId, pageId] = args;
      if (groupId === 'ID_NORMAL' && pageId === 101) {
        return {
          aCheckpoints: [
            {
              nCheckpointId: 1,
              bIsActualCheckpoint: true,
              sSubject: 'Parking brake',
              sExpectation: 'SET',
              bIsChecked: checkedPhase
            },
            {
              nCheckpointId: 2,
              bIsActualCheckpoint: false,
              sSubject: 'Fuel',
              aChildren: [{
                nCheckpointId: 3,
                bIsActualCheckpoint: true,
                sSubject: 'Fuel pumps',
                sExpectation: 'ON',
                bIsChecked: false
              }]
            }
          ]
        };
      }
      return {aCheckpoints: []};
    }
    return null;
  },
  trigger: (name, ...args) => {
    coherentTriggers.push([name, ...args]);
  }
};
const context = {
  window,
  document: {},
  globalThis: window,
  console,
  Date,
  Math,
  Map,
  Set,
  JSON,
  Blob,
  AbortController,
  Promise,
  Coherent: {
    on: (name, fn) => {
      handlers[name] = fn;
    },
    trigger: (name, ...args) => {
      coherentTriggers.push([name, ...args]);
    }
  },
  RegisterViewListener: (name, cb) => {
    subscriptions.push(name);
    readyCallback = cb;
    return listenerObj;
  },
  setTimeout: () => 1,
  clearTimeout: () => {},
  fetch: async (url, options) => {
    sent.push({url, body: JSON.parse(options.body)});
    return {ok: true, status: 202};
  }
};
vm.runInNewContext(source, context);
const model = window.FDRChecklistBridge.createState();
const definition = {
  aPages: [{
    nId: 7,
    sName: 'BEFORE START',
    aCheckpoints: [
      {nCheckpointId: 10, sSubject: 'Parking brake', sExpectation: 'SET'},
      {nCheckpointId: 11, sSubject: 'Doors', bChecked: false}
    ]
  }]
};
model.apply('ChecklistWholeData', definition);
const unknown = model.snapshot();
model.apply(
    'ChecklistCompletion',
    {aPages: [{nId: 7, aCheckpoints: [{nCheckpointId: 10, bChecked: true}]}]});
model.apply('ChecklistEvaluation', {nCurrentPageId: 7});
const complete = model.snapshot();
model.apply(
    'ChecklistCompletion', {nPageId: 7, nCheckpointId: 10, bChecked: false});
const unchecked = model.snapshot();
model.apply('ChecklistWholeData', {
  aPages: [{
    nId: 8,
    sName: 'AFTER LANDING',
    aCheckpoints: [{nCheckpointId: 10, sSubject: 'Lights'}]
  }]
});
const aircraftChanged = model.snapshot();
model.apply('ChecklistWholeData', null);
const cleared = model.snapshot();

(async () => {
  onload();
  if (readyCallback) readyCallback();
  const initialSent = sent.slice();
  await window.FDRChecklistBridge.refreshNativeChecklists();
  window.FDRChecklistBridge.stop();
  window.FDRChecklistBridge.start();
  // First publish after refreshNativeChecklists posts the MSFS 2024 groups snapshot.
  await new Promise(r => setImmediate(r));
  const msfs24Initial = sent.length ? sent[sent.length - 1].body : null;
  checkedPhase = true;
  await window.FDRChecklistBridge.refreshNativeChecklists();
  window.FDRChecklistBridge.stop();
  window.FDRChecklistBridge.start();
  await new Promise(r => setImmediate(r));
  const msfs24Checked = sent.length ? sent[sent.length - 1].body : null;
  window.FDRChecklistBridge.stop();
  fs.writeFileSync(process.argv[2], JSON.stringify({
    unknown,
    complete,
    unchecked,
    aircraftChanged,
    cleared,
    subscriptions,
    events: Object.keys(handlers),
    sent: initialSent,
    coherentCalls,
    coherentTriggers,
    msfs24Initial,
    msfs24Checked
  }));
})().catch(err => {
  console.error(err);
  process.exit(1);
});
