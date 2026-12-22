# Chiku Toolbox — V2 Ultimate Goal

Manohar's ultimate goal (screenshots shared 2026-12-22): match the full tool catalogue shown, in our own original implementation/design. Not for immediate start — this is the v2 target after v1 (25-tool MVP + cleanup tools) ships.

## Catalogue from screenshots (102 tools)

### Video (15)
Download Video, Change Speed, Record Screen, Convert Video, Crop & Rotate Video, Trim Video, Mute Video, Video to GIF, Burn In Subtitles, Extract Frames, Compress Video, Resize Video, Media Info, Merge Videos, Replace Audio

### Audio (5)
Clean Up Audio, Record Audio, Trim Audio, Extract Audio, Convert Audio

### Images (13)
Screenshot, Blur Faces, Beautify Screenshot, Remove Background, Convert Images, Compress Images, Resize Images, Rotate Images, Remove Metadata, Color Picker, Redact Image, Annotate Screenshot, Watermark

### Docs (23)
Scan Document, Fill & Flatten Forms, PDF to Word, Merge PDFs, Organize PDF, Extract Pages, Crop PDF, Add Password, PDF to Images, Word to PDF, Excel to PDF, Markdown to PDF, Redact PDF, Make PDF Searchable, Sign PDF, Split PDF, Delete Pages, Images to PDF, Compress PDF, Remove Password, Convert Documents, PowerPoint to PDF, Web Page to PDF

### Text & Speech (9)
Transcribe, Summarize, Extract Text, Capture Text, Translate, Text to Speech, Ask a Document, Word Counter, Case Converter

### Files (5)
QR Code, Batch Rename, Find Duplicates, Zip & Unzip, Organize Downloads

### Mac (18)
Network Speed Test, Disk Speed Test, Presentation Mode, Login & Background Items, Display Control, Clipboard History, Battery Health, Clean Keyboard, Fix "App Is Damaged", Mouse Fixes, Storage Explorer, Keep Awake, Dead Pixel Test, Reset Permissions, Wi-Fi Password & QR, Uninstall App, Eject All Disks, Hidden Settings

### Developer (14)
JSON Formatter, JWT Decoder, Clean Links, Password Generator, Base64, Timestamp Converter, Coordinate Picker, CSV ↔ JSON, Hash Generator, Diff Checker, Unicode Inspector, UUID Generator, Regex Tester, Lorem Ipsum

Total: 15+5+13+23+9+5+18+14 = 102 tools.

## Notes
- Original implementation only; tool names are generic. No copied branding/assets/UI.
- Some tools need care: Summarize/Ask a Document/Translate likely need on-device models or APIs; Wi-Fi Password reads keychain (user approval); Fix "App Is Damaged" clears quarantine xattr; Reset Permissions uses tccutil. Evaluate per tool at v2 planning.
- V1 already covers a subset; v2 fills the gaps category by category, tested stage by stage.
