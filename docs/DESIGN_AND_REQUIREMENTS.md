# AmberRoll — Design & Requirements Document

> **Version:** 1.1  
> **App Display Name:** AmberRoll (`com.amberroll.app`)  
> **Platform:** iOS 17+ / iPadOS 17+ (Native SwiftUI, Core Image + Metal)  
> **Project:** `EditsM.xcodeproj`  
> **Status:** MVP Implemented & App Store Rebrand Complete

---

## 1. Overview & Vision

**EditsM** is a simple, focused iOS photo editor dedicated to **Kodak** and **classic analog film** aesthetics. Instead of overwhelming users with dozens of complex menus, EditsM delivers an effortless darkroom-inspired workflow:

1. **Import** a photo from your library.
2. **Apply** an authentic Kodak or analog film filter with instant live previews.
3. **Fine-tune** filter strength and subtle film traits (optional).
4. **Save or share** the finished image at full resolution.

### Design Principles
- **Simplicity First:** One clean editing canvas, zero account sign-in, zero clutter, zero third-party SDK bloat.
- **Color-Accurate Darkroom UI:** Deep neutral dark surfaces so film color casts, skin tones, and highlights are judged accurately without bright UI chrome skewing perception.
- **Instant Feedback:** Metal-backed Core Image rendering on a downscaled preview proxy keeps filter switching and slider dragging fluid at 60fps, while export renders at full native resolution.
- **100% On-Device & Private:** Every photo stays on the device; no uploads or network calls.

---

## 2. Functional Requirements

### FR-1: Photo Import & Management
- Users can pick any photo from their iOS Photo Library via SwiftUI `PhotosPicker` (`PhotosUI`), requiring no full-library permission dialog.
- When no photo is loaded, display a minimalist darkroom empty state with a single clear **Choose Photo** call to action.
- Users can replace/load a new photo at any time from the top toolbar.
- Original image orientation (EXIF) and aspect ratio are preserved throughout previewing and exporting.

### FR-2: Kodak & Film Style Filters
Users can browse and apply curated film presets organized into clear categories (`All`, `Kodak`, `Film`, `B&W`):

| ID | Preset Name | Category | Character & Visual Signature |
|---|---|---|---|
| `original` | **Original** | All | Unmodified source image |
| `kodak_portra_400` | **Portra 400** | Kodak | Warm natural skin tones, soft pastel highlights, gentle contrast, lifted shadows, fine grain |
| `kodak_gold_200` | **Gold 200** | Kodak | Sunny golden warmth, rich amber yellows & reds, nostalgic consumer-film glow |
| `kodak_ektar_100` | **Ektar 100** | Kodak | High saturation, punchy contrast, deep crisp skies, ultra-fine grain |
| `kodak_ultramax_400` | **Ultramax 400** | Kodak | Everyday warm punch, vivid midtones, slightly warm lifted shadows, medium grain |
| `kodak_trix_400` | **Tri-X 400** | Kodak, B&W | Classic high-contrast black & white, deep blacks, bright crisp highlights, tactile grain |
| `fuji_velvia_50` | **Velvia 50** | Film | Vivid slide-film look, lush emerald greens, deep blues, dramatic contrast |
| `fuji_superia_400` | **Superia 400** | Film | Subtle cool-green shadow cast, soft magenta midtones, everyday analog character |
| `cinestill_800t` | **CineStill 800T** | Film | Tungsten cool cyan/teal shadows with warm highlight halation bloom for night/neon shots |
| `ilford_hp5` | **Ilford HP5** | Film, B&W | Smooth, forgiving monochrome with wide midtone latitude and organic medium grain |
| `polaroid_600` | **Polaroid 600** | Film | Vintage instant-film fade, creamy warm highlights, lifted matte shadows, gentle vignette |

### FR-3: Live Filter Filmstrip
- Horizontal scrollable preset strip beneath the image canvas.
- Each preset tile renders a **real thumbnail preview of the user's current photo** (generated asynchronously at small thumbnail resolution) along with the film name and a subtle film-stock badge (e.g., `400`, `200`, `800T`, `B&W`).
- Category filter pills (`All`, `Kodak`, `Film`, `B&W`) let users quickly narrow down the filmstrip.
- Subtle haptic feedback on preset selection.

### FR-4: Filter Intensity, Fine-Tune & Compare
- **Filter Intensity Slider (0%–100%):** Defaults to `100%` when a preset is selected; smoothly blends between the original image and the full film look.
- **Optional Fine-Tune Controls:** Compact toggle between **Filters** and **Adjust** modes offering four essential sliders:
  - **Exposure** (`-1.5` to `+1.5` EV)
  - **Contrast** (`0.8` to `1.25`)
  - **Warmth** (`-1.0` to `+1.0`)
  - **Grain** (`0.0` to `1.0`, relative override on top of preset grain)
- **Before / After Compare:** Pressing and holding on the photo canvas temporarily displays the unmodified original with a minimal `ORIGINAL` pill overlay.
- **One-Tap Reset:** Quickly resets active preset and adjustments back to `Original`.

### FR-5: Full-Resolution Export & Sharing
- **Save to Photos:** Renders the active recipe onto the full-resolution source image off the main thread and saves it to the user's iOS Photo Library (`NSPhotoLibraryAddUsageDescription`), displaying a clean confirmation toast (or actionable error if permission is denied).
- **Share Sheet:** Native iOS share (`ShareLink` / share sheet) to AirDrop, Messages, Files, or Instagram directly from the editor.

---

## 3. Non-Functional Requirements

| Area | Requirement |
|---|---|
| **Performance** | Interactive preview updates within ~16–33ms using a max-1600px working preview proxy and a single shared Metal-backed `CIContext`. Full-resolution rendering runs off the main actor only during Save/Share. |
| **Memory** | Downscale thumbnails (~180px) and preview proxy (~1600px) using `CGImageSource` / efficient resizing so large 48MP ProRAW/HEIC photos do not cause OOM spikes. |
| **Concurrency** | Built cleanly for Swift's `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` and `SWIFT_APPROACHABLE_CONCURRENCY = YES` project settings. |
| **Compatibility** | Supports iPhone and iPad (`TARGETED_DEVICE_FAMILY = 1,2`), portrait & landscape layouts, Safe Areas, and Dynamic Type where practical. |
| **Dependencies** | Zero external dependencies — Apple frameworks only (`SwiftUI`, `PhotosUI`, `Photos`, `CoreImage`, `CoreImage.CIFilterBuiltins`, `UIKit`). |

---

## 4. Technical Architecture

### 4.1 Folder & Module Structure

`EditsM.xcodeproj` uses Xcode folder-synchronized target membership for `EditsM/`, so files organized into subfolders under `EditsM/` compile automatically into the `EditsM` target:

```text
EditsM/
├── EditsMApp.swift                  # App entry point & preferred dark color scheme
├── ContentView.swift                # Root container wiring EditorView
├── Models/
│   ├── FilmFilter.swift             # FilmFilterPreset, FilmCategory, FilmRecipe structs
│   └── EditAdjustments.swift        # User adjustment state (intensity, exposure, contrast, warmth, grain)
├── Engine/
│   ├── FilmFilterCatalog.swift      # Curated Kodak & classic film recipes
│   └── FilmFilterEngine.swift       # Metal-backed CIContext & Core Image processing pipeline
├── ViewModels/
│   └── PhotoEditorViewModel.swift   # @Observable state, async preview/thumbnail/export orchestration
└── Views/
    ├── EditorView.swift             # Main studio layout & toolbar
    ├── EmptyCanvasView.swift        # Minimal darkroom import prompt
    ├── CanvasPreviewView.swift      # Image stage with press-and-hold Original compare
    ├── FilterStripView.swift        # Category pills & live filmstrip thumbnail carousel
    └── AdjustmentsBarView.swift     # Intensity + Exposure/Contrast/Warmth/Grain sliders
```

### 4.2 Rendering Pipeline Data Flow

```mermaid
flowchart LR
    A["PhotosPicker Item"] --> B["Load Full-Res UIImage\n(Normalized Orientation)"]
    B --> C["Preview Proxy\n(Max 1600px)"]
    B --> D["Thumbnail Proxy\n(Max 180px)"]
    D --> E["FilmFilterEngine\n(Async Batch)"]
    E --> F["FilterStripView\nLive Thumbnails"]
    C --> G["FilmFilterEngine\n(Metal CIContext)"]
    H["Preset + Intensity\n+ Fine-Tune Sliders"] --> G
    G --> I["CanvasPreviewView"]
    B --> J["Full-Res Export\n(Background Task)"]
    H --> J
    J --> K["Save to Photos /\niOS Share Sheet"]
```

### 4.3 Core Image Film Emulation Pipeline

Each `FilmRecipe` is executed as a deterministic, composable `CoreImage` node graph on a single shared `CIContext(mtlDevice:)`:

1. **Base Exposure & Tone Normalization** — `CIExposureAdjust` + `CITemperatureAndTint` (white-balance warmth/tint shift for Kodak tungsten/daylight stocks).
2. **Film Characteristic Curve** — `CIToneCurve` (5-point S-curve controlling shadow toe / faded matte blacks, midtone contrast, and smooth highlight roll-off).
3. **Color Stock Matrix & Saturation** — `CIColorMatrix` (subtle RGB channel cross-talk for authentic Kodak golden highlights, Fuji green shadows, or CineStill cool cyan shadows) + `CIColorControls` + `CIVibrance` (or `CIPhotoEffectMono` / custom B&W channel mixer for Tri-X and Ilford HP5).
4. **Halation / Highlight Bloom (Optional)** — `CIBloom` blended gently into bright highlights (used notably for CineStill 800T and subtle Kodak Gold glow).
5. **Organic Film Grain** — `CIRandomGenerator` cropped to image extent, converted to monochrome noise, scaled appropriately relative to image resolution (so preview and full-res export share consistent perceived grain size!), and composited via `CISoftLightBlendMode` with controllable opacity.
6. **Optical Vignette** — `CIVignette` for natural lens/film-edge falloff (especially Polaroid 600 and Tri-X).
7. **Intensity Blend** — Cross-fade between original `CIImage` and filtered `CIImage` using the user's `intensity` (`0.0...1.0`), followed by fine-tune user adjustments (`exposure`, `contrast`, `warmth`, `grain`).

---

## 5. UI / UX Design

### 5.1 Visual System
- **Canvas Background:** `#0D0D0F` (deep darkroom charcoal)
- **Control Surface:** `#18181C` with subtle `1pt` hairlines (`white.opacity(0.08)`)
- **Primary Text:** `#F5F5F7`
- **Secondary Text:** `#8E8E93`
- **Brand Accent (Kodak Film Gold):** `#E8A838` (active preset border, slider tint, primary export highlight)
- **Typography:** SF Pro for clean labels, monospaced small-caps (`Font.system(..., design: .monospaced)`) for ISO / film codes (`400`, `200`, `800T`, `B&W`) evoking real 35mm film canisters.

### 5.2 Screen Layout (iPhone Portrait)

```text
┌─────────────────────────────────────┐
│  [Photo +]    EditsM    [Reset][Save]│  ← Compact dark top bar
├─────────────────────────────────────┤
│                                     │
│                                     │
│         ┌─────────────────┐         │
│         │                 │         │
│         │  Edited Photo   │         │  ← Hold anywhere to view Original
│         │    Canvas       │         │
│         │                 │         │
│         └─────────────────┘         │
│                                     │
├─────────────────────────────────────┤
│   Intensity ────────●───  85%       │  ← Contextual active slider
├─────────────────────────────────────┤
│  [All]  [Kodak]  [Film]  [B&W]      │  ← Category pills (in Filters mode)
│  ┌────┐ ┌────┐ ┌────┐ ┌────┐ ┌────┐ │
│  │Orig│ │Prta│ │Gold│ │Ektr│ │TriX│ │  ← Live photo preview filmstrip
│  └────┘ └────┘ └────┘ └────┘ └────┘ │
├─────────────────────────────────────┤
│       [ Filters ]   [ Adjust ]      │  ← Simple 2-tab mode switch
└─────────────────────────────────────┘
```

---

## 6. Feature Roadmap & Git Commit Plan

Per project convention, **each feature will be implemented, verified, and committed as one atomic commit on `main`** and pushed to the private `EditsM` GitHub repository:

| # | Feature | Scope | Planned Commit Message |
|---|---|---|---|
| 0 | Initial Scaffold | Existing Xcode SwiftUI template | `Initial Commit` *(done)* |
| 1 | Design & Repo Setup | Design & requirements doc + `.gitignore` + private GitHub remote | `docs: add design and requirements document and gitignore` |
| 2 | Photo Import & Editor Shell | Darkroom theme, empty state, `PhotosPicker` import, orientation normalization, responsive photo canvas | `feat: add darkroom editor shell and photo library import` |
| 3 | Core Image Film Engine | `FilmRecipe` model, Metal-backed `FilmFilterEngine`, resolution-independent grain, tone curve, color matrix, bloom, vignette | `feat: implement Core Image film filter engine` |
| 4 | Kodak & Film Presets + Filmstrip | Full 11-preset Kodak & classic film catalog, async live thumbnail generator, category pills, horizontal filmstrip UI | `feat: add Kodak and classic film preset library with live previews` |
| 5 | Intensity, Fine-Tune & Compare | Filter intensity slider, Adjust panel (Exposure, Contrast, Warmth, Grain), press-and-hold Original compare, Reset | `feat: add filter intensity, fine-tune adjustments, and before-after compare` |
| 6 | Full-Res Export & Save | Background full-resolution renderer, Save to Photo Library (`NSPhotoLibraryAddUsageDescription`), toast feedback, Share Sheet | `feat: add full-resolution photo library save and share export` |

---

## 7. Out of Scope for MVP (Future V2 Ideas)
- Custom `.cube` 3D LUT import
- Crop, straighten, and aspect-ratio presets (3:2, 4:5, 1:1)
- Classic 35mm film borders, sprocket frames, and vintage date stamps
- Live camera viewfinder with real-time film presets
- Non-destructive edit history / saved favorite recipes
