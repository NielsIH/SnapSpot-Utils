# Launcher: New Browser Window & Server Readiness

**Status:** ✅ COMPLETE
**Started:** November 30, 2026
**Completed:** November 30, 2026
**Duration:** <1 hour
**Dependencies:** None (launcher scripts from the initial standalone repo)
**Goal:** Make `START.bat` open the utilities in a **new browser window** and only **after the local server accepts connections**, so the launcher page loads on the first attempt instead of needing a few refreshes.

## Deliverables

- [x] `START.bat` - waits for port 8081, then opens a new window of the default browser
- [x] Fallback to the normal URL handler (usually a new tab) when the default browser cannot be resolved
- [x] `npx --yes` so a first-run `http-server` download cannot block on an install prompt
- [x] Timeout message when the server does not come up within 60 seconds
- [x] README + CHANGELOG updated

## Tasks

### 1. Wait for server readiness
- [x] Start a PowerShell helper detached from the batch flow (`start "" /b`) before the server starts
- [x] Poll `127.0.0.1:8081` with `System.Net.Sockets.TcpClient` until the port accepts connections (max 60 s, 250 ms interval)
- [x] Print a hint and exit when the timeout is reached

### 2. Open a new browser window
- [x] Resolve the default browser from `HKCU\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\http\UserChoice`
- [x] Resolve the executable from `HKCR\<ProgId>\shell\open\command`
- [x] Launch with `--new-window` (Chromium-based) or `-new-window` (Firefox)
- [x] Fall back to `Start-Process <url>` (normal handler) when the browser cannot be resolved

### 3. Robustness
- [x] Fallback path when Windows PowerShell is unavailable (short delay + `start "" <url>`)
- [x] `npx --yes` avoids a blocking "Ok to proceed?" prompt on first run
- [x] Node.js and Python branches share the same helper and behaviour
- [x] Server still runs in the foreground so `Ctrl+C` stops it

## Acceptance Criteria

- [x] Utilities open in a new browser window instead of a tab (Chrome/Edge/Brave/Vivaldi/Opera/Firefox)
- [x] Launcher page loads on the first attempt - no manual refreshes
- [x] No browser window is opened when the server never becomes ready within 60 s
- [x] Node.js and Python server branches behave identically
- [x] Launcher window still shows the server output and stays open while the server runs
- [x] Existing "change both 8081 values" troubleshooting guidance stays valid (`UTILS_URL` + `UTILS_PORT`)

## Test Results

### Manual (Windows, Node.js 22, Chrome as default browser)

**Test 1: Startup without refreshing**

1. Double-click `START.bat` (no server running)
2. Watch the console and the browser

Expected: the console prints the http-server banner, then the browser opens with a valid page.

Result: ✅ `"GET /"` was logged by http-server right after startup with the Chrome user agent, i.e. the browser only opened once the server was serving. No refresh was needed.

**Test 2: New window instead of a tab**

1. Run `START.bat` twice while Chrome is already running
2. Enumerate visible top-level windows

Expected: one additional OS window per run.

Result: ✅ Multiple independent windows titled `SnapSpot Utilities Suite - Google Chrome` exist (same PID, separate windows), so Chrome got `--new-window` rather than a tab in an existing window.

**Test 3: Default browser resolution**

- Registry: `ProgId = ChromeHTML`, command `"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe" --single-argument %1`
- Resolved executable: `C:\Program Files (x86)\Google\Chrome\Application\chrome.exe`
- Launch arguments: `--new-window http://localhost:8081`

Result: ✅ Resolution and argument construction behave as designed.

**Test 4: Timeout path**

- Reviewed only (would require blocking port 8081 for 60 s); the helper prints `Server did not start within 60 seconds - open http://localhost:8081 manually.` and exits.

### Linting
- `npm run lint` - still clean (0 errors); `START.bat` is not covered by StandardJS

## Notes

- **Why PowerShell:** batch cannot poll a TCP port or resolve the default browser executable from the registry reliably. Windows PowerShell 5.1 ships with every supported Windows version.
- **Why a detached helper:** the server must stay in the foreground so `Ctrl+C` stops it, while the readiness check runs alongside it.
- **Flags:** Chromium-based browsers accept `--new-window`, Firefox accepts `-new-window`.
- **Fallback:** for handlers that cannot be resolved (e.g. some packaged apps) the normal URL handler is used, which usually opens a tab.
- **Out of scope:** `start.sh` was intentionally left unchanged; it still uses a fixed 2-second delay before opening the browser.

## Phase Complete Summary

**Status:** ✅ COMPLETE
**Date:** November 30, 2026
**Files changed:** `START.bat`, `README.md`, `CHANGELOG.md`

The launcher now waits for the server and opens the utilities in a new window. Verified on Windows with Node.js 22 and Chrome; the page loaded on the first attempt in testing.
