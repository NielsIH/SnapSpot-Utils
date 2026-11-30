# SnapSpot Utilities Suite

**Desktop tools and CLI utilities for advanced SnapSpot data operations**

Version 1.0.0 | [Documentation](docs/) | [Changelog](CHANGELOG.md) | [SnapSpot Main App](https://github.com/NielsIH/SnapSpot)

---

## Overview

SnapSpot Utilities is a suite for advanced operations on SnapSpot data. It combines browser-based desktop tools (no installation, no build step) with a Node.js CLI for batch operations that need direct file system access. Both complement the main SnapSpot PWA.

All tools share the same core: transformation math in `core/`, SnapSpot format handling in `core/formats/`, and the synced SnapSpot libraries in `lib/`.

### Browser Tools

Start the suite with `START.bat` / `start.sh`, or serve the repo and open [index.html](index.html).

| Tool | Description | Status |
|------|-------------|--------|
| ⚙️ [Configuration](tools/config/index.html) | Save default export, photo, output, and organizer paths in the browser (localStorage); export/import config as JSON. | ✅ Available |
| 🗺️ [Map Migrator](tools/map-migrator/index.html) | Transform marker coordinates between maps using reference point alignment (Replace and Merge modes). | ✅ Available |
| 📸 [Photo Finder](tools/photo-finder-ui/index.html) | Generate the Photo Finder CLI command and view its report/log in the browser. | ✅ Available |
| 📦 [Organizer](tools/organizer-ui/index.html) | Generate the Organizer CLI command to build archives with export and original photos. | ✅ Available |
| 🧪 [Test Runner](tests/test-runner.html) | Run all browser test suites (97 tests). | ✅ Available |
| 🔄 Format Converter | Export to GeoJSON, CSV, KML. | ⏳ Planned |
| ⚡ Batch Processor | Bulk operations on multiple maps. | ⏳ Planned |
| 📊 Data Analyzer | Statistics and visualizations. | ⏳ Planned |

#### 🗺️ Map Migrator
Transform marker coordinates from one map to another using reference point alignment. Perfect for:
- Upgrading to higher-resolution maps
- Migrating to updated floor plans
- Moving markers between different scans of the same location
- **Merging markers** from multiple exports onto the same map

**Two Migration Modes:**
- **Replace Mode:** Target is an image → Creates new export with transformed markers
- **Merge Mode:** Target is an export → Intelligently merges transformed markers with existing markers

**Duplicate Detection in Merge Mode (Optional):**
- **Default:** Add all as new (no duplicate detection)
- **Smart Detection:** Cascading strategy (photos → labels → coordinates)
- **Photo Filenames:** Match markers by 70%+ shared photo filenames
- **Label/Description:** Match markers by text (case-insensitive)
- **Coordinates:** Match within tolerance based on transformation quality (RMSE × 2.5)

### CLI Tools

Batch tools that need file system access (photo search, archive creation). Setup and shared utilities: [cli/README.md](cli/README.md).

| Tool | Description | Status |
|------|-------------|--------|
| 📸 [Photo Finder](cli/tools/photo-finder/README.md) | Read-only scan for original photos referenced in an export; reports missing photos and writes manifests/logs. | ✅ Complete |
| 📦 [Organizer](cli/tools/organizer/README.md) | Copy export and photos into an archive (`by-map`, `by-marker`, `by-date`, `categorized`, `flat`), optionally with an `index.html`. | 🔄 Implemented, testing pending |
| 🔄 Export Transformer | Universal selection/action tool for exports (remove photos, extract photos, rename, set metadata). | ⏳ Planned (Phase 7C) |

---

## Requirements

### Desktop & Browser
- **Desktop/Laptop Computer** with 1280px+ screen width
- **Mouse and Keyboard** (touch input not supported)
- **Modern Web Browser:**
  - Chrome/Edge 90+
  - Firefox 88+
  - Safari 14+
- **Node.js or Python** to serve the files locally (see [Quick Start](#quick-start)); ES modules do not work over `file://`

### Command Line
- **Node.js 18+** ([download](https://nodejs.org/))
- Dependencies are installed with `npm install` inside `cli/`

### Usage Context
These are **desktop-only** tools designed for occasional workstation use. For day-to-day field operations, use the main SnapSpot PWA on mobile devices.

---

## Quick Start

### 1. Get the code

```bash
git clone https://github.com/NielsIH/SnapSpot-Utils.git
cd SnapSpot-Utils
```

There are no packaged release archives yet, so run from the cloned folder (or download the ZIP from GitHub).

### 2. Launch the browser tools (one-click)

- **Windows:** Double-click `START.bat`
- **Mac/Linux:** Run `./start.sh` (may need `chmod +x start.sh` first)

The launcher:
- Auto-detects Node.js or Python on your system
- Starts a local HTTP server on port 8081 (port 8080 would collide with the main SnapSpot PWA service worker)
- Waits until the server responds, then opens `http://localhost:8081` in a **new browser window** (falls back to a normal tab if your default browser cannot be resolved)
- Shows a clear error message if neither runtime is installed

### 3. Alternative: start a server manually

```bash
# Node.js
npx http-server -p 8081 --cors

# OR Python
python -m http.server 8081

# Then open http://localhost:8081
```

A server is required because the tools use ES modules, which browsers refuse to load over `file://`.

### 4. Set up the CLI tools (optional)

The CLI tools are separate from the browser launcher and need Node.js 18+:

```bash
cd cli
npm install
npm run photo-finder   # or: npm run organizer
```

See [cli/README.md](cli/README.md) for all tools and options.

**📘 Full guide:** [docs/RUNNING_LOCALLY.md](docs/RUNNING_LOCALLY.md)

---

## Using Map Migrator

1. **Export from SnapSpot**
   - Open SnapSpot PWA
   - Navigate to Settings → Export Data
   - Export map with markers you want to migrate

2. **Launch Map Migrator**
   - Select the Map Migrator tile in the launcher (or open `http://localhost:8081/tools/map-migrator/index.html`)

3. **Load Files**
   - Drag your SnapSpot export JSON to "Source Map"
   - Drag your target to "Target Map":
     - **Image file** (.jpg, .png, .webp) for Replace Mode
     - **SnapSpot export** (.json) for Merge Mode

4. **Select Reference Points**
   - Click corresponding locations on both maps (minimum 3 pairs)
   - Choose clear features like corners or fixtures

5. **Calculate & Preview**
   - Click "Calculate Transformation"
   - Review metrics (RMSE, scale, rotation)
   - Click "Preview" to see transformed marker positions

6. **Generate Export**
   - Click "Generate Export"
   - **Replace Mode:** Downloads new export with transformed markers
   - **Merge Mode:** 
     1. Choose merge strategy (add all new, by label, by coordinates, or both)
     2. Preview merge statistics showing how many markers will be added vs merged
     3. Download merged export
   - Download the migrated/merged JSON file

7. **Import to SnapSpot**
   - Open SnapSpot PWA
   - Navigate to Settings → Import Data
   - Import the migrated/merged file

---

## Architecture

```
snapspot-utils/
├── START.bat               # Windows launcher script
├── start.sh                # Mac/Linux launcher script
├── index.html              # Tool selector page
├── shared/                 # Reusable browser components
│   ├── styles/             # CSS variables and common styles
│   ├── utils/              # Canvas, file loader, config manager
│   └── test-framework.js   # Browser test runner infrastructure
├── core/                   # Utilities-specific business logic
│   ├── transformation/     # Coordinate math (affine transforms, validation)
│   └── formats/snapspot/   # Export parser, writer, validator
├── lib/                    # Shared SnapSpot libraries (synced from main repo)
│   ├── snapspot-data/      # Data operations (parse, write, validate, merge, split)
│   ├── snapspot-image/     # Image utilities (conversion, hashing)
│   └── snapspot-storage/   # Storage integration
├── cli/                    # Node.js CLI suite
│   ├── shared/             # CLI helpers (file finder, export I/O, reports)
│   └── tools/              # photo-finder, organizer
├── tools/                  # Browser tools
│   ├── config/             # Path configuration (localStorage)
│   ├── map-migrator/       # Map migration tool
│   ├── photo-finder-ui/    # Photo Finder command builder
│   └── organizer-ui/       # Organizer command builder
├── tests/                  # Combined browser test runner
└── docs/                   # Documentation
```

**Design Principles:**
- **Modular:** Clean separation between tools and core logic
- **Zero Duplication:** Browser tools and CLI tools both wrap the same `lib/` modules
- **Privacy-First:** All processing in-browser or on your machine, no data uploaded
- **Standalone:** No build process, just open HTML files
- **Extensible:** Easy to add new tools and formats

---

## lib/ Directory Sync

The `lib/` directory contains shared code libraries synced from the [main SnapSpot repository](https://github.com/NielsIH/SnapSpot). These libraries handle data parsing, image processing, and storage operations.

**Sync Status:**
- **Last Sync:** 2026-11-30 (main @ `ff88428`; lib content last changed in `940b06e`, 2026-06-17)
- **Source Commit:** [NielsIH/SnapSpot@main](https://github.com/NielsIH/SnapSpot)
- **Sync Method:** Manual copy
- **Export formats:** v1.1, v1.2 and v1.3 (incl. metadata definitions/values and marker type definitions)

**When to Sync:**
- Bug fixes in data parsing or validation
- Schema changes to export format
- Image processing improvements
- New format support

For sync procedures, see [CONTRIBUTING.md](CONTRIBUTING.md#syncing-lib-from-main-snapspot-repo).

---

## Documentation

### For Users
- **Running Locally:** [docs/RUNNING_LOCALLY.md](docs/RUNNING_LOCALLY.md)
- **Troubleshooting:** [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md)
- **Map Migrator walkthrough:** [Using Map Migrator](#using-map-migrator)
- **CLI tools:** [cli/README.md](cli/README.md)

### For Developers
- **Architecture:** [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
- **Technical Specs:** [docs/SPECIFICATIONS.md](docs/SPECIFICATIONS.md)
- **Implementation Plan:** [docs/IMPLEMENTATION.md](docs/IMPLEMENTATION.md)
- **Phase Workflow:** [docs/WORKFLOW.md](docs/WORKFLOW.md)
- **Testing Guide:** [docs/TESTING_GUIDE.md](docs/TESTING_GUIDE.md)
- **CSS System:** [docs/CSS_SYSTEM.md](docs/CSS_SYSTEM.md)

### Phase Documents
- **Phases 1-4:** [1](docs/IMPLEMENTATION_PHASE_1.md) · [2](docs/IMPLEMENTATION_PHASE_2.md) · [3](docs/IMPLEMENTATION_PHASE_3.md) · [4](docs/IMPLEMENTATION_PHASE_4.md)
- **Phase 5 (Migration Tool Logic):** [docs/IMPLEMENTATION_PHASE_5.md](docs/IMPLEMENTATION_PHASE_5.md)
- **Phase 6 (Testing & Polish):** [docs/IMPLEMENTATION_PHASE_6.md](docs/IMPLEMENTATION_PHASE_6.md)
- **Phase 7 (CLI overview):** [docs/IMPLEMENTATION_PHASE_7.md](docs/IMPLEMENTATION_PHASE_7.md)
  - [7A CLI Foundation](docs/PHASE_7A_CLI_FOUNDATION.md) · [7B Photo Finder](docs/PHASE_7B_PHOTO_FINDER.md) · [7C Export Transformer](docs/PHASE_7C_EXPORT_TRANSFORMER.md) · [7D Organizer](docs/PHASE_7D_ORGANIZER.md) · [7E Testing & Polish](docs/PHASE_7E_TESTING_POLISH.md)
- **Browser Configuration System:** [docs/PHASE_BROWSER_CONFIG.md](docs/PHASE_BROWSER_CONFIG.md)

---

## Troubleshooting

For detailed troubleshooting guidance, see the full [Troubleshooting Guide](docs/TROUBLESHOOTING.md).

### Quick Solutions for Common Issues

#### Wrong Page Loads (SnapSpot Main App Instead of Utilities)

**Problem:** When accessing `http://localhost:8081`, you see the main SnapSpot PWA instead of the utilities page.

**Quick Fix:** Use the launcher scripts (START.bat or start.sh) which automatically use port 8081 to avoid conflicts. See [Troubleshooting Guide](docs/TROUBLESHOOTING.md#wrong-page-loads-snapspot-main-app-instead-of-utilities) for alternative solutions.

#### Launcher Script Won't Start

**Problem:** START.bat or start.sh shows "No HTTP server found"

**Quick Fix:** Install Node.js from https://nodejs.org/ or Python from https://www.python.org/downloads/

#### File Won't Load

**Problem:** Drag-and-drop or file picker doesn't work

**Quick Fix:** 
1. Ensure you're using HTTP server (not opening files directly)
2. Check file type is correct (.json for exports, .jpg/.png for images)
3. See [Troubleshooting Guide](docs/TROUBLESHOOTING.md#file-loading-issues) for more solutions

---

## Development Status

| Phase | Scope | Status |
|-------|-------|--------|
| 1 | Core transformation (affine math, quality metrics) | ✅ Complete - 44 tests |
| 2 | SnapSpot format handlers (parser, writer, validator) | ✅ Complete - 22 tests |
| 3 | Shared utilities (canvas, file loader, CSS) | ✅ Complete - 27 tests |
| 4 | UI foundation (launcher, Map Migrator layout) | ✅ Complete |
| 5 | Map Migrator logic (replace/merge, duplicate detection, export) | 🔄 Implemented - manual testing pending |
| 6 | Map Migrator testing, polish, user guide | ⏳ Pending |
| 7A | CLI foundation & shared utilities | ✅ Complete |
| 7B | Photo Finder CLI | ✅ Complete |
| 7C | Export Transformer | ⏳ Planned |
| 7D | Organizer CLI | 🔄 Implemented - testing pending |
| 7E | CLI testing & polish | ⏳ Planned |
| — | Browser configuration system | ✅ Complete |

**Browser tests:** 97 passing (45 + 25 + 27)  
**CLI tests:** manual verification only; no automated CLI test suite yet

---

## Contributing

Contributions to SnapSpot Utilities are welcome! Please see [CONTRIBUTING.md](CONTRIBUTING.md) for detailed guidelines.

### Quick Guidelines

- **lib/ Directory:** Do not modify directly - synced from [main SnapSpot repo](https://github.com/NielsIH/SnapSpot)
- **CLI tools:** Keep them thin wrappers around `lib/`; see [cli/README.md](cli/README.md)
- **Code Style:** Follow JavaScript Standard Style (run `npm run lint:fix`)
- **Testing:** Add/update tests for new features (run `tests/test-runner.html`)
- **Documentation:** Update README.md and CHANGELOG.md for user-facing changes
- **Commit Format:** `type: description` (e.g., `feat: add new tool`, `fix: resolve parsing bug`)

### Development Workflow
1. Fork and clone repository
2. Create feature branch: `feature/my-new-tool`
3. Make changes and test thoroughly
4. Run `npm run lint:fix` and ensure all tests pass
5. Update documentation
6. Submit pull request

For details on:
- **lib/ sync procedure:** See [CONTRIBUTING.md#syncing-lib-from-main-snapspot-repo](CONTRIBUTING.md#syncing-lib-from-main-snapspot-repo)
- **Adding new tools:** See [CONTRIBUTING.md#adding-new-tools](CONTRIBUTING.md#adding-new-tools)
- **Release process:** See [CONTRIBUTING.md#release-process](CONTRIBUTING.md#release-process)

---

## Privacy & Security

- **No Server:** All processing happens in your browser (or locally via the CLI)
- **No Upload:** Your data never leaves your computer
- **No Tracking:** No analytics or telemetry
- **Local Only:** All files stay on your device

---

## License

MIT License - See [LICENSE](LICENSE) file for details.

This project uses the same license as the [main SnapSpot application](https://github.com/NielsIH/SnapSpot).

---

## Support

- **Issues:** [GitHub Issues](https://github.com/NielsIH/SnapSpot-Utils/issues)
- **Documentation:** [docs/](docs/)
- **Main SnapSpot App:** [github.com/NielsIH/SnapSpot](https://github.com/NielsIH/SnapSpot)

---

## Acknowledgments

Built to extend [SnapSpot](https://github.com/NielsIH/SnapSpot) - a Progressive Web App for photo mapping.
