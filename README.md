# GearGrid

Equipviewer's grid of your equipped gear, redrawn with [nui](https://github.com/jintawk/nui) as one
of the game's own windows (the same library EmpyForge, PREMAforge, GearLens, Ailment, LimbusLedger and
GalliMeter use):

- **Window frame** in the window style you picked in the game's config menu (all eight; change it in
  game and the grid follows within two seconds). `//gg frame off` gives a plain background instead.
- **Real item icons** read straight from your install by item id: no `icons/` folder of extracted
  BMPs, nothing to extract the first time you equip something.
- **Inset cells** for the 16 slots, with the slot's name in an empty cell, in the game's own words (Main,
  Sub, Range, Ammo, Head, Neck, Ear1, Ear2, Body, Hands, Ring1, Ring2, Back, Waist, Legs, Feet), sized to
  fit the cell.
- **Layouts:** Equipviewer's 4x4 by default; `//gg layout` changes the shape (see below).
- **As tall as Job-HUD:** in the 4x4 layout, with [Nexus](https://github.com/Valdimar/Nexus) and
  [Job-HUD](https://github.com/Valdimar/Job-HUD) loaded, the grid is exactly as tall as Job-HUD's window, its
  cells sized to fit, and it keeps that height when Job-HUD is unloaded. `//gg match off` turns that off.
- **Flash on swap:** a cell glows gold for a moment when its gear changes, so you can watch GearSwap
  change sets during a cast or weapon skill, including a swap to another copy of the same item (two
  capes with different augments share one icon). `//gg flash` sets how long, or turns it off.
- **Encumbrance:** an encumbered slot's icon is greyed, tinted red and crossed out.
- **Ammo count** in the game's font, bottom-right of the ammo cell (`//gg justify` for bottom-left).
  `//gg ammo warn 20` turns it orange at 20 or fewer and red at 10 or fewer (off by default).
- **Lock marks:** a small gold padlock on a cell GearSwap won't swap (`//gs disable`, or an addon locking
  slots), so you can see why that slot isn't changing. Needs hook 1.11.
- **Tooltip** like the game's own, **off by default** (`//gg hover on`): hover a cell for the item's icon and name (in the nameplate serif),
  its slot and which bag it's in (Inventory, Wardrobe 3...), its **augments**, its **description**, the ammo count and "Encumbered". `//gg hover short`
  for just the name and slot.
- **Drag it** anywhere (`//gg lock` to stop that). Clicks on the grid don't reach the game.
- **Stays on screen:** it can't be dragged off, and a spot that's off screen (a smaller resolution,
  another character's spot) is pulled back in. `//gg pos reset` puts it in the middle.
- **GearSwap row:** a **GS** light, like Job-HUD's ENG / FOOD / RR / SNK / INVIS lights (green: GearSwap is
  on, red: off), and next to it the set GearSwap is putting on (`WS Camlann's Torment + MaxTP`,
  `Engaged Acc PDT`, `Idle`). Needs one file copied into GearSwap; see "GearSwap" below.
- **Nexus:** with [Nexus](https://github.com/Valdimar/Nexus) loaded, GearGrid shows up in its panel
  (Show / Hide, Lock / Unlock, Reload, Unload) and Nexus decides which window is drawn on top where
  GearGrid overlaps another nui addon's. See "Nexus" below.

Everything else is Equipviewer 3.3.1: the same packets, the same slot layout, hide while zoning and in
cutscenes, the same toggles.

**Author:** Valdimar @ Phoenix  **Version:** 2.9  **Commands:** `//gg`, `//geargrid`  **GitHub:** [Valdimar/GearGrid](https://github.com/Valdimar/GearGrid)

Based on Equipviewer 3.3.1 by Tako and Rubenator (Windower's own addon, BSD licence, kept at the top of
`GearGrid.lua`).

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
2. **The DLL comes with it:** the GitHub download has `libs/_geargrid.dll` ready to use, so there's
   nothing to build. (Building it yourself from `plugin/` is optional, see below. Another addon's nui DLL
   won't work here: the name is part of the DLL.)
3. In game: `//lua unload equipviewer`, then `//lua load GearGrid`. To load it every time, change
   `lua load equipviewer` to `lua load GearGrid` in `Windower4/scripts/init.txt`.

**Updating:** copy the new files over the old ones in `addons/GearGrid/` and `//gg reload`; `data/` is kept (it
isn't on GitHub or in the zips). The game locks a loaded DLL, so copying `libs/_geargrid.dll` over while
GearGrid is loaded fails ("access denied"): skip that one file, or `//lua unload geargrid` first and
`//lua load geargrid` after. The DLL only changes when `plugin/` does: it keeps its own number (0.1, in
`plugin/GearGridModule.cpp`), so 0.2-2.9 all use the same one.

**Without the DLL** the addon still works: it falls back to Equipviewer's own display (Windower images,
icons extracted to `icons/`), and chat says the DLL is missing.

## Update check

A few seconds after you log in, GearGrid reads the version of `GearGrid.lua` on GitHub (at the top of
the repo) and
says in chat which of these it is (once per load; `//gg reload` checks again):

- **Up to date** (version 2.9).
- **UPDATE AVAILABLE** (in a different colour): a newer version is on GitHub.
- **Newer than GitHub:** your copy hasn't been released yet.
- **Couldn't check:** no HTTPS support, or GitHub didn't answer.

The check waits up to 3 seconds for GitHub, and the game pauses while it waits.

## Building the DLL (optional)

The repo already has a built `libs/_geargrid.dll`; build your own only if you'd rather not use it.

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

**Beside Job-HUD (4x4 only):** with Nexus and Job-HUD loaded, Nexus tells GearGrid where Job-HUD's window is,
and the 4x4 grid takes the same height: the cells grow or shrink to fit (so the grid gets wider or narrower
with them), and any pixel or two left over goes under the bottom row. It follows Job-HUD as it changes (a new
job, another layout of Job-HUD's) within a few frames. GearGrid remembers Job-HUD's last height (per
character), so with Job-HUD unloaded or hidden the 4x4 grid stays that tall, across reloads too; until
Job-HUD has been seen once with Nexus, and in the other layouts, the cells are `//gg size`. `//gg match off` keeps `//gg size` always, `//gg match on` goes back. Needs Nexus
1.1 or later (its window sharing).

`//gg layout next` steps through them. The grid stays on screen when it changes shape. The frame's
title (`GearGrid`) needs room, so the narrow shapes (`2x8`, `1x16`) widen to fit it; with `//gg frame off`
there's no title and they stay tight.

## Flash on swap

When the game reports a slot's gear changing (including GearSwap swapping one copy of an item for another
copy of it), the cell glows gold and fades out over `flash` seconds
(default 0.8; `//gg flash 1.5`, `//gg flash off`). A swap during the glow restarts it. Logging in, job
changes (which empty and refill every slot) and `//gg refresh` don't flash. Ammo running out does;
ammo being used up one at a time doesn't. The classic display doesn't flash.

The glow is its own nui layer, drawn between the grid and the tooltip, so fading it doesn't rebuild the
grid every frame; it's only redrawn while a cell is glowing.

## GearSwap

Windower runs each addon on its own, so GearGrid can't look inside GearSwap by itself. The one thing it
can see is GearSwap's equip packets, which show that GearSwap is swapping gear, but not which set.
For the set names (and a reliable on/off), GearSwap itself tells GearGrid, through a small file,
`gearswap/GearGrid-Hook.lua`. It works with Windower 4's GearSwap whatever your job files are built on:
Selindrile's library, Mote's (the one that comes with GearSwap), or your own files with no library.

### Installing the hook

1. **Copy** `gearswap/GearGrid-Hook.lua` (in this folder) into `Windower4/addons/GearSwap/data/`.
2. **Add one line** at the end of a file GearSwap loads for every job:
   ```lua
   include('GearGrid-Hook.lua')
   ```
   Which file depends on your GearSwap files:

   | Your job files | Put the line at the end of |
   | --- | --- |
   | **Selindrile's** (`<Character>_<JOB>_Gear.lua`, using `Sel-Include`) | `data/<Character>/<Character>-Globals.lua` (create it if you don't have one). His `data/User/User-Globals.lua` isn't loaded on every install: it wasn't on the one this was tested on |
   | **Mote's** (`<Character>_<JOB>.lua` that `include('Mote-Include.lua')`) | `data/<Character>-Globals.lua` or `data/user-globals.lua`; Mote's library loads both for every job (create one if you have neither) |
   | **Your own** (no shared library) | the end of each job file you use (`data/<Character>_DRG.lua`, ...), or a file all of them `include` |

   The hook can live in any folder GearSwap searches (`data/`, `data/<Character>/`, `data/common/`, or a
   folder of your own under `data/`): then give that folder in the line, e.g.
   `include('User/GearGrid-Hook.lua')` for `data/User/GearGrid-Hook.lua`.
3. **`//gs reload`.** Two lines in chat show it working:
   - `[GearGrid hook 1.11] loaded in GearSwap (DRG).`: GearSwap loaded the hook (once per GearSwap session).
   - `[GearGrid] GearSwap hook connected (DRG).`: GearGrid heard from it; the light turns green.

   No "loaded" line: GearSwap isn't reading the file with the `include` line; try another file from the
   table (a job file always works). "Loaded" but no "connected": the hook's messages aren't reaching
   GearGrid; type `//geargrid gearswap beat test` to check GearGrid's side (it should say
   "connected (test)").

**Updating GearGrid doesn't update the hook:** GearSwap loads its own copy, so after a GearGrid update that
changes `gearswap/GearGrid-Hook.lua`, copy it over the one in GearSwap again and `//gs reload`. GearGrid tells
you in chat (once per load) when the copy GearSwap runs is older than the one it ships: in red when it can
crash the game (before 1.10, or a copy that doesn't report its version), otherwise as a plain note. **Hooks before 1.10 can
crash the game:** hook 1.5's set name grew on every idle re-pick with Selindrile's library, and a command of
about 2,000 characters overran a fixed buffer in Windower's Hook.dll (fixed in 1.8; since 1.10 the set name
sent is never over 300 characters).

Loading the hook more than once (say, from two files) is harmless. Tested in game with Selindrile's
GearSwap; Mote's and plain job files were checked against GearSwap's and Mote's code, not in game.

The row, above the cells:

| Light | Means |
| --- | --- |
| **green** `GS` | GearSwap is on: the hook has reported in the last 25 seconds. The set it last put on is shown beside it |
| **amber** `GS` | GearSwap is swapping gear (its equip packets were seen in the last minute), but the hook isn't loaded: "No hook (see README)" |
| **red** `GS` | GearSwap is off: it unloaded, or nothing has been heard from it |

While GearSwap isn't on, the row is one line tall (there's no set to name); it goes back to its 2 lines when
the hook reports in. Beside Job-HUD the grid stays Job-HUD's height either way (the cells take the room).

**The set name** is the set's place under `sets`, shortened for the row: `precast.WS.Stardiver` shows as
`WS Stardiver`, `precast.JA.Jump` as `Jump`, `engaged.Acc.PDT` as `Engaged Acc PDT`, `midcast.Cure` as
`Mid Cure`, and a weapons set just by its name (`weapons.DualWeapons` as `DualWeapons`). When one action puts on more than one set (a weapon skill set, then `MaxTP` on top), they're
joined with `+`. A set the library builds by combining others (`set_combine`) is named by the path it
walked to choose it (`mote_vars.set_breadcrumbs`, kept by both Mote's and Selindrile's libraries), plus
any named set layered on top of it: a regen set worn over the idle set below some HP shows as
`Idle + ExtraRegen`, a buff set over the engaged set as `Engaged + Buff Retaliation`. Gear layered in as
a one-off table (`set_combine(meleeSet, {neck="Agelast Torque"})`) has no name and adds nothing. With
your own job files (no library), a set built on the fly from named sets is named the same way; one made
only from one-off tables shows as `Unnamed set`. Sets equipped as you defined them (`equip(sets.engaged.Acc)`)
are named as usual. **The row names only the first 2 sets** (the weapons set and the base set:
`GaeBuide + Idle`); the layers a library adds on top (`DuskIdle`, `NightIdle`, `Kiting`, `ExtraRegen`) are left
off the row but kept in `//gg gs status`. `//gg gs sets <1-9>` changes how many. The name wraps onto **2 lines** by
default: the first beside the light, the next across the row's full width. The row keeps that height
whatever the set, so the cells don't jump; `//gg gs lines 1-4` changes it. A name longer than that ends
in `...`; `//gg gs status` prints it in full.

What the hook does, all in that one file: it wraps GearSwap's `equip()` and `set_combine()` (GearSwap
still gets every call unchanged, and the same sets back), names each set handed to it, and once a frame at most, when the names change, runs
`//geargrid gearswap set <names>` (300 characters at most). Every 10 seconds it runs
`//geargrid gearswap beat <job> <hook version>`; when the slots GearSwap has disabled change,
`//geargrid gearswap lock <slot ids>` (`-` for none); and when
GearSwap unloads, `//geargrid gearswap off`. GearGrid prints nothing for them. With GearGrid unloaded
there's nothing to receive them, and Windower may note an unknown command in its console (not checked in
game). To stop them, put `geargrid_hook = false` in your `<Character>-Globals.lua`.

The classic display doesn't draw the row; `//gg gs off` hides it.

## Nexus

GearGrid carries `nexus_client.lua` (Nexus's own, unchanged, with its window sharing: GearGrid asks to be
told where the other windows are, for matching Job-HUD's height, see Layouts). Every couple of seconds it asks its own
nui DLL whether Nexus is on nui's shared draw hook; once it is, GearGrid registers with it and tells it
where the grid is (with room for the frame's title) whenever it moves, changes size, shows or hides.
Nexus's panel then runs GearGrid's own commands for its buttons: `//gg show`, `//gg hide`,
`//gg lock`, `//gg unlock`. With no Nexus loaded GearGrid sends nothing. The classic display can't
see nui's draw hook, so it isn't listed in Nexus.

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
| `gs lines <1-4>` | Lines the set name wraps onto (default 2) |
| `gs sets <1-9>` | How many sets the row names (default 2: the weapons set and the base set); `gs status` lists all |
| `gs [on\|off]` / `gs status` | The GS light and Set line above the cells (on by default) / GearSwap's state and the full set name in chat |
| `show` / `hide` / `toggle` | Show or hide the grid. Kept per character: a hidden grid stays hidden through reloads, and chat says so when it loads |
| `lock` / `unlock` | Stop the grid being dragged, or allow it again |
| `size <12-96>` | Cell size (default 32, the game's icon size) |
| `scale ui\|one\|<n>` | `ui` (default) the game's window size, `one` 1:1 screen pixels, or a number from 0.5 to 3 (times the game's size). The grid's top-left corner stays put on screen. **Not** Equipviewer's `scale`, which set the cell size: use `size` for that |
| `layout [4x4\|8x2\|2x8\|16x1\|1x16\|next]` | Shape of the grid, columns x rows (default `4x4`) |
| `flash [on\|off\|<seconds>]` | Glow on a cell when its gear changes (default 0.8 s, up to 5) |
| `frame [on\|off]` | The game's window frame with the title `GearGrid`, or a plain background with no title (`background` sets its colour) |
| `labels [on\|off]` | Slot names in empty cells, as the game's equipment window writes them |
| `match [on\|off]` | 4x4: as tall as Job-HUD's window, through Nexus, kept when Job-HUD is gone (default on) |
| `hover [on\|off\|full\|short]` (or `tooltip`) | Show the item under the mouse: **off by default**. `on` or `full` shows augments and the description too, `short` just the name and slot. The gold hover outline only shows while it's on |
| `alpha <0-255>` / `transparency <0-255>` | Icon opacity (0-1 works too) |
| `background <r> <g> <b> [a]` / `background <a>` | Plain background colour, used with the frame off |
| `ammocount` | Show or hide the ammo count |
| `ammo warn <n>\|off` | Ammo count orange at n or fewer, red at half that (off by default) |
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
| `debug [on\|off]` | List the slots / log every slot update to chat (it says when a swap was to another copy of the same item, and whether the cell flashed) |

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
| `gearswap/GearGrid-Hook.lua` | The GearSwap hook: copy it into GearSwap (see GearSwap). GearGrid itself doesn't load it |
| `nexus_client.lua` | Lets Nexus manage GearGrid (see Nexus); a copy of Nexus's own file, unchanged |
| `plugin/` | The DLL's source (see Building) |
| `libs/_geargrid.dll` | The built DLL (nui 1.3.1, DLL version 0.1), ready to use |

## Credits

- Equipviewer by Tako and Rubenator, BSD licence (at the top of `GearGrid.lua`).
- Drawing: [nui](https://github.com/jintawk/nui) by jintawk (BSD 3-Clause, see `plugin/NUI-LICENSE`).
  The art it draws is read from your own game install; none of it ships with the addon.
