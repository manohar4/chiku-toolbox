# Testing

## What was tested during development (Linux VM, no Mac)

- **Unit tests** (`Tests/ChikuCoreTests`, 27 XCTest cases) cover the pure logic
  in `Sources/ChikuCore`: batch-rename patterns (`{n}`, `{n:03}`, `{name}`),
  page-range parsing, Wi-Fi QR payload escaping, XML escaping, duplicate
  grouping, and byte-size formatting. These are platform-independent.
  Result on the dev VM (Swift 6.0.3, Ubuntu 24.04): **all tests passed (see latest run below), 0 failures** (core target built standalone, since the full package targets macOS).
- **Syntax check**: `swiftc -parse` passed for every Swift file including
  `Package.swift` (Swift 6.0.3 on Linux), plus manual API review against
  macOS 14 frameworks.
- **Not tested on the dev VM** (impossible without macOS): the SwiftUI app
  itself and tools using AVFoundation, PDFKit, Vision, Speech, AppKit.
  Those compile and run in CI on a macOS runner (`.github/workflows/build-dmg.yml`
  runs `swift test` + full app/DMG build on every push) and on your Mac.

## Run everything on your Mac

```bash
cd chiku-toolbox
swift test          # unit tests
./build.sh          # build the app
open "Chiku Toolbox.app"
./make-dmg.sh       # build + package DMG
```

## Manual smoke checklist (2 minutes)

1. Compress Video with any MP4 → smaller MP4 in Downloads/ChikuToolbox.
2. Merge two PDFs → one PDF.
3. Remove Background on a portrait → transparent PNG.
4. QR Code → make one, scan with phone.
5. Battery Health → shows charge/cycles.
6. Keep Awake 1 minute → starts/stops cleanly.

## UI polish + cleanup pass (22 Dec 2026)

- UI: minimal native layout, ⌘F search focus, search matches subtitles,
  empty states, file chips with remove, whole-window drag & drop,
  success/error status cards with Show in Finder, Copy result button,
  labelled option fields, correct per-tool defaults (resize 1200px,
  keep-awake 30 min, sign page 1), recording/keep-awake survive tool
  switches, app icon generated in build.sh.
- Bug fixes from audit: shell pipe deadlock on verbose tools
  (ffmpeg/yt-dlp), UI freeze during long jobs (work moved off main
  thread), Split PDF crash on reversed ranges (now uses the tested
  page-range parser), M4V export type, trim past end of video, GIF
  zero-frame guard, EXIF orientation for photos, JPEG white background,
  Beautify shadow clipping, blurry QR upscale, PDF page copies on
  merge/split, compress-PDF page size, redact search done once,
  transcribe extracts audio from videos, mic permission handling,
  batch-rename name sanitising, folder-size directory check,
  Keep Awake auto-clearing status.
- Cleanup category added (6 tools) with unit tests for the safety
  logic: protected paths refused, home-only offers, leftover path
  generation, large/old classification.
- Still needs Mac verification: everything using AVFoundation, PDFKit,
  Vision, Speech, AppKit and the SwiftUI UI itself — CI on a macOS
  runner compiles it; visual check on a real Mac is the last step.
