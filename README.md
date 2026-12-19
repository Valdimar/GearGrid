# GearGrid

Equipviewer's grid of your equipped gear, redrawn with [nui](https://github.com/jintawk/nui) as one
of the game's own windows (the same library EmpyForge, PREMAforge, GearLens, Ailment, LimbusLedger and
GalliMeter use):

- **Window frame** in the window style you picked in the game's config menu (all eight; change it in
  game and the grid follows within two seconds). `//gg frame off` gives a plain background instead.
- **Real item icons** read straight from your install by item id: no `icons/` folder of extracted
  BMPs, nothing to extract the first time you equip something.
- **Inset cells** for the 16 slots, with the slot's name in an empty cell.
- **Layouts:** Equipviewer's 4x4 by default; `//gg layout` changes the shape (see below).
- **Flash on swap:** a cell glows gold for a moment when its gear changes, so you can watch GearSwap
  change sets during a cast or weapon skill. `//gg flash` sets how long, or turns it off.
- **Encumbrance:** an encumbered slot's icon is greyed, tinted red and crossed out.
- **Ammo count** in the game's font, bottom-right of the ammo cell (`//gg justify` for bottom-left).
- **Tooltip** like the game's own, **off by default** (`//gg hover on`): hover a cell for the item's icon and name (in the nameplate serif),
  its slot and which bag it's in (Inventory, Wardrobe 3...), its **augments**, its **description**, the ammo count and "Encumbered". `//gg hover short`
  for just the name and slot.
- **Drag it** anywhere (`//gg lock` to stop that). Clicks on the grid don't reach the game.
- **Stays on screen:** it can't be dragged off, and a spot that's off screen (a smaller resolution,
  another character's spot) is pulled back in. `//gg pos reset` puts it in the middle.

Everything else is Equipviewer 3.3.1: the same packets, the same slot layout, hide while zoning and in
cutscenes, the same toggles.

**Author:** Valdimar @ Phoenix  **Version:** 1.1  **Commands:** `//gg`, `//geargrid`  **GitHub:** [Valdimar/GearGrid](https://github.com/Valdimar/GearGrid)

Based on Equipviewer 3.3.1 by Tako and Rubenator (Windower's own addon, BSD licence, kept at the top of
`GearGrid.lua`).

> Status: running in game (Valdimar's screenshot, 2026-12-10, 0.7 in the 8x2 layout: frame, title,
> icons and slot labels draw as intended). Hover, dragging, flash and the classic display haven't been
> reported on yet. If something looks wrong, `//gg ui` says what nui is doing.

## Why a new name

Windower's launcher updates its own addons, `equipviewer` included, so a changed copy in
`addons/equipviewer` would be overwritten. GearGrid has its own folder, commands, settings and DLL.
Load one or the other, not both (`//lua unload equipviewer`).

On its first load GearGrid copies Equipviewer's global settings (position, cell size, icon opacity,
background colour and the toggles) from `addons/equipviewer/data/settings.xml`, once, and writes
`data/imported_from_equipviewer.txt` so it doesn't do it again. Equipviewer's files aren't changed.

## Install

1. Get the addon into `Windower4/addons/GearGrid/`, so you have `addons/GearGrid/GearGrid.lua`:
   - from [GitHub](https://github.com/Valdimar/GearGrid): **Code -> Download ZIP**. The zip holds a
     folder called `GearGrid-main`: put it in `addons/` and **rename it to `GearGrid`** (Windower finds
     an addon by its folder name);
   - or unzip `GearGrid-v<version>.zip` into `addons/` (its folder is already called `GearGrid`).
2. **Build the DLL** (below). It goes in `GearGrid/libs/_geargrid.dll`. Another addon's nui DLL won't
   work here: the name is part of the DLL.
3. In game: `//lua unload equipviewer`, then `//lua load GearGrid`. To load it every time, change
   `lua load equipviewer` to `lua load GearGrid` in `Windower4/scripts/init.txt`.

**Updating:** copy the new files over the old ones in `addons/GearGrid/` and `//gg reload`; `data/` is kept (it
isn't on GitHub or in the zips). Rebuild the DLL only
when `plugin/` changes: the DLL keeps its own number (0.1, in `plugin/GearGridModule.cpp`), so 0.2-1.1 need
no rebuild.

**Without the DLL** the addon still works: it falls back to Equipviewer's own display (Windower images,
icons extracted to `icons/`), and chat says the DLL is missing.

## Update check

A few seconds after you log in, GearGrid reads the version of `GearGrid.lua` on GitHub (at the top of
the repo) and
says in chat which of these it is (once per load; `//gg reload` checks again):

- **Up to date** (version 1.1).
- **UPDATE AVAILABLE** (in a different colour): a newer version is on GitHub.
- **Newer than GitHub:** your copy hasn't been released yet.
- **Couldn't check:** no HTTPS support, or GitHub didn't answer.

The check waits up to 3 seconds for GitHub, and the game pauses while it waits.

## Building the DLL

nui is a C++ library, compiled into this addon's own DLL: no installer, nothing shared with other
addons. The source is in `plugin/`: `GearGridModule.cpp` (20 lines), `exports.def`, `build.sh` /
`build.bat`, and `plugin/nui/`, an unchanged copy of nui **1.3.1** (`plugin/NUI-VERSION`, BSD 3-Clause,
`plugin/NUI-LICENSE`). You need MinGW-w64 for **32-bit** Windows (the game is 32-bit). If you built
another nui addon's DLL, you already have it.

**Windows (MSYS2):**

1. MSYS2 is already installed (from EmpyForge). If `mingw-w64-i686-gcc` isn't, open **MSYS2 MINGW32**
   and run `pacman -S mingw-w64-i686-gcc`.
2. Unload the addon if it's loaded (`//lua unload geargrid`): the game locks a loaded DLL.
3. Double-click `plugin/build.bat` (it expects MSYS2 in `C:\msys64`; set `MSYS2_ROOT` otherwise), or in
   MSYS2 MINGW32 run `sh /c/path/to/Windower4/addons/GearGrid/plugin/build.sh`.

**Linux or WSL:** `sudo apt install g++-mingw-w64-i686`, then `sh plugin/build.sh`.

It prints `built ../libs/_geargrid.dll` (about 1.4 MB). Other nui addons can run at the same time: they
share one hook and one copy of the game's art.

## Layouts

`//gg layout <columns>x<rows>`:

| Layout | Shape |
| --- | --- |
| `4x4` | Equipviewer's grid (the default): main sub range ammo / head neck ear ear / body hands ring ring / back waist legs feet |
| `8x2` | Two rows: main sub range ammo ear ear ring ring / head body hands legs feet neck waist back |
| `2x8` | `8x2` on its side, two columns: main/head, sub/body, range/hands, ammo/legs, ear/feet, ear/neck, ring/waist, ring/back |
| `16x1` | One row, in the game's order (as 4x4, row by row), for a screen edge |
| `1x16` | One column, in the game's order |

`//gg layout next` steps through them. The grid stays on screen when it changes shape. The frame's
title (`GearGrid`) needs room, so the narrow shapes (`2x8`, `1x16`) widen to fit it; with `//gg frame off`
there's no title and they stay tight.

## Flash on swap

When the game reports a slot's gear changing, the cell glows gold and fades out over `flash` seconds
(default 0.8; `//gg flash 1.5`, `//gg flash off`). A swap during the glow restarts it. Logging in, job
changes (which empty and refill every slot) and `//gg refresh` don't flash. Ammo running out does;
ammo being used up one at a time doesn't. The classic display doesn't flash.

The glow is its own nui layer, drawn between the grid and the tooltip, so fading it doesn't rebuild the
grid every frame; it's only redrawn while a cell is glowing.

## How it draws

- The grid is drawn on top of the game's own menus. The tooltip is drawn over the grid.
- **Size:** by default it's drawn at the game's UI scale, so on a 4K screen with a 1920-wide UI it's
  twice as big, like the game's own windows. `//gg scale` changes the whole window; `//gg size` changes
  just the cells.
- **Text is ASCII only** (the game font nui uses has no other characters); anything else shows as `?`.
- **If nui can't hook the game** (a game update it doesn't know yet), it draws nothing, says so in chat,
  and GearGrid switches to the classic display for that session. `//gg ui` shows nui's status line,
  which is what to report.
- **Mouse:** nui 1.3.1's docs say Windower's mouse event reports UI pixels, and GearGrid converts from
  those. An older note from Chronicle said window pixels. The two agree unless you scaled the UI in the
  launcher. If hovering or dragging lands in the wrong place, try `//gg mouse window` (and
  `//gg mouse ui` to go back).

## Commands

| Command | Does |
| --- | --- |
| `pos <x> <y>` / `pos reset` | Move the grid (or drag it) / put it in the middle of the screen |
| `lock` / `unlock` | Stop the grid being dragged, or allow it again |
| `size <12-96>` | Cell size (default 32, the game's icon size) |
| `scale ui\|one\|<n>` | `ui` (default) the game's window size, `one` 1:1 screen pixels, or a number from 0.5 to 3 (times the game's size). The grid's top-left corner stays put on screen. **Not** Equipviewer's `scale`, which set the cell size: use `size` for that |
| `layout [4x4\|8x2\|2x8\|16x1\|1x16\|next]` | Shape of the grid, columns x rows (default `4x4`) |
| `flash [on\|off\|<seconds>]` | Glow on a cell when its gear changes (default 0.8 s, up to 5) |
| `frame [on\|off]` | The game's window frame with the title `GearGrid`, or a plain background with no title (`background` sets its colour) |
| `labels [on\|off]` | Slot names in empty cells |
| `hover [on\|off\|full\|short]` (or `tooltip`) | Show the item under the mouse: **off by default**. `on` or `full` shows augments and the description too, `short` just the name and slot. The gold hover outline only shows while it's on |
| `alpha <0-255>` / `transparency <0-255>` | Icon opacity (0-1 works too) |
| `background <r> <g> <b> [a]` / `background <a>` | Plain background colour, used with the frame off |
| `ammocount` | Show or hide the ammo count |
| `encumbrance` | Show or hide encumbrance |
| `justify` | Ammo count bottom-right or bottom-left |
| `hideonzone` / `hideoncutscene` | Hide while zoning / in cutscenes and NPC menus |
| `ui` | How it's drawn now, nui's status, window style and scale |
| `ui nui` / `ui classic` | Switch display (reloads; saved per character) |
| `mouse ui\|window` | What the mouse coordinates are read as (see above) |
| `gamepath <path\|default>` | Where the classic display reads icons from (nui always reads the game's own install) |
| `testenc` | Show every slot as encumbered, to see how it looks |
| `refresh` | Re-read all 16 slots |
| `reload` | Reload GearGrid (same as `//lua r geargrid`) |
| `debug [on\|off]` | List the slots / log every slot update to chat |

Settings are in `data/settings.xml`, per character (Windower's `config`): the position, `noshare`
(nui's private-texture flag) and the colours of the ammo count are only there.

## Files

| File | What |
| --- | --- |
| `GearGrid.lua` | The addon: equipment tracking (Equipviewer's), the nui grid and tooltip, mouse, commands |
| `classic.lua` | The fallback: Equipviewer's own drawing with Windower images and texts |
| `icon_extractor.lua` | Equipviewer's icon extractor, used by the classic display only |
| `nui_layer.lua` | nui's `example/layer.lua`: builds drawing commands |
| `encumbrance.png` | The encumbrance cross (both displays) |
| `update_check.lua` | The update check (see above) |
| `plugin/` | The DLL's source (see Building) |
| `libs/` | Where `_geargrid.dll` goes |

## Changes

- **1.1** - On GitHub the addon's files are at the top of the repo now (no `GearGrid/` subfolder), and
  the update check reads `GearGrid.lua` there. 1.0's check looked in the old subfolder, so a 1.0 copy
  says it couldn't check until it's updated.

- **1.0** - On GitHub ([Valdimar/GearGrid](https://github.com/Valdimar/GearGrid)), with the update check.
  Otherwise the same as 0.9.

- **0.9** - The frame's title is always `GearGrid`: `//gg title` removed, and any saved title is ignored.

- **0.8** - The frame's title is `GearGrid` (was `Equipment`). A saved `Equipment` title from 0.1-0.7 is
  changed once per character; a title you set yourself with `//gg title` stays.

- **0.7** - `8x2` is now weapons, ears and rings on top, armour, neck, waist and back below; `2x8` is the
  same turned on its side (first column the top row, second column the bottom row). `//gg unload`
  removed.

- **0.6** - The hover tooltip is off by default; `//gg hover on` (or `full` / `short`) turns it on, and `//gg tooltip` still works. The gold outline on the hovered cell only shows while the tooltip is on.

- **0.5** - `//gg reload` and `//gg unload` (unload removed in 0.7).

- **0.4** - Layouts: `//gg layout 4x4|8x2|2x8|16x1|1x16|next` (4x4 by default), in both displays.
  Flash on swap: a cell glows gold when its gear changes (`//gg flash`, default 0.8 s), quiet during
  login and job changes.

- **0.3** - Fix: with a small `//gg size` the frame's title ran off the frame's left side (the game
  places a title 47 units from the right edge); the frame now widens to fit it, cells centred. The
  tooltip says which bag the item is in.

- **0.2** - Fixes: right-clicks on the grid reached the game when the button came up (Windower's
  mouse types are the Windows message minus 0x200, so right is 4/5, not 3/4; middle clicks and
  double-clicks are kept from the game now too). A drag whose release happened outside the game
  window no longer sticks to the mouse. The import of Equipviewer's settings can no longer wipe
  other characters' settings (`config.save(t, 'all')` drops every character's section; it only runs
  on a new settings file now). Encumbrance shows right after a reload (read from the last job
  info packet) instead of waiting for the next one, and loading during a cutscene keeps the grid
  hidden. `//gg scale` keeps the grid where it is on screen instead of moving it.
  Improvements: the tooltip looks like the game's (icon, name in the nameplate serif) and shows
  augments and the item's description (`//gg tooltip full|short`), worked out once per item rather
  than on every mouse move; the grid stays on screen; `//gg pos reset`.

- **0.1** - Equipviewer 3.3.1 redrawn with nui 1.3.1: window frame, the game's item icons, inset cells
  with slot labels, greyed encumbered icons, ammo count in the game font, hover tooltip, dragging and
  `lock`, `scale`/`frame`/`title`/`labels`/`tooltip`/`ui`/`mouse` commands, the classic display as a
  fallback, settings imported once from Equipviewer. Fixed from Equipviewer: the ammo count from
  packets 0x01E/0x01F/0x020 was passed to the slot update as an undefined variable.

## Credits

- Equipviewer by Tako and Rubenator, BSD licence (at the top of `GearGrid.lua`).
- Drawing: [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see `plugin/NUI-LICENSE`).
  The art it draws is read from your own game install; none of it ships with the addon.
