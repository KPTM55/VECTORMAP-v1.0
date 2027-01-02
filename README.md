# VectorMap

Precision mouse-movement and hand-input mapping workbench built with React, Vite, TypeScript, and Tailwind CSS. Design, record, and tune multi-segment motion maps in the browser—or install it offline as a PWA—and export a self-contained Windows `.bat` runner with relative mouse deltas, radial preset wheels, live tuning, and automatic HUD weapon detection.

## Features

- **Dual Mapping Modes**
  - **Dot-Graph Editor**: Place and drag nodes, adjust per-segment sensitivity and duration, randomize dots along a recorded path (up to 70 connected dots), mirror/reverse, and resize the full map without mutating node coordinates.
  - **Direct Mouse Recording**: Record raw hand movement paths, overlay them behind your dot graph, and smooth, mirror, or reverse samples.
- **22 Preloaded CS2 Weapon Presets**
  - Ready-to-use templates with tuned movement paths, speeds, and optional repeated-click intervals:
    `AK-47`, `M4A4`, `M4A1-S`, `FAMAS`, `Galil AR`, `AUG`, `SG 553`, `M249`, `PP-Bizon`, `P90`, `MP7`, `MP9`, `UMP-45`, `MAC-10`, `Desert Eagle`, `Glock-18`, `USP-S`, `P250`, `Five-SeveN`, `Tec-9`, `CZ75-Auto`, `Dual Berettas`.
- **7 Customizable Radial Preset Wheels**
  - Hold `1`–`6` or `Alt` to open an on-screen GTA-style radial selector with cursor/controller stick support and scroll-wheel wheel cycling:
    - **1** — CT Rifles (4)
    - **2** — SMGs (5)
    - **3** — Pistols (6)
    - **4** — T Rifles (3)
    - **5** — SMGs (No MP5/9) (5)
    - **6** — Pistols (No 5-7/G) (6)
    - **Alt** — Alt Rifles (8)
- **Self-Contained Windows Runner (`VectorMap_Runner.bat`)**
  - Exports a single CRLF polyglot `.bat` file (PowerShell 5.1 + inline Win32 C# 5) with **no installation, Node, Python, or AutoHotkey required**.
  - Uses relative mouse deltas so your physical hand movement continues to work naturally while holding the trigger key.
  - Always-on-top, click-through HUD popup notifications.
  - Live size (`0.05x` steps), playback speed, and repeated-click adjustments are immediately persisted back into the `.bat` file for the active preset.
  - Embeds a gzipped copy of the offline HTML editor (`VectorMap_Editor.html`) accessible directly from the runner.
- **HUD Weapon Detection & Background Auto-Switch**
  - **Manual check (`F8`)**: Reads the highlighted active weapon label using built-in Windows OCR with spelling-first fuzzy matching and 22 embedded weapon silhouettes as fallback.
  - **Background Auto-Switch (`F9`)**: Continuously polls the HUD in the background every ~0.55s and silently switches presets only when your equipped weapon changes. Automatically pauses while firing or inside a radial menu.
  - **DPI-aware capture**: Properly maps physical screen bounds at 125%/150%+ Windows display scaling and detects black frames (use **Borderless Windowed** mode if you see a black-frame alert).
  - **In-app & in-game region calibration**: Preview your scan box over a screenshot in the **Screen Detect (.bat)** panel (default region: `78%, 54% (22×36%)`), choose quick presets, fine-tune sliders, or press `Shift+F8` in Windows to drag-select a custom box.
- **Flexible Import / Export & Offline Support**
  - Export/import individual presets or full multi-preset backup bundles as JSON.
  - Export standalone **AutoHotkey v2** scripts.
  - Installable as a Progressive Web App (PWA) with `localStorage` persistence and offline indicator.

## Default Keybinds

All keybinds can be remapped in the **Inspector Panel** and carry over automatically when you export `VectorMap_Runner.bat`.

| Action | Default Key | Scope |
| --- | --- | --- |
| App ON / OFF (Pause) | `CapsLock` | Web app & `.bat` |
| Repeated Clicks (Auto-Tap) ON / OFF | `T` | Web app & `.bat` |
| Previous / Next Preset | `Z` / `X` | Web app & `.bat` |
| Edit / Live Test Mode | `M` | Web app |
| Reset Crosshair | `R` | Web app |
| Size Up / Down | `.` / `,` | Web app & `.bat` |
| Speed Up / Down | `'` / `;` | Web app & `.bat` |
| Screen Detect (check once) | `F8` | `.bat` |
| Calibrate Detect Region | `Shift + F8` | `.bat` |
| Background Auto-Switch ON / OFF | `F9` | `.bat` |
| Open Embedded Offline Editor | `P` | `.bat` |
| Exit Runner | `Home` | `.bat` |
| Open Radial Preset Wheels | Hold `1`–`6` or `Alt` | Web app & `.bat` |

### Canvas Controls (Editor)

- **Ctrl + Scroll**: Resize overall map scale
- **Scroll on segment**: Adjust segment sensitivity
- **Scroll / Shift + Drag**: Zoom / Pan canvas
- **Arrow Keys / Delete**: Nudge / Delete selected dot

## Using Screen Detect & Auto-Switch (`.bat`)

1. Run your game in **Borderless Windowed** or **Windowed** mode (exclusive fullscreen can return black frames to GDI screen capture).
2. In the **Screen Detect (.bat)** panel, optionally toggle **Auto-Switch on launch**, adjust the scan box, or remap `F8` / `F9`.
3. Export **`VectorMap_Runner.bat`** and double-click it on Windows 10/11.
4. Press **`F8`** anytime for an instant manual check (writes diagnostics to `VectorMap_DetectLog.txt`), or press **`F9`** to turn background Auto-Switch **ON/OFF** live.
5. Press **`Shift + F8`** to drag-select a custom HUD capture region (saved locally to `VectorMap_ScreenRegion.txt`).

## Development

### Prerequisites

- Node.js 18+ (20+ recommended)
- npm (or bun)

### Commands

```bash
# Install dependencies
npm install

# Start development server on port 3000
npm run dev

# Type-check with TypeScript
npm run lint

# Run unit tests (mapping, radial menus, screen detection & .bat generation)
npx tsx --test src/lib/mapping.test.ts src/lib/radialMenu.test.ts src/lib/screenDetect.test.ts

# Production build
npm run build

# Preview production build
npm run preview
