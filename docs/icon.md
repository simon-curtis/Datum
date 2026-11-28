# Icon

The app icon is a brush stroke coiled twice like a spring into the shape of a database drum, in flat colour along a gradient.

- `assets/icon/<size>.png` uses the fixed Aurora gradient, and the README shows its 256 px frame.
- `assets/icon/development` carries the same sets with a `dev` pill in the lower right corner, lettered from 32 px, to set a local build apart from a release on the taskbar.
- `assets/icon/scheme/<scheme>` runs along each colour scheme's four glows, lightest at the top to darkest at the bottom.
- The script icon, `assets/icon/script/<scheme>`, for a `.sql` file Datum opens, is a dark sheet, Datum's raised surface colour, with a folded corner and the coil standing on it, lettered `SQL` above the coil in the scheme's lightest glow from 40 px. It carries no pill, since it describes the file rather than the build.

## Rendering
`scripts/icon/scene.html` builds the icon in three.js as a tapered tube on a helix under a perspective camera, with a transparent outline behind each coil where it passes in front of another. Up to 48 px the tube is thicker, because Windows shrinks the 32, 40 and 48 px frames for the taskbar; from 96 px its tail splits into bristles and it carries grain.

`npm install` once in `scripts/icon`, then `node scripts/icon/capture.mjs` renders every size four times over in Edge and writes every set above, reading the schemes from `schemes.rs` in the sibling `..\islands` checkout. `scene.html` draws the script icon when the query names a `document` label.

## Embedding
`pwsh scripts/icon/embed.ps1` copies `assets/icon/scheme/<scheme>` into `src/emblem/app_icon` and `assets/icon/script/<scheme>` into `src/emblem/script_icon`, and rewrites `app_icon_table.low` and `script_icon_table.low` beside them, as `embed` reads only inside its own module. `emblem.app_icon_frames(scheme)` returns the 15 frames of a scheme for a window's icon: the main window and each tool window open with them, and choosing a scheme in Settings sets them again on every open window. It also packs the 15 Aurora frames of `assets/icon/<size>.png` into `assets/icon/datum.ico`, which `build.icon` in `build.low` writes into `datum.exe`. The exe file, its shortcuts and a pinned taskbar button show that icon, so they keep Aurora whatever the scheme. The `development` set and its `dev` pill are not embedded; the title bar's `dev` badge sets a `debug` build apart from a `release` one.

File Explorer's Datum entries follow the scheme. `emblem.icon_file` packs `app_icon_frames` and `script_icon_frames` into `.ico` bytes, and `app.explorer_add` writes them to `%LOCALAPPDATA%\Datum\icons\<scheme>.ico` and `<scheme>-script.ico`. The `.sql` icon names the script file, and the `.code-workspace` and folder menu icons name the app file. At start and on each scheme change, while the entries name the running exe, Datum rewrites both files, removes the other `.ico` files there, and repoints the entries. It then calls `SHChangeNotify` so File Explorer redraws them.
