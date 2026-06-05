# Phase 7C: Export Transformer — Universal Selection & Action Tool

**Status:** ⏳ PLANNED  
**Parent Phase:** Phase 7 - Node.js CLI Utilities  
**Duration:** 7 days (estimated, across 6 sub-phases with testing gates)  
**Dependencies:** Phase 7A complete (CLI Foundation established), Phase 7B complete (Photo Finder for filter integration)  
**Goal:** Build a universal, extensible browser-based tool for selecting markers/photos in SnapSpot exports and applying actions to the selection

---

## Design Philosophy

Instead of pre-defined "transform everything" operations, Export Transformer follows a **selection → action** model:

1. **Load** an export and visualize it (map + tree)
2. **Select** markers/photos using filters, map clicks, or manual checkboxes
3. **Act** on the selection (delete, remove photo data, extract photos, rename)

This mirrors how users actually work: *"Show me the markers Bob placed that I don't have photos for, and let me remove them."*

The architecture is **plugin-based** — adding a new filter or action is ~15–20 lines of code without touching the UI.

---

## What's NOT in scope

| Dropped from original design | Reason |
|---|---|
| Marker splitting | Creates stacked markers that SnapSpot PWA can't yet navigate. Revisit when PWA has stacked marker UI. |
| Full CLI with all flags | Browser UI is the primary interface. CLI exists only as a thin preset-runner for batch operations — it loads a preset JSON exported from the browser, no flag-based filter/action configuration. |
| Placeholder transforms (renameMap, removeMap, setCustomMetadata) | These become natural actions in the new model — no need for placeholders. |
| Format transformation to other apps | Future phase (7F+). Architecture supports it via plugin system. |

---

## UI Design: Three-Panel Layout

```
+==============================================================+
|  Export Transformer                            [Config] [?]  |
+==============================================================+
|  TOOLBAR: [Filters v] [Actions v]   12 markers . 5 selected  |
+------------+---------------------+----------------------------+
|  TREE      |                     |  DETAILS                   |
|            |                     |                            |
| [?] Export |    MAP VIEW         |  * "Front Entrance"        |
|  [?] Map   |    (pan/zoom)       |  ---------------------     |
|   [?] * A  |                     |  ID: a1b2c3d4-...          |
|   [x] * B  |    . = normal       |  Position: (345, 256)      |
|   [?] * C! |    (o) = selected   |  Created: 2026-05-12       |
|    [?] img |    o = filtered     |  Photos: 3                 |
|    [?] imgX|    (o!) = missing ! |                            |
|   [?] * D  |                     |  Photo status:             |
|   [x] * E  |    Click = select   |  V IMG_2401.jpg - 2.4 MB   |
|            |    Shift+click =    |  V IMG_2402.jpg - 1.8 MB   |
| Collapse   |      multi-select   |  X IMG_2403.jpg - missing  |
| all markers|    Hover = tooltip   |                            |
| by default |                     |                            |
+------------+---------------------+----------------------------+
```

### Panel 1: Tree (left column)

A collapsible hierarchical view of the export structure. **Markers are collapsed by default** — users expand them only when they need photo-level selection.

**What's shown at each level:**

| Level | Visible info | Always shown |
|---|---|---|
| **Export root** | Export name + date | Yes |
| **Map** | Map name, marker count, photo count | Yes |
| **Marker** | Description, photo count, date, status badge | Yes |
| **Photo** | Filename, file size, found/missing status | Only when marker expanded |

**Status badges on markers:**
- `!` — Has missing photos (from photo-finder integration)
- `clip` — Has photos but `imageData` was stripped (metadata-only)
- *(no badge)* — All photos present and embedded

**Status badges on photos:**
- `V` — Photo found on disk (photo-finder confirmed)
- `X` — Photo missing (not found by photo-finder)
- *(no badge)* — Status unknown (no photo-finder data loaded)

**Checkbox behavior:**
- Check a marker → selects the marker (not individual photos)
- Check the map → selects all markers
- Check the export → selects everything
- Photo-level checkboxes appear only when a marker is expanded, for granular photo actions

### Panel 2: Map (center)

Reuses `CanvasRenderer` from `tools/map-migrator/` (already handles pan/zoom, image rendering, marker drawing). Enhanced with:

- **Marker click** → select that marker in the tree
- **Shift+click** → add/remove from multi-selection
- **Hover** → tooltip with description + photo count + missing status
- **Visual states:**
  - Default: semi-transparent dot (primary color)
  - Filter match: brighter, slightly larger
  - Selected: blue filled circle with white border
  - Missing photos: red ring around the dot
  - Selected + missing: blue fill + red ring

### Panel 3: Details (right column)

Shows **technical properties** for the currently focused item. This is where IDs, coordinates, hashes, and other raw data live — keeping the tree clean.

| When selecting... | Details panel shows |
|---|---|
| **A marker** | ID, X/Y coordinates, createdDate (ISO), photo count, total photo size, photo status list |
| **A photo** | ID, filename, file size, imageHash, markerId, createdDate, file path on disk (if found) |
| **Nothing** | Export summary: version, sourceApp, timestamp, total markers, total photos, total size |

---

## Toolbar

### Filter Bar (collapsible)

```
+==============================================================+
| FILTERS  [Date Range v] [Text Search v] [Photo Status v] [+] |
+==============================================================+
| Date:  [2026-05-01]  to  [2026-05-31]    [Apply] [Clear]     |
| Text:  [Front              ] in [description v]               |
| Photo: [x] Missing  [ ] No photos  [ ] Has embedded data      |
| Source: [Run Photo-Finder...]  [Load Manifest...]  manifest.json |
|                                                              |
| > 12 of 45 markers match  [Select Matching] [+ Add to Sel.]  |
+==============================================================+
```

Active filters show a badge count. The `[+]` button is reserved for future custom filter plugins.

### Action Bar

```
+==============================================================+
| ACTIONS  [Delete Selected] [Remove Photo Data] [Extract...] [v]|
|          5 markers selected  .  12 photos affected            |
|          [x] Create backup before modifying                    |
+==============================================================+
```

Actions are disabled when no selection exists. Destructive actions (Delete) show a confirmation dialog with a summary of what will be removed.

---

## Plugin Architecture

Both filters and actions are defined as simple objects in a registry. Adding a new one requires no changes to the tree, map, or details panel.

### Filter Plugin Interface

```javascript
// Registry entry — add to filters.js
{
  id: 'dateRange',
  label: 'Date Range',
  icon: 'calendar',
  config: {
    from: { type: 'date', label: 'From', default: null },
    to:   { type: 'date', label: 'To',   default: null }
  },
  // Returns array of matching marker IDs
  apply(exportData, config) {
    return exportData.markers
      .filter(m => {
        const d = new Date(m.createdDate)
        if (config.from && d < new Date(config.from)) return false
        if (config.to   && d > new Date(config.to))   return false
        return true
      })
      .map(m => m.id)
  }
}
```

### Action Plugin Interface

```javascript
// Registry entry — add to actions.js
{
  id: 'deleteMarkers',
  label: 'Delete Selected Markers',
  icon: 'trash',
  requiresSelection: true,
  destructive: true,    // Shows confirmation dialog
  confirmMessage: (count) => `Delete ${count} markers and their photos?`,
  async execute(exportData, selection, options) {
    const ids = selection.selectedMarkerIds
    exportData.markers = exportData.markers.filter(m => !ids.has(m.id))
    exportData.photos  = exportData.photos.filter(p => !ids.has(p.markerId))
    return exportData
  }
}
```

### Built-in Filters (Phase 7C)

| Filter | Description |
|---|---|
| `dateRange` | Markers created within a date range |
| `textSearch` | Markers whose description/name contains a search string |
| `missingPhotos` | Markers with photos not found by photo-finder (uses internal manifest or loaded manifest file) |
| `noPhotos` | Markers with zero photos |
| `hasEmbeddedData` | Markers whose photos still have `imageData` (not yet stripped) |
| `noEmbeddedData` | Markers whose photos have had `imageData` removed (metadata-only) |

### Built-in Actions (Phase 7C)

| Action | Scope | Description |
|---|---|---|
| `deleteMarkers` | Selected markers | Remove markers and their photos from the export |
| `removePhotoData` | Selected markers' photos | Strip `imageData` property, keep metadata |
| `extractPhotos` | Selected markers' photos | Extract Base64 photos to JPEG files on disk |
| `renameMarkers` | Selected markers | Apply a rename template (e.g., prefix, suffix, find-replace) |

---

## Deliverables

### Browser UI (`tools/export-transformer/`)

- [ ] `tools/export-transformer/index.html` — Three-panel layout with map canvas, tree container, details panel
- [ ] `tools/export-transformer/ui-controller.js` — Main controller: file loading, selection state, panel coordination
- [ ] `tools/export-transformer/tree-view.js` — Recursive tree component (export -> map -> markers -> photos)
- [ ] `tools/export-transformer/map-view.js` — Map rendering with marker selection (wraps CanvasRenderer)
- [ ] `tools/export-transformer/details-panel.js` — Dynamic property display for selected items
- [ ] `tools/export-transformer/filters.js` — Filter plugin registry + UI generation
- [ ] `tools/export-transformer/actions.js` — Action plugin registry + execution engine
- [ ] `tools/export-transformer/selection.js` — Central selection state (pub/sub, set-based)
- [ ] `tools/export-transformer/photo-finder-integration.js` — Invoke photo-finder programmatically and parse internal manifest format
- [ ] `tools/export-transformer/styles.css` — Layout, tree styling, map container, details panel

### Shared Module

- [ ] `core/export-transformer/selection-engine.js` — Framework-agnostic selection + filter + action engine (no DOM, no Node.js specifics)
- [ ] `core/export-transformer/preset-format.js` — Preset JSON schema, serializer, and deserializer (shared by browser UI export and CLI import)

### CLI Tool (`cli/tools/export-transformer/`)

- [ ] `cli/tools/export-transformer/export-transformer.js` — Thin preset-runner (~100 lines): loads preset JSON, applies to export(s), supports glob patterns, `--dry-run`, `--backup`
- [ ] `cli/tools/export-transformer/README.md` — CLI usage and preset format reference

---

## Tasks

### 7C.1 Core Selection Engine (`core/export-transformer/`)

This is the framework-agnostic engine. No DOM, no Node.js specifics — pure JavaScript data operations. Runs in the browser but could be reused elsewhere.

- [ ] **`selection-engine.js` — SelectionState class:**
  - [ ] `selectedMarkerIds` — `Set<string>`, single source of truth
  - [ ] `selectedPhotoIds` — `Set<string>`, for granular photo actions
  - [ ] `subscribe(callback)` — Pub/sub for UI updates
  - [ ] `select(markerId)` / `deselect(markerId)` / `toggle(markerId)`
  - [ ] `selectAll(exportData)` / `clearAll()`
  - [ ] `selectByFilter(filter, config, exportData)` — Replace selection with filter results
  - [ ] `addByFilter(filter, config, exportData)` — Add filter results to existing selection
  - [ ] `removeByFilter(filter, config, exportData)` — Remove filter results from selection
  - [ ] `getSelectedMarkers(exportData)` — Returns full marker objects for selected IDs
  - [ ] `getSelectedPhotos(exportData)` — Returns full photo objects for selected IDs
  - [ ] `getSelectionStats(exportData)` — Counts, sizes, status summary

- [ ] **`selection-engine.js` — Filter registry:**
  - [ ] `registerFilter(filterPlugin)` — Add a filter to the registry
  - [ ] `getFilter(id)` — Retrieve a filter by ID
  - [ ] `listFilters()` — All registered filters with metadata
  - [ ] `applyFilter(id, config, exportData)` — Run a filter, return matching marker IDs
  - [ ] Filter plugins are plain objects: `{ id, label, icon, config, apply() }`

- [ ] **`selection-engine.js` — Action registry:**
  - [ ] `registerAction(actionPlugin)` — Add an action to the registry
  - [ ] `getAction(id)` — Retrieve an action by ID
  - [ ] `listActions()` — All registered actions with metadata
  - [ ] `executeAction(id, exportData, selection, options)` — Run an action, return modified export + report
  - [ ] Action plugins are plain objects: `{ id, label, icon, requiresSelection, destructive, execute() }`

- [ ] **Built-in filter implementations:**
  - [ ] `dateRange` — Filter markers by `createdDate` range
  - [ ] `textSearch` — Filter markers by substring in `description`
  - [ ] `missingPhotos` — Filter markers where photo-finder found missing photos
  - [ ] `noPhotos` — Filter markers with zero photos
  - [ ] `hasEmbeddedData` — Filter markers whose photos still have `imageData`
  - [ ] `noEmbeddedData` — Filter markers whose photos had `imageData` removed

- [ ] **Built-in action implementations:**
  - [ ] `deleteMarkers` — Remove selected markers and their photos from export
  - [ ] `removePhotoData` — Strip `imageData` from selected markers' photos (keep photo objects)
  - [ ] `extractPhotos` — Extract selected markers' photos to JPEG files on disk
  - [ ] `renameMarkers` — Apply find-replace or template to selected markers' descriptions

- [ ] **`missingPhotos` filter — photo-finder integration:**
  - [ ] Two data sources for the filter:
    - [ ] **Background invocation:** Call `findPhotosForExport()` from Photo Finder CLI programmatically, use the returned internal manifest (same API Organizer uses)
    - [ ] **Load existing manifest:** Accept a previously-saved Photo Finder manifest JSON file
  - [ ] Internal manifest format (from Photo Finder's `generateInternalManifest()`):
    - [ ] Per-photo record: `{ filename, markerId, markerNumber, mapName, foundPath, status }`
    - [ ] Status values: `'found'`, `'missing'`, `'duplicate'`
  - [ ] Build lookup: `filename -> { found, path, markerId }` for the filter to determine which markers have missing photos
  - [ ] When no manifest is loaded and no background invocation is run, the `missingPhotos` filter returns no results (unknown status)

### 7C.2 Browser UI — Layout & Shell

- [ ] **`index.html`:**
  - [ ] Three-column CSS grid layout (tree | map | details)
  - [ ] Collapsible filter bar at top
  - [ ] Action toolbar below filter bar
  - [ ] Desktop warning overlay (1280px minimum, per project convention)
  - [ ] File drop zone for export loading (reuse pattern from map-migrator)
  - [ ] File drop zone for photo-finder report loading
  - [ ] Canvas element for map view
  - [ ] Tree container div
  - [ ] Details container div
  - [ ] Modal for confirmation dialogs (delete, etc.)
  - [ ] Link to configuration page (`/tools/config/`)

### 7C.3 Browser UI — Tree View

- [ ] **`tree-view.js` — TreeView class:**
  - [ ] Render export -> map -> markers (collapsed) -> photos (hidden until expanded)
  - [ ] Checkbox at each level with tri-state (none / some / all selected)
  - [ ] Click marker in tree -> select it, scroll map to marker, update details
  - [ ] Click photo in tree -> select it, update details
  - [ ] Expand/collapse markers individually
  - [ ] "Expand all" / "Collapse all" buttons
  - [ ] Visual indicators: status badges, selected state, filter match highlight
  - [ ] Show marker count, photo count at map and export level
  - [ ] Virtual scrolling for large exports (500+ markers)

### 7C.4 Browser UI — Map View

- [ ] **`map-view.js` — MapView class (wraps CanvasRenderer):**
  - [ ] Load map image via `renderer.loadImage()`
  - [ ] Enable pan/zoom via `renderer.enablePanZoom()`
  - [ ] Draw markers as clickable dots with visual states:
    - [ ] Normal: semi-transparent primary color, 7px radius
    - [ ] Filter match: brighter, 9px radius
    - [ ] Selected: blue fill (#2563eb) with white border, 9px radius
    - [ ] Missing photos: red ring (#dc2626), 2px border
    - [ ] Selected + missing: blue fill + red ring
  - [ ] Click marker -> select (sync with tree + details)
  - [ ] Shift+click marker -> toggle in multi-selection
  - [ ] Hover marker -> tooltip: description, photo count, status
  - [ ] `onRedraw` callback for maintaining overlays during pan/zoom
  - [ ] Coordinate transformation (screen <-> world) via `renderer.screenToWorld()`

### 7C.5 Browser UI — Details Panel

- [ ] **`details-panel.js` — DetailsPanel class:**
  - [ ] When marker selected: show ID, x/y, createdDate, photo count, total photo size, photo status list
  - [ ] When photo selected: show ID, filename, fileSize, imageHash, markerId, createdDate, disk path (if found)
  - [ ] When nothing selected: show export summary (version, timestamp, counts, total size)
  - [ ] Copy-to-clipboard buttons for IDs and paths
  - [ ] Photo status list with found/missing indicators and file sizes

### 7C.6 Browser UI — Filter Bar

- [ ] Collapsible filter bar with active filter count badge
- [ ] Each filter renders its own config UI based on the plugin's `config` schema
- [ ] Date range: two date inputs
- [ ] Text search: text input + field selector dropdown
- [ ] Photo status: checkboxes for missing / no photos / has embedded data
- [ ] Photo-finder integration in filter bar:
    - [ ] "Run Photo-Finder" button — invokes Photo Finder CLI programmatically in the background
    - [ ] Shows progress while running (photo count, found/missing)
    - [ ] "Load Manifest" button — accepts a previously-saved Photo Finder manifest JSON file via drag-drop or file picker
    - [ ] Shows loaded manifest filename and summary (e.g., "manifest.json — 95 found, 5 missing")
    - [ ] `missingPhotos` filter becomes active once manifest data is available
- [ ] "Select Matching" button — replaces selection with filtered markers
- [ ] "+ Add to Selection" button — adds filtered markers to current selection
- [ ] Clear all filters button
- [ ] Results count: "12 of 45 markers match"

### 7C.7 Browser UI — Action Bar

- [ ] Action buttons rendered from action registry
- [ ] Disabled state when no selection exists
- [ ] Selection summary: "5 markers selected . 12 photos affected"
- [ ] Backup checkbox (create .bak before modifying)
- [ ] Confirmation dialog for destructive actions (shows what will be removed)
- [ ] Success/error feedback after action execution
- [ ] Undo support (restore from backup)
- [ ] "Export Preset" button — downloads current filter + action configuration as a JSON preset file for CLI batch use

### 7C.8 Browser UI — Integration & Polish

- [ ] **Configuration integration:**
  - [ ] Load paths from `config-manager.js` on page load
  - [ ] Pre-populate export directory for file picker
  - [ ] Pre-populate photo extraction output directory
  - [ ] Show "Configure paths" notice if incomplete
  - [ ] Link to config page

- [ ] **Photo-finder integration:**
  - [ ] "Run Photo-Finder" triggers background invocation of Photo Finder CLI via `findPhotosForExport()`
  - [ ] Photo search directory pre-populated from config (`paths.photosDir`)
  - [ ] Progress feedback during search (e.g., "Scanning 1,247 files... 45/50 photos found")
  - [ ] On completion: internal manifest populates the `missingPhotos` filter data
  - [ ] "Load Manifest" accepts drag-drop or file picker for an existing manifest JSON
  - [ ] Manifest summary shown: total photos, found, missing, duplicate counts
  - [ ] Visual indicators update on map (red rings) and tree (warning badges) immediately

- [ ] **Export save workflow:**
  - [ ] "Save Export" button writes modified export via `lib/snapspot-data/writer.js`
  - [ ] Auto-creates `.bak` backup before overwriting
  - [ ] Download modified export as new file (browser download)
  - [ ] Validation before save

- [ ] **Styling (`styles.css`):**
  - [ ] Follow `shared/styles/variables.css` design tokens
  - [ ] Follow `shared/styles/common.css` component patterns
  - [ ] Three-column grid: `250px 1fr 300px` at 1280px+
  - [ ] Tree indentation with guide lines
  - [ ] Map container with proper aspect ratio
  - [ ] Details panel with property grid layout
  - [ ] Filter bar with horizontal form layout
  - [ ] Responsive collapse to stacked layout below 1280px (with warning)
  - [ ] Transition animations for selection state changes

### 7C.9 Documentation & Testing

- [ ] **Unit tests (`core/export-transformer/__tests__/`):**
  - [ ] `test-runner.html` — Copy from `shared/test-runner-template.html`, update title
  - [ ] `tests.js` — Import from `../../../shared/test-framework.js`, use `assert` API (`equal`, `closeTo`, `throws`, `isTrue`, `isFalse`, `isNull`)
  - [ ] Follow the `shared/test-template.js` pattern: named suites with `{ name, tests: [{ name, run() }] }`
  - [ ] Selection state operations (select, deselect, toggle, selectAll, clearAll)
  - [ ] Filter registration and application (all 6 built-in filters)
  - [ ] Action registration and execution (all 4 built-in actions)
  - [ ] Filter AND combination logic
  - [ ] Action chaining (sequential execution)
  - [ ] Photo-finder integration (background invocation returns correct manifest)
  - [ ] Photo-finder integration (loading existing manifest JSON)
  - [ ] Selection stats calculation
  - [ ] Plugin registration (custom filter/action)

- [ ] **Integration tests:**
  - [ ] Load real export, apply dateRange filter, verify correct markers selected
  - [ ] Load real export, apply missingPhotos filter with report, verify indicators
  - [ ] Chain: filter -> deleteMarkers -> verify export valid after save

- [ ] **Manual testing (Browser UI):**
  - [ ] Export load and tree rendering
  - [ ] Map marker rendering with all visual states
  - [ ] Click/Shift+click selection sync (tree <-> map <-> details)
  - [ ] Filter application and visual feedback
  - [ ] Photo-finder report loading
  - [ ] Action execution with confirmation
  - [ ] Export save and backup creation
  - [ ] Configuration pre-population
  - [ ] Responsive layout at 1280px and 1920px

### 7C.10 CLI Preset Runner (`cli/tools/export-transformer/`)

The CLI is a thin wrapper (~100 lines) that takes a preset JSON (exported from the browser UI) and applies it to one or more export files. No flag-based filter/action configuration — all logic lives in the shared engine.

- [ ] **`export-transformer.js`:**
  - [ ] `--export <path|pattern>` — Export file(s) to transform (supports glob)
  - [ ] `--preset <path>` — Preset JSON file (exported from browser UI's "Export Preset" button)
  - [ ] `--backup` — Create .bak before modifying each file
  - [ ] `--dry-run` — Preview only, show what would change
  - [ ] `--output <dir>` — Save modified exports to different directory
  - [ ] Imports `core/export-transformer/selection-engine.js` and `core/export-transformer/preset-format.js`
  - [ ] Imports `cli/shared/export-loader.js`, `export-writer.js`, `report-generator.js`
  - [ ] Workflow: load preset → for each export file → apply filters → apply actions → save → report

- [ ] **`preset-format.js` (shared module):**
  - [ ] JSON schema for preset files
  - [ ] `serializePreset(filters, actions, options)` — Browser UI calls this to generate the preset JSON
  - [ ] `deserializePreset(json)` — CLI calls this to parse and validate a preset file
  - [ ] Preset JSON structure:
    ```json
    {
      "version": "1.0",
      "filters": [
        { "id": "missingPhotos", "config": { "manifest": "./manifest.json" } },
        { "id": "dateRange", "config": { "from": "2026-05-01", "to": "2026-05-31" } }
      ],
      "actions": [
        { "id": "deleteMarkers" },
        { "id": "removePhotoData" }
      ],
      "options": { "backup": true }
    }
    ```

- [ ] **`README.md` (CLI tool):**
  - [ ] How to export a preset from the browser UI
  - [ ] CLI usage with examples
  - [ ] Preset JSON format reference
  - [ ] Batch processing examples

---

## Implementation Order & Testing Gates

> **Critical rule:** Do NOT proceed to the next sub-phase until the current sub-phase passes all its tests. Each gate requires manual verification before continuing.

### Sub-Phase 7C-A: Core Engine & Unit Tests *(~1 day)*

**Builds:** `core/export-transformer/selection-engine.js`, all filter/action plugins, photo-finder manifest parser, unit test runner.

**Files created:**
- `core/export-transformer/selection-engine.js`
- `core/export-transformer/__tests__/test-runner.html` (copy from `shared/test-runner-template.html`)
- `core/export-transformer/__tests__/tests.js` (using `shared/test-framework.js` assert API)

**What should work at this gate:**
- SelectionState: select, deselect, toggle, selectAll, clearAll
- All 6 filter plugins return correct marker IDs for given inputs
- All 4 action plugins modify export data correctly
- Filter AND combination returns intersection
- Action chaining works sequentially
- Photo-finder manifest JSON parsed correctly into lookup map
- Plugin registration works (can add custom filter/action at runtime)

**How to test (automated):**
- Run `core/export-transformer/__tests__/test-runner.html` in browser (uses `shared/test-framework.js` — `TestRunner`, `assert.equal`, `assert.closeTo`, `assert.throws`, etc.)
- Test file imports from `'../../../shared/test-framework.js'` (standard pattern per `shared/test-template.js`)
- All unit tests must pass (0 failures)
- Test with mock export data: 10 markers with varied dates, descriptions, photo counts, imageData states

**How to test (manual):**
- Feed the `missingPhotos` filter a mock manifest with known missing/found photos, verify it identifies the correct markers
- Run `deleteMarkers` action, verify export still passes `lib/snapspot-data/validator.js` after modification
- Run `removePhotoData`, verify `imageData` is `undefined` but all other photo properties remain

> **⛔ GATE 7C-A: All unit tests pass + manual verification of filter/action correctness. Do not proceed to 7C-B until this gate is cleared.**

---

### Sub-Phase 7C-B: Shell + Tree View + Details Panel *(~1.5 days)*

**Builds:** `index.html` layout shell, `tree-view.js`, `details-panel.js`, `selection.js` (wires SelectionState to DOM).

**Files created:**
- `tools/export-transformer/index.html`
- `tools/export-transformer/ui-controller.js` (partial: file loading + tree wiring)
- `tools/export-transformer/tree-view.js`
- `tools/export-transformer/details-panel.js`
- `tools/export-transformer/selection.js`
- `tools/export-transformer/styles.css` (partial: layout + tree + details)

**What should work at this gate:**
- Load a real export JSON via drag-drop or file picker
- Tree renders: Export → Map → Markers (collapsed) → Photos (expand to see)
- Expand/collapse individual markers
- "Expand All" / "Collapse All" buttons
- Check a marker → selection count badge updates
- Check the map → all markers selected
- Check the export → everything selected
- Tri-state checkboxes (none/some/all)
- Click a marker in tree → details panel shows: ID, x/y, createdDate, photo count, sizes
- Click a photo in tree → details panel shows: ID, filename, fileSize, imageHash, markerId
- Nothing selected → details shows export summary (version, counts, total size)
- Copy-to-clipboard works for IDs and paths
- Status badges appear correctly (! for missing photos, clip for no-embedded-data)

**How to test (manual):**
1. Load your real `Kaart Caestert` export — verify tree shows correct marker count and all descriptions
2. Load a small export (5 markers) — verify all markers visible and expandable
3. Load a large export (200+ markers) — verify performance, virtual scrolling if needed
4. Expand 3 different markers — verify photos shown with correct filenames and sizes
5. Check 2 markers, verify selection count says "2"
6. Click each marker — verify details panel updates with correct data
7. Copy a marker ID — paste in text editor, verify it matches

> **⛔ GATE 7C-B: Tree renders correctly for 3 exports of different sizes. Details panel shows correct data. Selection count updates correctly. No map yet — do not proceed to 7C-C until this gate is cleared.**

---

### Sub-Phase 7C-C: Map View + Selection Sync *(~1.5 days)*

**Builds:** `map-view.js` wrapping CanvasRenderer, two-way sync between map ↔ tree ↔ details.

**Files created/modified:**
- `tools/export-transformer/map-view.js`
- `tools/export-transformer/ui-controller.js` (map wiring + sync logic)
- `tools/export-transformer/styles.css` (map container)

**What should work at this gate:**
- Load export → map renders with markers at correct pixel positions
- Pan and zoom the map (via CanvasRenderer)
- Markers stay correctly positioned during pan/zoom (onRedraw callback)
- Click a marker on the map → tree scrolls to it and highlights, details update
- Shift+click markers → multi-select, both tree and map reflect selection
- Click a marker in tree → map pans/scrolls to center on that marker
- Check a marker in tree → map shows it as selected (blue fill)
- Hover a marker on map → tooltip with description + photo count
- All 4 visual states render correctly:
  - Normal: semi-transparent primary color dot
  - Filter match: brighter, larger dot (test by temporarily hardcoding a filter match)
  - Selected: blue fill (#2563eb) with white border
  - Missing photos: red ring (#dc2626), 2px border

**How to test (manual):**
1. Load your real export — verify markers appear at sensible positions on the map
2. Pan to a corner and zoom in — markers should track correctly
3. Click 5 different markers on the map — verify tree highlights each one
4. Shift+click 3 markers — verify all 3 show as selected in both tree and map
5. Click a marker in the tree — verify map centers on it
6. Test densely clustered markers — verify you can still click individual markers
7. Test marker near map edges — verify click detection works at boundaries

> **⛔ GATE 7C-C (highest risk): Map markers render correctly at all zoom levels. Click selection syncs bidirectionally between map and tree. All 4 visual states render correctly. Test with exports that have clustered markers and edge-positioned markers. Do not proceed to 7C-D until this gate is cleared.**

---

### Sub-Phase 7C-D: Filter Bar + Photo-Finder Integration *(~1 day)*

**Builds:** Filter bar UI (auto-generated from plugin configs), wire filters to SelectionState, photo-finder background invocation + manifest loading.

**Files created/modified:**
- `tools/export-transformer/filters.js` (filter UI generation)
- `tools/export-transformer/photo-finder-integration.js`
- `tools/export-transformer/ui-controller.js` (filter wiring)
- `tools/export-transformer/index.html` (filter bar markup)
- `tools/export-transformer/styles.css` (filter bar)

**What should work at this gate:**
- Filter bar renders with all 6 filters, each showing its config UI from plugin schema
- Date range: two date inputs, "Apply" filters markers, "Clear" resets
- Text search: type "Front", matching markers highlighted on map + tree
- "No Photos" checkbox → markers with 0 photos highlighted
- "Has Embedded Data" checkbox → markers with imageData highlighted
- Photo-finder "Run" button:
  - Prompts for search directory (pre-filled from config)
  - Shows progress while scanning
  - On completion: missing-photo markers get red rings on map, warning badges in tree
  - Filter summary updates: "X of Y markers have missing photos"
- Photo-finder "Load Manifest": drag-drop a JSON manifest, same result as running
- "Select Matching" → replaces current selection with filter results
- "+ Add to Selection" → adds filter results to existing selection
- Filter combination: date + text + missing photos → AND logic, intersection shown
- Result count always visible: "12 of 45 markers match"

**How to test (manual):**
1. Apply date range filter — manually verify 2-3 markers match/don't match
2. Apply text search — type a description you know exists, verify only that marker highlighted
3. Apply "No Photos" filter — verify markers with 0 photos are the ones highlighted
4. Run Photo-Finder on your real export with your real photos directory:
   - Verify found/missing counts look reasonable
   - Manually check 2-3 markers marked as "missing" — are their photos actually missing?
   - Manually check 2-3 markers marked as "found" — are their photos actually on disk?
5. Load a saved manifest JSON — verify same result
6. Combine date + text + missing filters — verify intersection is correct
7. "Select Matching" then "Add to Selection" with another filter — verify cumulative selection

> **⛔ GATE 7C-D: All 6 filters work individually. Photo-Finder integration works (both run and load manifest). Filter combinations produce correct AND results. "Select Matching" and "Add to Selection" both work. Do not proceed to 7C-E until this gate is cleared.**

---

### Sub-Phase 7C-E: Action Bar + Save Workflow *(~1 day)*

**Builds:** Action bar UI, confirmation dialogs, action execution pipeline, export save with backup, undo.

**Files created/modified:**
- `tools/export-transformer/actions.js` (action UI + execution)
- `tools/export-transformer/ui-controller.js` (action wiring, save workflow)
- `tools/export-transformer/index.html` (action bar, confirmation modal)
- `tools/export-transformer/styles.css` (action bar, modal)

**What should work at this gate:**
- Action buttons rendered from action registry, disabled when nothing selected
- Selection summary: "5 markers selected · 12 photos affected"
- Delete: confirmation dialog shows what will be removed → execute → markers gone from tree + map
- Remove Photo Data: confirmation → imageData stripped, metadata kept → verify in details panel
- Extract Photos: select output dir + scheme → JPEG files created → hash verification passes
- Rename Markers: apply find-replace → descriptions updated in tree + details
- Chain actions: filter → select → delete → save → reload → changes persisted
- "Save Export" button:
  - Auto-creates `.bak` backup before overwriting
  - Saves via `lib/snapspot-data/writer.js`
  - Validation before save (export must pass validator)
- "Download Export" button: download modified export as new file
- Undo: restore from `.bak`, tree + map revert to previous state
- Success/error feedback toast messages after each action

**How to test (manual):**
> **⚠️ Use COPIES of your real export files for this gate. Do not test on originals.**

1. **Full Workflow 1 (Primary Use Case):**
   - Load copy of `Kaart Caestert` export
   - Run Photo-Finder
   - Select all markers with missing photos
   - Delete them
   - Save
   - Reload → verify deleted markers are gone
   - Verify saved export passes validation

2. **Full Workflow 2 (Extract + Strip):**
   - Load copy of export
   - Select all markers
   - Extract photos → verify JPEG files created, open one to confirm it's valid
   - Remove photo data → verify imageData stripped in details panel
   - Save → verify file size significantly reduced
   - Reload → verify photo metadata remains (filename, hash, etc.)

3. **Undo test:**
   - Load export, delete 3 markers, save
   - Reload → deleted markers gone
   - Restore from .bak → reload → deleted markers back

4. **Rename test:**
   - Select 2 markers → rename "Front" → "Main"
   - Verify descriptions updated in tree + details
   - Save + reload → verify persisted

5. **Edge cases:**
   - Delete all markers → export should still be valid (empty markers array)
   - Extract photos to directory that doesn't exist → auto-create
   - Try to save without modifications → should be a no-op or warn

> **⛔ GATE 7C-E (full integration): All 5 example workflows from phase doc pass. Modified exports pass validation. Backup/undo works. Photos extract correctly with hash verification. This is the most important gate — do not proceed to 7C-F until all workflows pass.**

---

### Sub-Phase 7C-F: CLI Preset Runner + Polish *(~0.5 day)*

**Builds:** Thin CLI preset runner, preset format module, final CSS polish, launcher integration, lint pass.

**Files created/modified:**
- `core/export-transformer/preset-format.js`
- `cli/tools/export-transformer/export-transformer.js`
- `cli/tools/export-transformer/README.md`
- `tools/export-transformer/styles.css` (animations, edge cases)
- `index.html` (add Export Transformer tile to launcher)

**What should work at this gate:**
- "Export Preset" button in browser UI downloads a valid preset JSON
- CLI loads preset JSON and applies it to a single export file
- CLI supports glob patterns for batch processing
- `--dry-run` shows preview without modifying files
- `--backup` creates .bak before modifying
- CLI behavior matches browser UI behavior for the same preset
- All transitions smooth (selection changes, panel resizes, tree expand/collapse)
- Layout works at 1280px, 1440px, and 1920px without horizontal scroll
- Export Transformer tile added to the main launcher page (`index.html`)
- `npm run lint` passes with 0 errors on all new files

**How to test (manual):**
1. In browser UI: configure filters + actions → "Export Preset" → downloads `my-cleanup.json`
2. Run CLI: `node export-transformer.js --export "./exports/*.json" --preset ./my-cleanup.json --dry-run`
3. Verify dry-run output matches expectation
4. Run without `--dry-run` → verify all files modified correctly
5. Compare CLI output vs browser UI behavior for the same preset
6. Open launcher → Export Transformer tile visible and clickable
7. Resize browser between 1280px–1920px → layout adapts
8. `npm run lint` → 0 errors

> **⛔ GATE 7C-F (final): Preset export/import round-trips correctly. CLI batch processes multiple exports. Layout works at all supported widths. Launcher tile present. Lint passes. Phase 7C complete.**

---

## Testing Gates Summary

| Gate | Sub-Phase | Risk | Key Verification |
|---|---|---|---|
| **7C-A** | Core Engine | Low | All unit tests pass using `shared/test-framework.js`. Filters/actions correct on mock data. |
| **7C-B** | Tree + Details | Low | Tree renders for 3 export sizes. Selection count works. Details accurate. |
| **7C-C** | Map + Sync | **Medium** | Markers at correct positions. Click sync bidirectional. All visual states. |
| **7C-D** | Filters | Medium | All 6 filters work. Photo-finder integration works. Combinations correct. |
| **7C-E** | Actions + Save | **Medium** | All 5 workflows pass end-to-end. Backup/undo works. Validation passes. |
| **7C-F** | CLI + Polish | Low | Preset round-trip works. CLI batch processes exports. Layout + lint. |

**Testing framework:** All unit tests use the existing `shared/test-framework.js` (`TestRunner`, `assert` API). Test HTML runner uses `shared/test-runner-template.html`. Test files follow the pattern in `shared/test-template.js`.

**If a gate fails:** Fix issues within that sub-phase before proceeding. Do not accumulate bugs across sub-phases — the later the bug is found, the harder it is to trace.

---

## Acceptance Criteria

### Core Engine
- [ ] Selection state is the single source of truth; tree, map, and details all reflect it
- [ ] All 6 built-in filters work correctly
- [ ] All 4 built-in actions work correctly
- [ ] Filters combine with AND logic
- [ ] Actions chainable in sequence
- [ ] Plugin system works: adding a new filter/action requires no changes to selection engine

### Browser UI
- [ ] Export loads and tree renders correctly
- [ ] Map shows markers with correct visual states
- [ ] Click marker on map -> tree highlights, details update
- [ ] Check marker in tree -> map highlights, details update
- [ ] Filter bar generates correct filter config from plugin `config` schema
- [ ] "Select Matching" updates selection and all panels
- [ ] Photo-finder background invocation works and populates `missingPhotos` filter
- [ ] Existing manifest JSON can be loaded as alternative to background invocation
- [ ] Actions execute correctly with confirmation for destructive ones
- [ ] Export saves with backup
- [ ] Modified export passes validation
- [ ] Configuration paths pre-populate
- [ ] Layout works at 1280px+

### CLI Preset Runner
- [ ] "Export Preset" button in browser UI downloads valid preset JSON
- [ ] CLI loads preset and applies to single export correctly
- [ ] CLI supports glob patterns for batch processing
- [ ] `--dry-run` shows accurate preview
- [ ] `--backup` creates .bak before modifying
- [ ] Modified exports pass validation

### Photo Data Removal
- [ ] Strips only `imageData` property
- [ ] Photo objects remain with `id`, `filename`, `imageHash`, `markerId`, `createdDate`
- [ ] Export file size significantly reduced
- [ ] Export remains valid

### Photo Extraction
- [ ] Creates valid JPEG files from Base64 data
- [ ] Hash verification confirms extracted photos match original
- [ ] Organization schemes work: `by-map`, `by-marker-description`, `by-marker-number`, `flat`
- [ ] Marker numbers calculated correctly (chronological by `createdDate`)
- [ ] Filename filtering via photo-finder integration works

### Performance
- [ ] Load and render export with 500 markers: <2 seconds
- [ ] Apply filter on 500 markers: <50ms
- [ ] Tree expand/collapse 500 markers: <100ms
- [ ] Extract 100 photos: <10 seconds
- [ ] Memory usage: <500MB for 10K photos

---

## Example Workflows

### Workflow 1: Clean Up Merged Export (Primary Use Case)

**Scenario:** You merged exports from multiple field workers. You want to keep only markers placed by you (for which you have the source photos).

```
1. Open Export Transformer in browser
2. Load merged export: "Kaart Caestert 2026-06-03.json"
3. Click "Run Photo-Finder" — select the directory containing your source photos
   -> Photo Finder scans in background, finds 11 of 45 photo sets
   -> Map shows red rings around 34 markers with missing photos
   -> Tree shows ! badges on affected markers
   -> Filter summary: "34 of 45 markers have missing photos"
4. Click filter "Missing Photos" -> click "Select Matching"
   -> 34 of 45 markers selected (all the ones without source photos)
5. Review selection on map and in tree
6. Click "Delete Selected Markers"
7. Confirm: "Delete 34 markers and their photos?"
8. Save export as "Kaart Caestert (cleaned).json"
   -> Result: Export with only 11 markers — all your own work
```

### Workflow 2: Extract Photos Before Archiving

```
1. Load export
2. Select all markers (checkbox at export level)
3. Click "Extract Photos"
4. Choose output directory, scheme: "by-marker-description"
5. Execute -> photos extracted to organized folder structure
6. Click "Remove Photo Data" -> strips imageData, keeps metadata
7. Save export -> lightweight file for sharing, SnapSpot serves from local dir
```

### Workflow 3: Date-Based Cleanup

```
1. Load export
2. Set date filter: From 2026-05-01, To 2026-05-15
3. Click "Select Matching" -> old markers selected
4. Delete selected -> remove outdated work
```

### Workflow 4: Find Markers Without Photos

```
1. Load export
2. Click filter "No Photos"
3. Click "Select Matching" -> empty markers selected
4. Delete selected -> clean up markers that were never documented
```

### Workflow 5: Chain Multiple Actions

```
1. Load export
2. Select all markers (checkbox at export level)
3. Click "Extract Photos" -> choose output directory and scheme
4. Click "Remove Photo Data" -> strips imageData from all photos
5. Save export -> result: lightweight export + organized photo files
```

---

## Implementation Notes

### Selection State Architecture

```
                    SelectionState
                   (Set-based, pub/sub)
                   +-----------------+
                   | selectedMarkerIds|
                   | selectedPhotoIds |
                   | subscribers[]    |
                   +-------+---------+
                           | notify()
          +----------------+----------------+
          v                v                v
      TreeView         MapView        DetailsPanel
   (checkbox sync)  (dot colors)    (property display)
```

All three panels subscribe to the same `SelectionState` instance. When selection changes, all panels update. No panel directly modifies another panel's state.

### Tree Data Model

```javascript
// The tree renders this derived structure — built from exportData + selection + filter results
{
  type: 'export',
  label: 'Kaart Caestert (2026-06-03)',
  children: [{
    type: 'map',
    label: 'Kaart Caestert',
    markerCount: 45,
    photoCount: 112,
    children: [{
      type: 'marker',
      id: 'uuid-...',
      label: 'Front Entrance',
      photoCount: 3,
      date: '2026-05-12',
      status: 'ok',       // 'ok' | 'missing-photos' | 'no-embedded-data'
      selected: false,
      filtered: false,    // Matches active filter?
      children: [{
        type: 'photo',
        id: 'uuid-...',
        label: 'IMG_2401.jpg',
        size: '2.4 MB',
        status: 'found',  // 'found' | 'missing' | 'unknown'
        selected: false
      }, ...]
    }, ...]
  }]
}
```

### CanvasRenderer Reuse

The `CanvasRenderer` from `shared/utils/canvas-helpers.js` handles:
- Image loading and rendering
- Pan and zoom with mouse wheel + drag
- Coordinate transformation (screen <-> world)
- Redraw callbacks for overlays

The `MapView` class wraps it and adds:
- Marker drawing with visual states (color, size, ring)
- Click detection (distance from marker center)
- Tooltip on hover
- Selection sync with `SelectionState`

### Photo-Finder Integration

The Export Transformer integrates with Photo Finder in two ways:

**1. Background invocation (primary flow):**
- Calls `findPhotosForExport()` from the Photo Finder CLI programmatically
- Receives the internal manifest via `generateInternalManifest()` — the same API Organizer uses
- Photo search directory is pre-populated from config (`paths.photosDir`)
- Shows progress while scanning

**2. Load existing manifest (cached/offline flow):**
- User can load a previously-saved Photo Finder manifest JSON file
- Useful when photos are on an external drive that isn't currently connected
- Manifest captures the last-known state of photo locations

**Internal manifest format (from Photo Finder):**
```javascript
{
  export: { path, name, summary },
  search: { directories, options },
  results: { found: 95, missing: 5, duplicates: 2 },
  photos: [
    { filename: 'IMG_2401.jpg', markerId: 'uuid', status: 'found',
      foundPath: '/photos/2026-01/IMG_2401.jpg' },
    { filename: 'IMG_2403.jpg', markerId: 'uuid', status: 'missing',
      foundPath: null },
    // ...
  ]
}
```

This data feeds the `missingPhotos` filter and the visual indicators on map/tree.

### Directory Schemes (Photo Extraction)

- **`by-map`:** `output/MapName/photo-001.jpg`
- **`by-marker-description`:** `output/MapName/Front-Entrance/photo-001.jpg`
- **`by-marker-number`:** `output/MapName/marker-001/photo-001.jpg`
- **`flat`:** `output/photo-001.jpg` (hash suffix for collisions)

---

## Future Extensions (Post-7C)

The plugin architecture makes these straightforward:

- **New filters:** `hasDescription`, `photoCount` (range), `coordinateBounds` (map lasso), `customField`
- **New actions:** `mergeMarkers` (combine selected into one), `duplicateMarkers`, `setCustomMetadata`, `exportCSV`
- **Format transformation:** Add a `transformFormat` action that uses mapping files for CAD/FM app export
- **Marker splitting:** Revisit when SnapSpot PWA supports stacked marker UI (the action would be trivial to add to the plugin registry)

---

## Next Steps

After completing Phase 7C:
- Proceed to [Phase 7D: Organizer Tool](PHASE_7D_ORGANIZER.md)
- Photo extraction from Export Transformer can feed into Organizer for archival
