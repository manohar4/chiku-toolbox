# Mac cleanup tools — feature research

Researched 22 Dec 2026 from public product/support pages and independent
comparisons (links at the bottom). This documents what established Mac
cleanup apps do, and which of those ideas Chiku Toolbox implements in its
own original way. No code, branding, or UI was copied from any of them.

## What the established apps do

### CleanMyMac (MacPaw)
All-in-one suite, subscription (one-time also sold). Modules: Cleanup
(caches, logs, language files, Mail attachments, Trash), Protection
(malware scanner), Performance (login/background items, maintenance),
Applications (uninstaller + updater), My Clutter (large/old files,
duplicates, similar images, downloads), Space Lens (storage map),
Cloud Cleanup. Uses a curated "Safety Database" of rules for what is
safe to remove; by default only auto-generated data is offered, personal
files only when the user picks them.

### DaisyDisk
One job: a sunburst disk map; you find the big files yourself and drag
them to a Collector, review, delete. No automatic junk cleanup, no
uninstaller — by design. Their argument: macOS cleans its own caches
well; the real win is finding forgotten large files. Deletion is
permanent in DaisyDisk.

### CCleaner for Mac (Piriform/Gen Digital)
Free tier: clean clutter/junk, browser cookies & data, duplicate finder,
large files, app uninstaller, startup-item manager. Paid adds photo
analysis, scheduled browser cleaning, automatic Trash emptying. Shows
sizes before removal and asks you to quit an app before cleaning its
files. Its pages don't clearly say cleaned files can be restored.
Note: the 2017 Windows supply-chain incident is part of its history;
the current Mac app is a separate product.

### AppCleaner (FreeMacSoft)
Single-purpose uninstaller: drop an app on it, it lists related files
(preferences, caches, support files in ~/Library) with checkboxes, and
removes the selected ones to the Trash (restorable until emptied).
System-protected apps can't be removed; pkg-installed components and
LaunchDaemons may be missed.

### OnyX (Titanium Software)
Free maintenance utility, one build per macOS version: verifies system
files, runs maintenance scripts, deletes caches, rebuilds databases and
indexes, uninstalls apps, exposes hidden Finder/Dock/Safari settings.
Individual tasks, no disk map, no malware scan.

## Feature comparison → Chiku Toolbox Cleanup

| Feature | CleanMyMac | DaisyDisk | CCleaner | AppCleaner | OnyX | Chiku Toolbox |
|---|---|---|---|---|---|---|
| Large/old files | ✅ | ✅ (map) | ✅ | — | — | ✅ Large & Old Files |
| Disk space breakdown | ✅ Space Lens | ✅ core | partial | — | — | ✅ Disk Breakdown (bars, not a sunburst) |
| Caches/logs cleanup | ✅ | — | ✅ | — | ✅ | ✅ Caches & Logs (known locations, sizes first) |
| Browser cache sizes | ✅ | — | ✅ | — | partial | ✅ included in Caches & Logs (Safari/Chrome) |
| Xcode/dev junk | partial | — | — | — | — | ✅ DerivedData, Archives, npm/pip/Homebrew caches |
| iOS backups | ✅ | — | — | — | — | ✅ listed in Caches & Logs |
| App uninstaller + leftovers | ✅ | — | ✅ | ✅ core | ✅ | ✅ App Uninstaller |
| Orphaned leftovers scan | partial | — | — | partial | — | ❌ not yet (future) |
| Login/startup items | ✅ | — | ✅ | — | partial | ✅ Login Items (view + open Settings) |
| Duplicate finder | ✅ | — | ✅ | — | — | ✅ already in Files & Mac |
| Trash size/empty | ✅ | — | ✅ (auto, paid) | — | ✅ | ✅ Trash (manual, confirmed) |
| Malware scan | ✅ | — | — | — | — | ❌ out of scope (XProtect is built in) |
| Maintenance scripts/index rebuild | ✅ | — | — | — | ✅ core | ❌ out of scope (macOS does this itself) |
| Cloud storage cleanup | ✅ | ✅ | — | — | — | ❌ not yet |
| Deletion goes to Trash | varies | ❌ permanent | unclear | ✅ | varies | ✅ always (except explicit Empty Trash) |
| Price | subscription | $9.99 once | freemium | free | free | free, open source (MIT) |

## Our safety rules (stricter than most)

1. **Scan first, always.** Scanning never deletes anything.
2. **Sizes before action.** Every item shows its size; selection shows
   the total.
3. **User selects.** Nothing is pre-selected for removal.
4. **Trash, never permanent delete** — except the Trash tool's explicit
   "Empty Trash", which asks for confirmation like Finder does.
5. **Protected paths are refused in code** (`CleanupLogic.isSafeToOffer`,
   unit-tested): nothing under `/System`, `/usr`, `/bin`, `/sbin`,
   `/etc`, `/private/var/db`, `/Library/Apple`; only the user's home
   folder and third-party `/Applications/*.app` bundles are offerable.
6. **Apple system apps can't be uninstalled** (`com.apple.*` refused).
7. **Cache cleaning trashes contents, keeps the folders**, so apps that
   expect those directories keep working; caches rebuild themselves.
8. **Login items are view-only** in-app; changes happen in System
   Settings where macOS explains each item.

## Sources (public pages, read 22 Dec 2026)

- https://support.ccleaner.com/s/article/what-is-the-new-ccleaner-for-mac
- https://dissectmac.com/blog/ccleaner-for-mac
- https://dissectmac.com/blog/best-mac-cleaner
- https://diskwhisk.com/blog/cleanmymac-alternatives/
- https://diskwhisk.com/blog/best-disk-cleaners-for-mac/
- https://www.diskcleanai.com/blog/cleanmymac-alternatives
- https://gypsyi.com/articles/cleanmymac-vs-daisydisk-mac-cleaner-or-disk-space-analyzer
- https://www.macslice.online/blog/mac-slice-vs-cleanmymac-vs-daisydisk
- https://woodapplez.com/en/appcleaner-remove-apps-mac/
- https://omggg.wtf/levo/compare/appcleaner-alternatives/
- https://tidymac.space/guides/free-mac-cleaner/
