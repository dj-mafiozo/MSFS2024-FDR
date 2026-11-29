OPTIONAL MSFS24-FDR-BRIDGE

The Setup wizard installs MSFS24-FDR-Bridge in the selected MSFS 2024 Community.
Its checkbox is enabled by default; updates/repair preserve that choice.
Uninstall removes only the recorded bridge files, leaving other addons untouched.
MSFS24-FDR-Bridge.zip and its detached signatures remain beside the application;
it is encrypted with the same password as the release and verified independently.
Restart the simulator. In MSFS 2024 the bridge starts automatically in the
background through the built-in EFB app host (`html_ui/efb_ui/efb_apps/FDRBridge`)
without opening any toolbar window or EFB tablet. Opening the optional
`MSFS24-FDR-Bridge` toolbar panel (with standard MSFS window frame, drag,
collapse/minimize and resize) is only needed to inspect status or as a fallback
if the EFB host is unavailable. Do not copy the recorder application itself to
Community. No iFly EFB package is included.

The background bridge polls http://127.0.0.1:19787/weather/requests?client=efb
and returns read-only METAR/TAF replies. The optional toolbar panel checks
http://127.0.0.1:19787/bridge/status to avoid duplicate listeners while the EFB
host is active. The recorder route bridge must be enabled. For a custom port,
edit html_ui/InGamePanels/FDRBridge/weather-config.js to match it.
No simulator controls are sent. If the bridge is absent, recordings continue
and simulator weather is marked unavailable.

At takeoff/touchdown the recorder requests simulator weather and independently
fetches real METAR from aviationweather.gov. Both are saved in the recording.
Nearest-station fallback is identified by its actual ICAO. Different stations,
observation times and decoded weather fields are reported separately. A preset
or historical simulator weather report need not match real-world weather.

Open METAR / TAF in the recorder to view raw and decoded reports. Requests for
historical real METAR never substitute today's simulator weather for old flights.
TAF availability depends on the simulator. METAR decoding retains unknown groups.
New weather terminology uses English fallback outside Polish where not translated.

Build: python tools/build_bridge_addon.py stages the ready package in
`bin\Optional-Community\MSFS24-FDR-Bridge`.
The supplied SPB was generated with the MSFS 2024 SDK. Rebuild its XML definition
with --compiler <path-to-fspackagetool.exe> when changing the panel definition.
HTTP/Coherent responses were tested with mocks. In-simulator EFB auto-start,
toolbar `<ingame-ui>` window chrome and live checklist/ATC payloads still require
live validation in MSFS 2024.

## Manual installation and update

To install or update `MSFS24-FDR-Bridge` manually without the Setup wizard:

1. Close MSFS 2024 (the simulator scans `Community` packages on startup).
2. Locate the ready staged folder `Optional-Community\MSFS24-FDR-Bridge`:
   - in a portable release archive: `Optional-Community\MSFS24-FDR-Bridge`
   - in a local build tree: run `python tools/build_bridge_addon.py` and use
     `bin\Optional-Community\MSFS24-FDR-Bridge`
   (Do NOT copy the raw `community\Bridge` source folder directly because it lacks
   the generated `layout.json`.)
3. Locate your MSFS 2024 `Community` folder:
   - Microsoft Store / Xbox App default:
     `%LocalAppData%\Packages\Microsoft.Limitless_8wekyb3d8bbwe\LocalCache\Packages\Community`
   - Steam default:
     `%AppData%\Microsoft Flight Simulator 2024\Packages\Community`
   - Custom install: `<InstalledPackagesPath>\Community` (see `UserCfg.opt`).
4. When updating an existing installation, delete the old
   `Community\MSFS24-FDR-Bridge` folder first so obsolete files are not left behind.
5. Copy the entire `MSFS24-FDR-Bridge` folder into `Community`, so the resulting
   folder `Community\MSFS24-FDR-Bridge` contains:
   - `manifest.json`
   - `layout.json`
   - `InGamePanels\InGamePanel_FDRBridge.spb`
   - `html_ui\efb_ui\efb_apps\FDRBridge\` (`FDRBridge.js`, `FDRBridge.css`, `icon.svg`)
   - `html_ui\InGamePanels\FDRBridge\` (`FDRBridge.html`, `FDRBridge.css`, `FDRBridge.js`,
     `weather-config.js`, `weather-bridge.js`, `route-bridge.js`, `atc-bridge.js`, `checklist-bridge.js`)
   - `html_ui\icons\toolbar\ICON_TOOLBAR_FDR_BRIDGE.svg`
6. Start MSFS 2024. The background EFB host loads automatically during flight;
   you do not need to open the toolbar panel unless you want to inspect status or
   use the fallback mode. Do not copy `MSFS2024-FDR.exe` into `Community`.

Native ATC: the same panel now registers JS_LISTENER_ATC and posts ATCDialogLine
events to /atc/messages. Known string/object text fields are extracted; the raw
payload is retained when the undocumented event shape cannot be decoded. A bounded
queue retries network failures; IDs suppress retries and capture timestamps reject
messages queued before the current recording. No ATC options are selected.
Default ATC and FSHud share replay history, retaining their source identifiers.
ATC/COM states are polled through the recorder SimConnect connection once per second
only while recording an active MSFS24 flight. Optional unavailable fields are disabled
for that connection. The native listener payload still needs in-simulator validation.


## Read-only native checklists

The bridge registers `JS_LISTENER_CHECKLIST` and reads checklists through the
MSFS 2024 EFB pull API (`GET_CHECKLIST_GROUPS` and `GET_CHECKLIST_PAGE`,
including nested checkpoint blocks via `aChildren`) while keeping compatibility
with legacy Coherent `ChecklistWholeData`, `ChecklistCompletion` and
`ChecklistEvaluation` events. It never sends checklist control events.
The normalized schema-1 snapshot is posted to the loopback `/checklists/state`
endpoint. Only changed states are stored in `trip_checklists` with recording time.
The Checklists tab provides a dropdown and a read-only checklist; unknown completion
is distinct from an explicitly unchecked item. Seeking restores historical state.
Native names are supplied by the simulator; proprietary add-on checklists that do
not expose MSFS checklist XML may not be available. Payload shapes are covered by
fixtures; a live simulator session is still required to verify every aircraft's
checklist payload.

SDK: https://docs.flightsimulator.com/msfs2024/retail/programming-apis/javascript/coherent-listeners/js_listener_checklist/
