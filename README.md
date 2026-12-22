# Chiku Toolbox

A free, open-source toolbox for macOS: 31 everyday tools for video, images,
PDFs, text/audio, files and safe Mac cleanup — in one native SwiftUI app. Everything runs on
your Mac; files are never uploaded anywhere.

**100% open source, no paid dependencies.** MIT licensed (see `LICENSE`).
Built only with Apple's frameworks plus two optional open-source command-line
tools ([ffmpeg](https://ffmpeg.org) and [yt-dlp](https://github.com/yt-dlp/yt-dlp))
for the tools that need them.

## Get the DMG (easiest)

Every push builds a `.dmg` on GitHub Actions:

1. Go to the repo's **Actions** tab → latest **Build DMG** run → download the
   `ChikuToolbox-dmg` artifact, **or** grab it from **Releases**.
2. Open the DMG, drag **Chiku Toolbox** into Applications.
3. First launch: the app is unsigned (no paid Apple Developer account), so
   **right-click the app → Open → Open**. After that it opens normally.

## Build it yourself

Needs macOS 14+ and Xcode (or just the Swift toolchain).

```bash
git clone https://github.com/manohar4/chiku-toolbox.git
cd chiku-toolbox
./build.sh          # builds "Chiku Toolbox.app"
open "Chiku Toolbox.app"
./make-dmg.sh       # optional: package ChikuToolbox.dmg
swift test          # run unit tests
```

Optional tools (only 2 of the 31 need them; the app tells you if missing):

```bash
brew install ffmpeg yt-dlp
```

## Tools

| Category | Tools |
|---|---|
| Video | Compress, Convert (MP4/MOV/M4V), Trim, Video to GIF, Download Video¹ |
| Images | Remove Background, Resize/Convert, Blur Faces, Remove Metadata, Beautify Screenshot |
| PDF & Docs | Merge, Split, Compress, Sign, Redact, PDF to Word |
| Text & Audio | Transcribe, Extract Text (OCR), Clean Up Audio², Record Audio |
| Files & Mac | Batch Rename, Find Duplicates, QR Code (make/read, incl. Wi-Fi), Storage Explorer, Battery Health, Keep Awake |
| Cleanup | Large & Old Files, Caches & Logs, App Uninstaller, Login Items, Trash, Disk Breakdown |

¹ needs yt-dlp · ² needs ffmpeg

Results land in `~/Downloads/ChikuToolbox/<date>/` and Finder opens on the
result. Originals are never modified — except Batch Rename, which renames in
place (that's its job; it skips name collisions).

## Cleanup safety

Cleanup tools scan first and show sizes; nothing is pre-selected and
nothing is removed by scanning. Removal always goes to the **Trash**
(restorable until you empty it) — the only permanent action is the Trash
tool's explicit, confirmed "Empty Trash". System-protected paths
(`/System`, `/usr`, …) are refused in code, Apple system apps can't be
uninstalled, and cache cleaning trashes contents but keeps the folders.
See `docs/CLEANUP-RESEARCH.md` for how this compares with CleanMyMac,
DaisyDisk, CCleaner, AppCleaner and OnyX.

## Honest notes / limitations

- **Compress PDF** re-renders pages as images: great for scans, but selectable
  text is lost in the output.
- **Redact PDF** renders pages to images and blacks out matches, so the text
  genuinely does not exist in the output (file will be image-based).
- **PDF to Word** extracts text into a real `.docx`; complex layouts/tables
  are not preserved.
- **Transcribe** uses Apple's Speech framework (on-device when supported);
  long files may need splitting. Language is en-IN with system fallback.
- **Sign PDF** places a script-font signature annotation, not a cryptographic
  digital signature.
- **Remove Background / Blur Faces / OCR** use Apple's Vision framework.
- The app is **unsigned/not notarized** — see the right-click Open step above.

## Project layout

```
Sources/ChikuToolbox/   SwiftUI app + tool implementations
Sources/ChikuCore/      Pure logic (rename patterns, QR payloads, …) — unit tested
Tests/ChikuCoreTests/   XCTest suite
build.sh / make-dmg.sh  One-command build + DMG packaging
.github/workflows/      CI: tests + DMG artifact/release on macOS runners
```

See `TESTING.md` for what was tested and how.
