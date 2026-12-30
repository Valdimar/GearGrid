--[[
        GearGrid: Equipviewer redrawn with nui.

        Based on Equipviewer 3.3.1 by Tako and Rubenator:
        Copyright © 2021, Rubenator
        All rights reserved.

        Redistribution and use in source and binary forms, with or without
        modification, are permitted provided that the following conditions are met:

            * Redistributions of source code must retain the above copyright
              notice, this list of conditions and the following disclaimer.
            * Redistributions in binary form must reproduce the above copyright
              notice, this list of conditions and the following disclaimer in the
              documentation and/or other materials provided with the distribution.
            * Neither the name of EquipViewer nor the
              names of its contributors may be used to endorse or promote products
              derived from this software without specific prior written permission.

        THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
        ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
        WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
        DISCLAIMED. IN NO EVENT SHALL Rubenator BE LIABLE FOR ANY
        DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
        (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
        LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
        ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
        (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
        SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
]]
_addon.name = 'GearGrid'
_addon.version = '2.9'
_addon.author = 'Valdimar @ Phoenix (from Equipviewer by Tako, Rubenator)'
_addon.commands = {'geargrid', 'gg'}

-- Says in chat when a newer version is on GitHub (once per load; see update_check.lua)
require('update_check').start({
    name    = 'GearGrid',
    version = _addon.version,
    url     = 'https://raw.githubusercontent.com/Valdimar/GearGrid/main/GearGrid.lua',
    page    = 'github.com/Valdimar/GearGrid',
})

require('luau')
local bit = require('bit')
local config = require('config')
local packets = require('packets')
local res = require('resources')
local extdata = require('extdata')

local ADDON = '[GearGrid]'
local function chat(msg, colour) windower.add_to_chat(colour or 207, ADDON .. ' ' .. msg) end

-------------------------------------------------------------------------------------------------
-- Slots. pos is the slot's place in the game's order (Equipviewer's 4 x 4 grid, row by row:
-- main sub range ammo / head neck ear ear / body hands ring ring / back waist legs feet). Other
-- layouts flow the same order into their own number of columns.
-------------------------------------------------------------------------------------------------
local slots = {
    [0]  = {name = 'main',       label = 'Main', long = 'Main',       pos = 0},
    [1]  = {name = 'sub',        label = 'Sub',  long = 'Sub',        pos = 1},
    [2]  = {name = 'range',      label = 'Range', long = 'Range',      pos = 2},
    [3]  = {name = 'ammo',       label = 'Ammo', long = 'Ammo',       pos = 3},
    [4]  = {name = 'head',       label = 'Head', long = 'Head',       pos = 4},
    [5]  = {name = 'body',       label = 'Body', long = 'Body',       pos = 8},
    [6]  = {name = 'hands',      label = 'Hands',long = 'Hands',      pos = 9},
    [7]  = {name = 'legs',       label = 'Legs', long = 'Legs',       pos = 14},
    [8]  = {name = 'feet',       label = 'Feet', long = 'Feet',       pos = 15},
    [9]  = {name = 'neck',       label = 'Neck', long = 'Neck',       pos = 5},
    [10] = {name = 'waist',      label = 'Waist',long = 'Waist',      pos = 13},
    [11] = {name = 'left_ear',   label = 'Ear1', long = 'Left Ear',   pos = 6},
    [12] = {name = 'right_ear',  label = 'Ear2', long = 'Right Ear',  pos = 7},
    [13] = {name = 'left_ring',  label = 'Ring1', long = 'Left Ring',  pos = 10},
    [14] = {name = 'right_ring', label = 'Ring2', long = 'Right Ring', pos = 11},
    [15] = {name = 'back',       label = 'Back', long = 'Back',       pos = 12},
}
for i = 0, 15 do slots[i].id = i; slots[i].item = 0 end

-- the state both renderers draw from
local state = {
    slots = slots,
    enc = 0,              -- encumbrance bit field, one bit per slot id
    hidden = {},          -- reasons to hide: zone, cutscene, login
    hover = nil,          -- slot id under the mouse (nui only)
}

-------------------------------------------------------------------------------------------------
-- Settings
-------------------------------------------------------------------------------------------------
local defaults = {
    pos = {x = 500, y = 500},
    size = 32,                       -- cell size: the icon's size (32 is the game's own)
    scale = 'ui',                    -- ui | one | a number (times the game's UI size)
    ui = 'nui',                      -- nui | classic
    frame = true,                    -- the game's window frame (off: a plain background)
    labels = true,                   -- slot names in empty cells
    tooltip = false,                 -- hover a cell to see its item (off by default: //gg hover on)
    tooltip_full = true,             -- the tooltip also shows augments and the item's description
    layout = '4x4',                  -- columns x rows: 4x4, 8x2, 2x8, 16x1, 1x16
    flash = 0.8,                     -- seconds a cell glows after its gear changes; 0 = off
    match_jobhud = true,             -- 4x4: as tall as Job-HUD's window (through Nexus), cells sized to fit
    jobhud_h = 0,                    -- Job-HUD's last window height (GearGrid units, frame included): kept when it's gone
    locked = false,
    ammo_text = {
        alpha = 230, red = 255, green = 255, blue = 255,
        stroke = {width = 1, alpha = 127, red = 0, green = 0, blue = 0},
        flags = {bold = true, italic = true},
    },
    icon = {alpha = 230, red = 255, green = 255, blue = 255},
    bg = {alpha = 72, red = 0, green = 0, blue = 0},
    show_encumbrance = true,
    show_ammo_count = true,
    hide_on_zone = true,
    hide_on_cutscene = true,
    shown = true,                    -- //gg show / hide (and Nexus's Show / Hide), per character
    gs_row = true,                   -- the GS light and Set line above the cells (nui display)
    gs_lines = 2,                    -- lines the set name may wrap onto (1-4); the row keeps this height
    ammo_warn = 0,                   -- ammo count orange at this many or fewer, red at half; 0 = off
    gs_sets = 2,                     -- sets named on the Set line (1-9): the weapons set and the base set; layers on top are left off
    left_justify = false,
    mouse_space = 'ui',              -- ui | window: what Windower's mouse event reports (see README)
    noshare = false,                 -- nui 'noshare' flag: keep own textures
}
local had_settings = windower.file_exists(windower.addon_path .. 'data/settings.xml')
settings = config.load(defaults)

-- One-time import of Equipviewer's global settings, so the grid starts where it was.
local function import_equipviewer()
    local marker = windower.addon_path .. 'data/imported_from_equipviewer.txt'
    if windower.file_exists(marker) then return end
    local done = function(note)
        local m = io.open(marker, 'w')
        if m then m:write(note .. '\n'); m:close() end
    end
    -- config.save(t, 'all') rewrites the whole file as one global section, dropping every
    -- character's section, so the import only runs on a brand-new settings file.
    if had_settings then done('skipped: GearGrid already had settings'); return end
    local f = io.open(windower.addon_path .. '../equipviewer/data/settings.xml', 'r')
    if not f then done('no Equipviewer settings found'); return end
    local xml = f:read('*a'); f:close()
    local g = xml:match('<global>(.-)</global>') or xml
    local function inner(s, tag) return s and s:match('<' .. tag .. '>(.-)</' .. tag .. '>') end
    local function num(s, tag) return tonumber(inner(s, tag) or '') end
    local function bool(s, tag)
        local v = inner(s, tag); if v == nil then return nil end
        return v:lower() == 'true'
    end
    local pos = inner(g, 'pos')
    settings.pos.x = num(pos, 'x') or settings.pos.x
    settings.pos.y = num(pos, 'y') or settings.pos.y
    settings.size = num(g, 'size') or settings.size
    local icon, bg = inner(g, 'icon'), inner(g, 'bg')
    settings.icon.alpha = num(icon, 'alpha') or settings.icon.alpha
    for _, k in ipairs({'alpha', 'red', 'green', 'blue'}) do settings.bg[k] = num(bg, k) or settings.bg[k] end
    for _, k in ipairs({'show_encumbrance', 'show_ammo_count', 'hide_on_zone', 'hide_on_cutscene', 'left_justify'}) do
        local v = bool(g, k); if v ~= nil then settings[k] = v end
    end
    config.save(settings, 'all')
    done('imported ' .. os.date('%Y-%m-%d %H:%M'))
    chat('Copied Equipviewer\'s position and options.')
end
if not windower.dir_exists(windower.addon_path .. 'data') then windower.create_dir(windower.addon_path .. 'data') end
import_equipviewer()
config.save(settings)

-------------------------------------------------------------------------------------------------
-- Equipment tracking (Equipviewer's logic)
-------------------------------------------------------------------------------------------------
local f_scale, uiscale = 1, 1

local dirty = true
local tip_dirty = false
local function mark() dirty = true end
local function mark_tip() tip_dirty = true end

local evdebug = false
local flash_pending = {}          -- slot ids whose gear just changed (turned into timers when drawn)
local flash_quiet_until = 0       -- os.time(): no flashes while the whole set is being refilled

local function read_slot(s)
    local equipment = windower.ffxi.get_items('equipment')
    if not equipment then return 0, 0 end
    s.bag = equipment[s.name .. '_bag']
    s.index = equipment[s.name]
    if not s.index or s.index == 0 then return 0, 0 end
    local item = windower.ffxi.get_items(s.bag, s.index)
    if not item then return 0, 0 end
    return item.id, item.count
end

local function update_slot(source, id, bag, index, item, count)
    local s = slots[id]
    if not s then return end
    s.bag = bag or s.bag
    s.index = index or s.index
    if not item then
        if bag and index and index ~= 0 then
            local it = windower.ffxi.get_items(bag, index)
            item, count = it and it.id or 0, it and it.count or 0
        elseif bag and index == 0 then
            item, count = 0, 0
        else
            item, count = read_slot(s)
        end
    end
    if item == 65535 then item = 0 end
    -- only a change the game reports (packets) flashes: not loading, logging in or //gg refresh
    local copy = s.moved and item ~= 0 and item == s.item      -- another copy of the same item
    local swapped = item ~= s.item or copy
    s.moved = nil
    local flash = swapped and source:sub(1, 2) == '0x' and os.time() >= flash_quiet_until
    if flash then flash_pending[id] = true end
    if evdebug then
        chat(('%s %s item=%d bag=%d index=%d%s%s'):format(source, s.name, item or -1, s.bag or -1, s.index or -1,
            copy and ' (another copy of the same item)' or '', flash and ', flash' or ''))
    end
    if item == 0 then
        s.item, s.count = 0, nil
    else
        s.item = item
        if s.name == 'ammo' then s.count = count or s.count or 0 end
    end
    mark()
end

local function update_all(source)
    for id = 0, 15 do update_slot(source, id) end
end

local function clear_all()
    flash_quiet_until = os.time() + 3     -- the game resends every slot after a job change or login
    for id = 0, 15 do
        local s = slots[id]
        s.item, s.count, s.bag, s.index = 0, nil, nil, nil
    end
    mark()
end

-------------------------------------------------------------------------------------------------
-- Layout, in Lua units (UI pixels at the default scale)
-------------------------------------------------------------------------------------------------
local GAP = 4                -- between cells
local PAD = 12               -- frame edge to the cells, left/right/bottom
local PAD_TOP = 14           -- frame top to the cells, no title
local PAD_TOP_TITLE = 20     -- with a title on the top rule
local PAD_BARE = 4           -- frame off: background edge to the cells
local TITLE = 'GearGrid'     -- always the frame's title

local wtmetrics = nil             -- window-title font advances (nui), set when nui starts

-- the frame's title ends 47 units from the right edge (as the game places its own); with the left
-- corner (24) that's how wide the frame must be for the title to stay on it
local function title_need(t)
    if t == '' then return 0 end
    local w = 0
    for i = 1, #t do
        local b = t:byte(i)
        if b < 0x20 or b > 0x7E then b = 0x3F end
        w = w + (wtmetrics and wtmetrics[b - 0x1F] or 7)
    end
    return w + 47 + 24
end

-- columns x rows
local LAYOUTS = {['4x4'] = {4, 4}, ['8x2'] = {8, 2}, ['2x8'] = {2, 8}, ['16x1'] = {16, 1}, ['1x16'] = {1, 16}}
local LAYOUT_ORDER = {'4x4', '8x2', '2x8', '16x1', '1x16'}
local function layout_name()
    local n = tostring(settings.layout or '4x4'):lower()
    return LAYOUTS[n] and n or '4x4'
end
local function layout_dims()
    local l = LAYOUTS[layout_name()]
    return l[1], l[2]
end

-- Which cell (counted row by row) each slot id sits in. 4x4, 16x1 and 1x16 use the game's order
-- (the slot's pos). 8x2 has its own order, and 2x8 is 8x2 turned on its side:
--   8x2:  main  sub   range ammo  ear1  ear2  ring1 ring2
--         head  body  hands legs  feet  neck  waist back
--   2x8:  main/head, sub/body, range/hands, ammo/legs, ear1/feet, ear2/neck, ring1/waist, ring2/back
local ORDER_8x2 = {0, 1, 2, 3, 11, 12, 13, 14,   4, 5, 6, 7, 8, 9, 10, 15}   -- slot ids, cell by cell
local CELL_8x2, CELL_2x8 = {}, {}
for cell = 0, 15 do
    local id = ORDER_8x2[cell + 1]
    local row, col = math.floor(cell / 8), cell % 8
    CELL_8x2[id] = cell
    CELL_2x8[id] = col * 2 + row                  -- 8x2's columns become rows
end
local function slot_cell(id)
    local n = layout_name()
    if n == '8x2' then return CELL_8x2[id] end
    if n == '2x8' then return CELL_2x8[id] end
    return slots[id].pos
end
state.cell = slot_cell                              -- the classic display uses it too

-- The GearSwap row (GS light + the set being equipped), above the cells. Only the nui display
-- draws it; gs_row_live is set once the display is chosen.
local GS_LINE = 17          -- one line of the game font
local function gs_lines() return math.max(1, math.min(4, math.floor(tonumber(settings.gs_lines) or 2))) end
local gs_row_lines   -- set below: one line while GearSwap is off (nothing to name), else gs_lines()
local function gs_row_h() return 3 + gs_row_lines() * GS_LINE end   -- 1 line = 20, 2 = 37
local gs_row_live = false

local mode, nexus   -- set further down (the renderer, Nexus's client)

-- Job-HUD's window height in GearGrid's units, from Nexus (4x4 only), or nil.
-- Nexus reports windows in window pixels with room for the frame (nexus.box: 16 above, 4 below).
local function jobhud_target()
    if not settings.match_jobhud or settings.layout ~= '4x4' or mode ~= 'nui' then return nil end
    local list = nexus and nexus.windows and nexus.windows() or {}
    local rs = list['Job-HUD']
    local r = rs and rs[1]
    local h
    if r and r[4] and r[4] > 0 then h = r[4] / f_scale
    else h = tonumber(settings.jobhud_h) or 0 end   -- Job-HUD unloaded or hidden: its last height
    if h <= 0 then return nil end
    return h - (settings.frame and 20 or 8)
end

-- Remember Job-HUD's height (per character) so the 4x4 grid keeps it when Job-HUD isn't there.
local function remember_jobhud()
    local list = nexus and nexus.windows and nexus.windows() or {}
    local r = list['Job-HUD'] and list['Job-HUD'][1]
    if not (r and r[4] and r[4] > 0) then return end
    local h = math.floor(r[4] / f_scale + 0.5)
    if h ~= tonumber(settings.jobhud_h) then settings.jobhud_h = h; config.save(settings) end
end

local function geometry()
    local cols, rows = layout_dims()
    local size = settings.size
    local title = settings.frame and TITLE or ''
    local pad, top
    if not settings.frame then pad, top = PAD_BARE, PAD_BARE
    else pad, top = PAD, (title ~= '' and PAD_TOP_TITLE or PAD_TOP) end
    local row_y = top
    if gs_row_live and settings.gs_row then top = top + gs_row_h() end
    -- 4x4 beside Job-HUD: cells sized so the window is exactly as tall as Job-HUD's
    local target, extra = jobhud_target(), 0
    if target then
        local fit = math.floor((target - top - pad - (rows - 1) * GAP) / rows)
        size = math.max(12, math.min(96, fit))
        extra = math.max(0, math.floor(target - (top + rows * size + (rows - 1) * GAP + pad) + 0.5))
    end
    local pitch = size + GAP
    local w = pad * 2 + pitch * cols - GAP
    local h = top + pitch * rows - GAP + pad + extra
    local padx = pad
    local need = title_need(title)
    if need > w then padx = pad + math.floor((need - w) / 2); w = padx * 2 + pitch * cols - GAP end
    return {x = settings.pos.x, y = settings.pos.y, w = w, h = h, pad = padx, top = top, size = size, pitch = pitch,
            cols = cols, rows = rows, row_y = settings.pos.y + row_y}
end

local function cell_xy(g, order)
    local col, row = order % g.cols, math.floor(order / g.cols)
    return g.x + g.pad + col * g.pitch, g.y + g.top + row * g.pitch
end

-- keep the grid on screen (a smaller resolution, another character's spot, a new scale)
local function screen_units()
    local ws = windower.get_windower_settings()
    return ws.x_res / f_scale, ws.y_res / f_scale
end

local function clamp_pos()
    local g = geometry()
    local sw, sh = screen_units()
    local x = math.max(0, math.min(settings.pos.x, sw - g.w))
    local y = math.max(0, math.min(settings.pos.y, sh - g.h))
    local moved = x ~= settings.pos.x or y ~= settings.pos.y
    settings.pos.x, settings.pos.y = math.floor(x), math.floor(y)
    return moved
end

local function encumbered(id) return bit.band(state.enc, bit.lshift(1, id)) ~= 0 end

local function is_hidden() return next(state.hidden) ~= nil end

-------------------------------------------------------------------------------------------------
-- The nui renderer
-------------------------------------------------------------------------------------------------
local nui, L
local nui_state = 'off'           -- off | waiting | live | failed
local nui_msg = ''
local next_try = 0
local said_waiting = false
local moji = nil
local enc_tex = nil
local wintype_now = nil
local tmetrics = nil              -- nameplate serif glyph table, for measuring tooltip names

local LAYER_GRID, LAYER_FLASH, LAYER_TIP = 1, 3, 2
local Z_GRID, Z_FLASH, Z_TIP = 10, 11, 12

local DIM, WHITE, GOLD, RED = 'A8B0BCFF', 'FFFFFFFF', 'FFD98AFF', 'FF6B5AFF'

local function hex2(n) return ('%02X'):format(math.max(0, math.min(255, math.floor(n + 0.5)))) end
local function rgba(t, a) return hex2(t.red) .. hex2(t.green) .. hex2(t.blue) .. hex2(a or t.alpha) end

local function text_width(s)
    local w = 0
    for i = 1, #s do
        local b = s:byte(i)
        if b < 0x20 or b > 0x7F then b = 0x3F end
        w = w + (moji and moji[b - 0x1F] or 7)
    end
    return w
end

local function compute_scale()
    local ws = windower.get_windower_settings()
    uiscale = ws.x_res / ws.ui_x_res
    local sc = settings.scale
    if sc == 'one' then f_scale = 1
    elseif tonumber(sc) then f_scale = uiscale * tonumber(sc)
    else f_scale = uiscale end
    f_scale = math.max(0.25, math.min(4, f_scale))   -- nui's range for f
    return ws
end

local function apply_screen()
    local ws = compute_scale()
    if nui then nui.screen(ws.x_res, ws.y_res, true, f_scale) end
end

-- mouse event coordinates -> Lua units
local function mouse_to_lua(x, y)
    if settings.mouse_space == 'window' then return x / f_scale, y / f_scale end
    return x * uiscale / f_scale, y * uiscale / f_scale
end

-------------------------------------------------------------------------------------------------
-- GearSwap: what the hook (gearswap/GearGrid-Hook.lua, loaded by GearSwap) tells us, plus the
-- equip packets GearSwap sends, which show it's running even without the hook.
-------------------------------------------------------------------------------------------------
local GS_BEAT_TIMEOUT = 25        -- seconds without a heartbeat: GearSwap is off
local GS_SEEN_WINDOW = 60         -- seconds an equip packet from GearSwap counts as "running"
local gs = {beat = -1e9, off = true, set = nil, job = nil, seen = -1e9}
local HOOK_CURRENT = '1.11'      -- the gearswap/GearGrid-Hook.lua this GearGrid ships
local HOOK_SAFE = '1.10'         -- older hooks can crash the game (set name not capped)

-- '1.9' < '1.10': compared piece by piece, like the update check
local function version_less(a, b)
    local pa, pb = {}, {}
    for n in tostring(a):gmatch('%d+') do pa[#pa + 1] = tonumber(n) end
    for n in tostring(b):gmatch('%d+') do pb[#pb + 1] = tonumber(n) end
    for i = 1, math.max(#pa, #pb) do
        local x, y = pa[i] or 0, pb[i] or 0
        if x ~= y then return x < y end
    end
    return false
end

-- 'on' (the hook is reporting), 'nohook' (GearSwap is swapping, no hook), or 'off'
local function gs_status()
    local now = os.time()
    if not gs.off and now - gs.beat <= GS_BEAT_TIMEOUT then return 'on' end
    if now - gs.seen <= GS_SEEN_WINDOW then return 'nohook' end
    return 'off'
end

function gs_row_lines() return gs_status() == 'on' and gs_lines() or 1 end

-- Job-HUD's indicator lights: a coloured box with a white label
local GS_LIGHT = {on = '2E8B3EFF', nohook = 'B07A1EFF', off = 'B03A2EFF'}

local function fit_text(t, w)
    if text_width(t) <= w then return t end
    while #t > 0 and text_width(t .. '...') > w do t = t:sub(1, -2) end
    return t .. '...'
end

-- Set paths from the hook made short enough for the row: precast.WS.Stardiver -> WS Stardiver,
-- engaged.Acc.PDT -> Engaged Acc PDT, precast.JA.Jump -> Jump. Parts stay joined with " + ".
local GS_SHORT = {
    {'^precast%.WS%.', 'WS '}, {'^precast%.JA%.', ''}, {'^precast%.FC', 'Fast Cast'},
    {'^precast%.', 'Pre '}, {'^midcast%.', 'Mid '}, {'^engaged', 'Engaged'}, {'^idle', 'Idle'},
    {'^defense%.', 'Def '}, {'^weapons%.', ''}, {'^buff%.', 'Buff '},
}
local function gs_short(full)
    local parts = {}
    for part in (full .. ' + '):gmatch('(.-) %+ ') do
        part = part:match('.*%.sets%.(.+)$') or part     -- an older hook sent "idle.sets.idle.sets.idle"
        for _, r in ipairs(GS_SHORT) do
            local p, n = part:gsub(r[1], r[2])
            if n > 0 then part = p; break end
        end
        parts[#parts + 1] = (part:gsub('%.', ' '):gsub('^%s+', ''):gsub('%s+$', ''))
    end
    -- Only the first few: the weapons set and the base set (Idle, Engaged, WS ...). The layers a
    -- library adds on top (DuskIdle, NightIdle, Kiting, ExtraRegen) stay in //gg gs status.
    local keep = math.max(1, math.min(9, math.floor(tonumber(settings.gs_sets) or 2)))
    while #parts > keep do table.remove(parts) end
    return table.concat(parts, ' + ')
end

local function draw_gs_row(b, g)
    local st = gs_status()
    local x, y = g.x + g.pad, g.row_y
    local lw, lh = 26, 16
    b:rect(x, y + 1, x + lw, y + 1 + lh, '0A0C10E0')
    b:rect(x + 1, y + 2, x + lw - 1, y + lh, GS_LIGHT[st])
    b:text(x + (lw - text_width('GS')) / 2, y + 1, 'GS', WHITE)
    local tx = x + lw + 6
    local room = g.x + g.w - g.pad - tx
    local text, col
    if st == 'on' then
        text, col = gs.set and gs_short(gs.set) or 'GearSwap on', gs.set and WHITE or DIM
    elseif st == 'nohook' then
        text, col = 'No hook (see README)', DIM
    else
        text, col = 'GearSwap off', DIM
    end
    -- wrap at spaces onto the row's lines; whatever is left over is cut with "..."
    local lines, cur = {}, ''
    local words = {}
    for w in text:gmatch('%S+') do words[#words + 1] = w end
    -- the first line starts after the light; later lines use the row's full width, under it
    local full = g.x + g.w - g.pad - x
    local function room_of(n) return n == 1 and room or full end
    local i, max = 1, gs_row_lines()
    while i <= #words do
        local try = cur == '' and words[i] or (cur .. ' ' .. words[i])
        if text_width(try) <= room_of(#lines + 1) or cur == '' then
            cur = try
            i = i + 1
        else
            lines[#lines + 1] = cur
            cur = ''
            if #lines == max then break end
        end
    end
    if #lines < max and cur ~= '' then lines[#lines + 1] = cur; cur = '' end
    if i <= #words then                      -- more than fits: the last line ends in "..."
        local rest = {lines[#lines]}
        for k = i, #words do rest[#rest + 1] = words[k] end
        lines[#lines] = fit_text(table.concat(rest, ' '), room_of(#lines))
    end
    for n, l in ipairs(lines) do
        b:text(n == 1 and tx or x, y + 1 + (n - 1) * GS_LINE, fit_text(l, room_of(n)), col)
    end
end

-- width of a string in the nameplate serif at `px` cap height (nui's own title_width)
local function title_width(str, px)
    if not tmetrics or not tmetrics[0x4D - 0x1F] then return text_width(str) end
    local k = px / tmetrics[0x4D - 0x1F][2]
    local w = 0
    for i = 1, #str do
        local b = str:byte(i)
        if b < 0x20 or b > 0x7E then b = 0x3F end
        local gl = tmetrics[b - 0x1F]
        w = w + (b == 0x20 and 4 or (gl and gl[1] or 7)) * k
    end
    return w
end

-- An empty cell's slot name, as the game's equipment window writes it (Main, Ear1, Waist...), in the
-- nameplate serif, as large as fits the cell (smaller cells get smaller letters, never a missing name).
local function draw_label(b, x, y, size, label)
    if tmetrics then
        local px = math.max(5, math.floor(size * 0.3))
        while px > 5 and title_width(label, px) > size - 4 do px = px - 1 end
        local w = title_width(label, px)
        b:title(x + (size - w) / 2, y + (size - px) / 2, px, label, 'D0D4DCA0')
    else
        local w = text_width(label)   -- no serif: the body font, centred even if a 5-letter name runs a little wide
        b:text(x + (size - w) / 2, y + (size - 16) / 2, label, 'FFFFFF50')
    end
end

-- A small padlock in the top-right corner of a slot GearSwap won't swap (gs disable), read from the hook.
local function draw_lock(b, x, y, size)
    local u = math.max(1, math.floor(size / 32 + 0.5))          -- 1 at the usual 32, 2 at 64
    local w, h = 7 * u, 6 * u
    local lx, ly = x + size - w - 2 * u, y + 2 * u + 3 * u
    b:rect(lx - u, ly - 4 * u, lx + w + u, ly + h + u, '000000A0')  -- dark backing
    b:rect(lx + u, ly - 3 * u, lx + 2 * u, ly, 'E8C060FF')         -- shackle, left
    b:rect(lx + w - 2 * u, ly - 3 * u, lx + w - u, ly, 'E8C060FF') -- shackle, right
    b:rect(lx + u, ly - 3 * u, lx + w - u, ly - 2 * u, 'E8C060FF') -- shackle, top
    b:rect(lx, ly, lx + w, ly + h, 'E8C060FF')                     -- body
    b:rect(lx + 3 * u, ly + 2 * u, lx + 4 * u, ly + 4 * u, '3A2A10FF') -- keyhole
end

local function draw_grid()
    local g = geometry()
    local b = L.new()
    local size = g.size
    if settings.frame then
        b:window(g.x, g.y, g.w, g.h, TITLE)
    else
        b:rect(g.x, g.y, g.x + g.w, g.y + g.h, rgba(settings.bg))
    end
    if gs_row_live and settings.gs_row then draw_gs_row(b, g) end
    local icon_col = rgba(settings.icon)
    for id = 0, 15 do
        local s = slots[id]
        local x, y = cell_xy(g, slot_cell(id))
        -- the cell's well: dark inside, a darker top-left edge, a lighter bottom-right edge
        b:rect(x - 1, y - 1, x + size + 1, y + size + 1, '00000078')
        b:rect(x - 1, y - 1, x + size + 1, y, '05070AD0')
        b:rect(x - 1, y, x, y + size + 1, '05070AD0')
        b:rect(x - 1, y + size, x + size + 1, y + size + 1, '6A7484A0')
        b:rect(x + size, y - 1, x + size + 1, y + size + 1, '6A7484A0')
        local enc = settings.show_encumbrance and encumbered(id)
        if s.item ~= 0 then
            b:icon(x, y, size, s.item, icon_col, enc)
        elseif settings.labels then
            draw_label(b, x, y, size, s.label)
        end
        if enc then
            b:rect(x, y, x + size, y + size, 'C0202050')
            if enc_tex then b:pic(enc_tex, x, y, size, size, 0, 0, 32, 32, 'FFFFFF' .. hex2(settings.icon.alpha * 0.8), 'linear')
            else
                b:rect(x, y, x + size, y + 1, RED); b:rect(x, y + size - 1, x + size, y + size, RED)
                b:rect(x, y, x + 1, y + size, RED); b:rect(x + size - 1, y, x + size, y + size, RED)
            end
        end
        if s.name == 'ammo' and settings.show_ammo_count and s.item ~= 0 and s.count and s.count > 1 then
            local t = tostring(s.count)
            local w = text_width(t)
            local tx = settings.left_justify and (x + 1) or (x + size - w - 1)
            local ty = y + size - 15
            b:rect(tx - 1, ty + 1, tx + w + 1, ty + 15, '000000A0')
            local warn = tonumber(settings.ammo_warn) or 0
            local col = rgba(settings.ammo_text)
            if warn > 0 and s.count <= math.max(1, math.floor(warn / 2)) then col = RED
            elseif warn > 0 and s.count <= warn then col = 'FFA040FF' end
            b:text(tx, ty, t, col)
        end
        if gs.locks and gs.locks[id] and gs_status() == 'on' then draw_lock(b, x, y, size) end
        if state.hover == id and settings.tooltip then   -- the hover highlight goes with the tooltip
            b:rect(x, y, x + size, y + size, 'FFFFFF18')
            b:rect(x - 1, y - 1, x + size + 1, y, GOLD); b:rect(x - 1, y + size, x + size + 1, y + size + 1, GOLD)
            b:rect(x - 1, y, x, y + size, GOLD); b:rect(x + size, y, x + size + 1, y + size, GOLD)
        end
    end
    local ok, err = nui.layer(LAYER_GRID, Z_GRID, b:out())
    if not ok and err then chat('nui refused the grid layer: ' .. tostring(err), 167) end
end

local mouse_lua = {x = 0, y = 0}

local BLUE, BODY = '9FD2FFFF', 'D8DCE4FF'
local NAME_PX = 18

local function ascii(str) return (str:gsub('[^\32-\126]', '?')) end

-- what the tooltip says for a slot, worked out once per item and not on every mouse move
local tip_cache = {}
local function tip_data(id)
    local s = slots[id]
    local key = table.concat({id, s.item, tostring(s.count), tostring(encumbered(id)), tostring(settings.tooltip_full),
        tostring(s.bag), tostring(s.index)}, ':')
    if tip_cache.key == key then return tip_cache.data end
    local d = {item = s.item, rows = {}}
    if s.item ~= 0 then
        local r = res.items[s.item]
        d.name = ascii(r and (r.en or r.name) or ('Item ' .. s.item))
        d.sub = s.long
        local bag = s.bag and res.bags[s.bag]
        if bag and (bag.en or bag.name) then d.sub = d.sub .. ' - ' .. (bag.en or bag.name) end
        if s.name == 'ammo' and s.count and s.count > 1 then d.sub = d.sub .. '   x' .. s.count end
        if settings.tooltip_full then
            if s.bag and s.index and s.index ~= 0 then
                local it = windower.ffxi.get_items(s.bag, s.index)
                local ok, dec = pcall(extdata.decode, it)
                if ok and type(dec) == 'table' and type(dec.augments) == 'table' then
                    for _, a in ipairs(dec.augments) do
                        if type(a) == 'string' and a ~= '' and a ~= 'none' then d.rows[#d.rows + 1] = {ascii(a), BLUE} end
                    end
                end
            end
            local desc = res.item_descriptions and res.item_descriptions[s.item]
            desc = desc and (desc.en or desc.english)
            if desc and desc ~= '' then
                d.rule = #d.rows + 1                  -- a line between the augments and the description
                for line in (desc .. '\n'):gmatch('(.-)\r?\n') do d.rows[#d.rows + 1] = {ascii(line), BODY} end
            end
        end
    else
        d.name = s.long
        d.sub = 'Empty'
    end
    if encumbered(id) then d.rows[#d.rows + 1] = {'Encumbered', RED} end
    tip_cache.key, tip_cache.data = key, d
    return d
end

local function draw_tip()
    local id = state.hover
    if not settings.tooltip or id == nil then nui.layer(LAYER_TIP); return end
    local d = tip_data(id)
    local has_icon = d.item ~= 0
    local tx = has_icon and 54 or 16                -- text column, right of the icon
    local w = math.max(tx + title_width(d.name, NAME_PX), tx + text_width(d.sub))
    for _, r in ipairs(d.rows) do w = math.max(w, 16 + text_width(r[1])) end
    w = math.floor(w + 16)
    local head = 44                                  -- icon / name / slot block
    local h = 12 + head + #d.rows * 17 + (d.rule and 6 or 0) + (#d.rows > 0 and 4 or 0) + 8
    local sw, sh = screen_units()
    local x, y = mouse_lua.x + 18, mouse_lua.y + 18
    if x + w > sw then x = mouse_lua.x - w - 8 end
    if y + h > sh then y = math.max(0, sh - h) end
    x = math.max(0, x)
    local b = L.new()
    b:window(x, y, w, h, '', true)
    local top = y + 12
    if has_icon then b:icon(x + 14, top, 32, d.item) end
    if tmetrics then b:title(x + tx, top + 2, NAME_PX, d.name, GOLD)   -- y is the top of the capitals
    else b:text(x + tx, top + 2, d.name, GOLD) end
    b:text(x + tx, top + 22, d.sub, DIM)
    local ry = top + head + 4
    for i, r in ipairs(d.rows) do
        if d.rule == i then
            if i > 1 then b:rect(x + 14, ry + 1, x + w - 14, ry + 2, '55606EFF') end
            ry = ry + 6
        end
        b:text(x + 16, ry, r[1], r[2])
        ry = ry + 17
    end
    nui.layer(LAYER_TIP, Z_TIP, b:out())
end

-------------------------------------------------------------------------------------------------
-- Flash on swap: a cell glows gold when its gear changes, then fades out
-------------------------------------------------------------------------------------------------
local flash_until = {}            -- slot id -> nui.us() time (seconds) the glow ends
local flashing = false

local function now_s() return nui.us() / 1e6 end

local function start_flashes()
    local dur = tonumber(settings.flash) or 0
    if dur > 0 and next(flash_pending) then
        local t = now_s() + dur
        for id in pairs(flash_pending) do flash_until[id] = t end
        flashing = true
    end
    flash_pending = {}
end

local function draw_flash()
    local dur = tonumber(settings.flash) or 0
    local now = now_s()
    local g = geometry()
    local b = L.new()
    local any = false
    for id, t_end in pairs(flash_until) do
        local left = t_end - now
        if left <= 0 or dur <= 0 then
            flash_until[id] = nil
        else
            any = true
            local f = left / dur
            f = f * f                                  -- fades fast, then lingers a little
            local size = g.size
            local x, y = cell_xy(g, slot_cell(id))
            local fill = 'FFD98A' .. hex2(0x70 * f)
            local edge = 'FFD98A' .. hex2(0xFF * f)
            b:rect(x, y, x + size, y + size, fill)
            b:rect(x - 2, y - 2, x + size + 2, y, edge); b:rect(x - 2, y + size, x + size + 2, y + size + 2, edge)
            b:rect(x - 2, y, x, y + size, edge); b:rect(x + size, y, x + size + 2, y + size, edge)
        end
    end
    if any then nui.layer(LAYER_FLASH, Z_FLASH, b:out())
    else nui.layer(LAYER_FLASH); flashing = false end
end

local function nui_clear()
    if nui and nui_state == 'live' then nui.layer(LAYER_GRID); nui.layer(LAYER_FLASH); nui.layer(LAYER_TIP) end
    flash_until, flash_pending, flashing = {}, {}, false
end

local function nui_render()
    if nui_state ~= 'live' then return end
    if is_hidden() or not windower.ffxi.get_info().logged_in then nui_clear(); return end
    draw_grid()
    start_flashes()
    if flashing then draw_flash() end
    draw_tip()
end

local function nui_try_start()
    local ok, msg, retry = nui.start(nil, settings.noshare and 'noshare' or nil)
    nui_msg = tostring(msg or '')
    if ok then
        nui_state = 'live'
        local m = nui.metrics()
        moji = m.moji
        wtmetrics = m.wtitle
        tmetrics = m.title_font ~= false and m.title or nil
        local ttype = nui.wtread()
        if type(ttype) == 'number' and ttype >= 1 and ttype <= 8 then nui.wintype(ttype); wintype_now = ttype end
        local h = nui.tex_load(windower.addon_path .. 'encumbrance.png', 32, 32)
        enc_tex = type(h) == 'number' and h or nil
        if said_waiting then chat('nui is drawing now.') end
        mark()
    elseif retry then
        nui_state = 'waiting'
        next_try = os.time() + math.max(retry / 1000, 1)
        if not said_waiting then chat('Waiting for the game\'s renderer before drawing...'); said_waiting = true end
    else
        nui_state = 'failed'
        chat('nui can\'t draw: ' .. nui_msg, 167)
        chat('Switching to the classic display for this session (//gg ui says why).', 167)
        return false
    end
    return true
end

-------------------------------------------------------------------------------------------------
-- Choosing the renderer
-------------------------------------------------------------------------------------------------
local classic = nil
mode = 'nui'

local function start_classic()
    mode = 'classic'
    classic = require('classic')
    classic.init(settings, state, function() return f_scale, uiscale end, geometry, cell_xy)
    mark()
end

local function start_nui()
    package.cpath = windower.addon_path .. 'libs/?.dll;' .. package.cpath
    local ok, mod = pcall(require, '_geargrid')
    if not ok or type(mod) ~= 'table' then
        nui_msg = 'libs/_geargrid.dll not loaded: ' .. tostring(mod)
        chat('libs/_geargrid.dll is missing or won\'t load; using the classic display. See the README to build it.', 167)
        return false
    end
    nui = mod
    L = require('nui_layer')
    apply_screen()
    nui_state = 'waiting'
    if nui_try_start() == false then return false end
    return true
end

compute_scale()
clamp_pos()        -- not saved: a smaller resolution today shouldn't move it for good
if settings.ui == 'classic' or not start_nui() then start_classic() end
gs_row_live = (mode == 'nui')

-------------------------------------------------------------------------------------------------
-- Nexus (Valdimar's manager for nui addons): nexus_client.lua finds it on nui's shared draw bus,
-- registers GearGrid and reports where the grid is, so Nexus can order the windows and drive
-- Show / Hide / Lock / Unlock with GearGrid's own commands. With no Nexus loaded it sends nothing.
-------------------------------------------------------------------------------------------------
local function apply_shown() state.hidden.user = (settings.shown == false) or nil end
apply_shown()

nexus = require('nexus_client')
nexus.setup{
    nui = function() return mode == 'nui' and nui or nil end,
    rects = function()
        if mode ~= 'nui' or nui_state ~= 'live' or is_hidden() then return {} end
        if not windower.ffxi.get_info().logged_in then return {} end
        local g = geometry()
        return {nexus.box(g.x, g.y, g.w, g.h, f_scale, not settings.frame)}
    end,
    state = function()
        return {shown = not is_hidden(), locked = settings.locked and true or false}
    end,
    verbs = {show = 'show', hide = 'hide', toggle = 'toggle', lock = 'lock', unlock = 'unlock'},
    -- (Nexus 1.1) where the other windows are: Job-HUD's height sets the 4x4 grid's
    on_windows = function()
        remember_jobhud()
        local t = jobhud_target()
        local key = t and math.floor(t + 0.5) or false
        if key ~= state.jobhud_h then state.jobhud_h = key; clamp_pos(); mark() end
    end,
}
nexus.watch(true)

local function render()
    dirty, tip_dirty = false, false
    if mode == 'classic' then classic.render() else nui_render() end
end

-------------------------------------------------------------------------------------------------
-- Frame loop
-------------------------------------------------------------------------------------------------
local next_wt = 0
windower.register_event('prerender', function()
    nexus.tick()
    if gs_row_live and settings.gs_row and os.time() ~= gs.checked then
        gs.checked = os.time()
        local st = gs_status()
        if st ~= gs.shown_status then gs.shown_status = st; clamp_pos(); mark() end
    end
    if mode == 'nui' then
        if nui_state == 'waiting' and os.time() >= next_try then
            if nui_try_start() == false then
                nui = nil
                start_classic()
            end
        elseif nui_state == 'live' and os.time() >= next_wt then
            next_wt = os.time() + 2
            local t = nui.wtread()
            if type(t) == 'number' and t >= 1 and t <= 8 and t ~= wintype_now then nui.wintype(t); wintype_now = t; mark() end
        end
    end
    if mode ~= 'nui' then flash_pending = {} end
    if dirty then render()
    elseif flashing and mode == 'nui' and nui_state == 'live' then
        draw_flash()
        if tip_dirty then tip_dirty = false; if not is_hidden() then draw_tip() end end
    elseif tip_dirty then
        tip_dirty = false
        if mode == 'nui' and nui_state == 'live' and not is_hidden() then draw_tip() end
    end
end)

-------------------------------------------------------------------------------------------------
-- Mouse: hover, drag, and keeping clicks on the grid from the game
-------------------------------------------------------------------------------------------------
local drag = nil

local function hit(mx, my)
    local g = geometry()
    if mx < g.x or my < g.y or mx >= g.x + g.w or my >= g.y + g.h then return false end
    for id = 0, 15 do
        local cx, cy = cell_xy(g, slot_cell(id))
        if mx >= cx - 1 and my >= cy - 1 and mx < cx + g.size + 1 and my < cy + g.size + 1 then return true, id end
    end
    return true, nil
end

windower.register_event('mouse', function(type, x, y, delta, blocked)
    if mode ~= 'nui' or nui_state ~= 'live' or is_hidden() then return end
    local mx, my = mouse_to_lua(x, y)
    mouse_lua.x, mouse_lua.y = mx, my
    if type == 0 then
        if drag then
            settings.pos.x = math.floor(mx - drag.dx + 0.5)
            settings.pos.y = math.floor(my - drag.dy + 0.5)
            clamp_pos()
            mark()
            return true
        end
        local inside, id = hit(mx, my)
        if not settings.tooltip then id = nil end          -- hover off: nothing to redraw
        if id ~= state.hover then state.hover = id; mark()
        elseif id ~= nil and settings.tooltip then mark_tip() end   -- the tooltip follows the mouse
        return
    end
    local inside = hit(mx, my)
    -- type is the Windows message minus 0x200: 1/2 left down/up, 3 left double-click,
    -- 4/5 right down/up, 6 right double-click, 7/8/9 middle, 10 wheel
    if type == 1 then
        if drag then drag = nil; config.save(settings) end   -- the last release happened outside the game
        if not inside then return end
        if not settings.locked then
            drag = {dx = mx - settings.pos.x, dy = my - settings.pos.y}
            state.hover = nil
            mark()
        end
        return true
    elseif type == 2 then
        if drag then
            drag = nil
            config.save(settings)
            return true
        end
        if inside then return true end
    elseif type >= 3 and type <= 9 then
        if inside or drag then return true end
    end
end)

-------------------------------------------------------------------------------------------------
-- Game events
-------------------------------------------------------------------------------------------------
windower.register_event('login', function()
    state.hidden.login = nil
    apply_shown()      -- shown / hidden is per character
    clamp_pos()        -- config has just loaded this character's spot
    flash_quiet_until = os.time() + 3
    update_all('login')
end)

-- config reloads the settings on 'load' (after this file has run), so clamp again after it
windower.register_event('load', function()
    apply_shown()
    clamp_pos()
    mark()
end)

windower.register_event('logout', function()
    state.hidden.login = true
    state.hover, drag = nil, nil
    clear_all()
end)

windower.register_event('incoming chunk', function(id, original)
    if id == 0x050 then -- Equip/Unequip
        local p = packets.parse('incoming', original)
        local index, slot, bag = p['Inventory Index'], p['Equipment Slot'], p['Inventory Bag']
        if slots[slot] then
            local s = slots[slot]
            if (s.bag ~= bag or s.index ~= index) and s.item ~= 0 then s.moved = true end
            s.bag, s.index = bag, index
            update_slot:schedule(0, '0x050', slot, bag, index)
        end
    elseif id == 0x020 or id == 0x01F or id == 0x01E then -- item update / assign / count
        local p = packets.parse('incoming', original)
        local bag, index = p['Bag'], p['Index']
        local found
        for sid = 0, 15 do
            local s = slots[sid]
            if s.bag == bag and s.index == index then found = sid; break end
        end
        if found then
            if p['Status'] ~= 5 and p['Count'] == 0 then
                update_slot:schedule(0, ('0x%03X'):format(id), found, 0, 0, 0)
                return
            end
            local count = p['Count'] or 0
            if found == 3 then slots[3].count = count; mark() end
            update_slot:schedule(0, ('0x%03X'):format(id), found, bag, index, p['Item'], count)
        end
    elseif id == 0x01B then -- Job Info: encumbrance flags
        local p = packets.parse('incoming', original)
        state.enc = p['Encumbrance Flags'] or 0
        mark()
    elseif id == 0x00A then -- zone finished
        state.hidden.zone = nil
        mark()
    elseif id == 0x00B then -- zoning
        if settings.hide_on_zone then state.hidden.zone = true; state.hover = nil; drag = nil; mark() end
    end
end)

windower.register_event('outgoing chunk', function(id, original, modified, injected)
    if id == 0x100 then clear_all() end -- job change
    -- GearSwap equips by sending its own 0x051 (equip set) / 0x050 (equip) packets
    if injected and (id == 0x051 or id == 0x050) then
        local was = gs_status()
        gs.seen = os.time()
        if gs_status() ~= was then mark() end
    end
end)

windower.register_event('status change', function(new)
    if new == 4 and settings.hide_on_cutscene then
        state.hidden.cutscene = true; state.hover = nil; drag = nil
    else
        state.hidden.cutscene = nil
    end
    mark()
end)

windower.register_event('unload', function()
    nexus.unload()
    if nui then
        nui_clear()
        if nui_state == 'live' or nui_state == 'waiting' then nui.stop() end
    end
    if classic then classic.destroy() end
end)

-------------------------------------------------------------------------------------------------
-- Commands
-------------------------------------------------------------------------------------------------
local function onoff(v) return v and 'on' or 'off' end
local function toggle(key, arg)
    if arg == 'on' or arg == 'true' or arg == '1' then settings[key] = true
    elseif arg == 'off' or arg == 'false' or arg == '0' then settings[key] = false
    else settings[key] = not settings[key] end
    config.save(settings)
    mark()
    return settings[key]
end
local function alpha_arg(a)
    a = tonumber(a)
    if not a then return nil end
    if a > 0 and a <= 1 then return math.floor(255 * a) end
    return math.max(0, math.min(255, math.floor(a)))
end
local function reload() windower.send_command('lua r geargrid') end

local function help()
    local lines = {
        'pos <x> <y> | reset - move the grid (or drag it); reset = middle of the screen',
        'show / hide / toggle - show or hide the grid (kept per character)',
        'gs [on|off|status] - the GS light and Set line above the cells (needs the GearSwap hook)',
        'gs lines <1-4> - lines the set name wraps onto (default 2)',
        'lock / unlock - stop or allow dragging',
        'size <pixels> - cell size (32 = the game\'s icon size)',
        'scale ui|one|<n> - window scale: game size, 1:1 pixels, or n times game size',
        'layout [4x4|8x2|2x8|16x1|1x16|next] - shape of the grid, columns x rows (default 4x4)',
        'flash [on|off|<seconds>] - a cell glows when its gear changes (default 0.8 s)',
        'frame [on|off] - the game\'s window frame, or a plain background',
        'labels [on|off] - slot names in empty cells',
        'gs sets <1-9> - how many sets the Set line names (default 2: weapons + base set)',
        'match [on|off] - 4x4: as tall as Job-HUD (through Nexus), cells sized to fit (default on)',
        'hover [on|off|full|short] - show the item under the mouse (off by default); full adds augments and description',
        'alpha <0-255> / transparency <0-255> - icon opacity',
        'background <r> <g> <b> [a] / background <a> - plain background (frame off)',
        'ammocount, encumbrance, justify - as in Equipviewer',
        'ammo warn <n>|off - ammo count orange at n or fewer, red at half',
        'hideonzone, hideoncutscene - as in Equipviewer',
        'ui [nui|classic] - how it\'s drawn, and nui\'s status',
        'mouse ui|window - if hover/drag land in the wrong place',
        'gamepath <path|default> - where the classic display reads icons from',
        'testenc - show every slot as encumbered',
        'reload - reload GearGrid',
    }
    chat('v' .. _addon.version .. ' commands (//gg or //geargrid):')
    for _, l in ipairs(lines) do windower.add_to_chat(207, '  ' .. l) end
end

windower.register_event('addon command', function(...)
    if nexus.command(...) then return end      -- Nexus talking to GearGrid
    local args = {...}
    local cmd = (args[1] or 'help'):lower()
    local a1 = args[2] and args[2]:lower()

    -- the GearSwap hook (gearswap/GearGrid-Hook.lua) talking to GearGrid: no chat
    if cmd == 'gearswap' then
        -- The copy of the hook inside GearSwap isn't updated with GearGrid. Hooks before 1.10 send no
        -- version with their beat and no cap on the set name: 1.5's ran past 2,000 characters on
        -- Selindrile's idle re-picks and crashed the game (Windower's Hook.dll, stack buffer overrun).
        local ver = a1 == 'beat' and args[4] or nil
        local unsafe = (a1 == 'beat' and (not ver or version_less(ver, HOOK_SAFE)))
            or (a1 == 'set' and #(table.concat(args, ' ', 3)) > 300)
        local older = a1 == 'beat' and ver and version_less(ver, HOOK_CURRENT)
        local fix = 'Copy GearGrid/gearswap/GearGrid-Hook.lua over the copy GearSwap loads (the file your include '
            .. 'line names, e.g. GearSwap/data/User/GearGrid-Hook.lua), then //gs reload.'
        if unsafe and not gs.warned_old then
            gs.warned_old = true
            chat((ver and ('The GearGrid hook GearSwap loads is %s, which can crash the game (GearGrid ships %s). ')
                    or ('The GearGrid hook GearSwap loads doesn\'t report its version, so it\'s older than '
                    .. 'GearGrid\'s, and hooks before %s can crash the game. '))
                :format(ver or HOOK_SAFE, HOOK_CURRENT) .. fix, 167)
        elseif older and not unsafe and not gs.warned_old then
            gs.warned_old = true
            chat(('A newer GearGrid hook is in the GearGrid folder (%s; GearSwap loads %s): it adds lock marks for '
                .. 'slots GearSwap won\'t swap. ' .. fix):format(HOOK_CURRENT, ver))
        end
        if (a1 == 'beat' or a1 == 'set') and not gs.announced then
            gs.announced = true             -- once per load: the hook is working
            chat('GearSwap hook connected' .. (a1 == 'beat' and args[3] and (' (' .. args[3] .. ').') or '.'))
        end
        if a1 == 'beat' then
            gs.beat, gs.off, gs.job = os.time(), false, args[3]
        elseif a1 == 'set' then
            gs.beat, gs.off = os.time(), false
            gs.set = (table.concat(args, ' ', 3):sub(1, 300):gsub('_', ' '))
            if gs.set == '' then gs.set = nil end
        elseif a1 == 'lock' then
            -- lock <slot ids, comma separated> or lock - : the slots GearSwap has disabled
            local t = {}
            for n in tostring(args[3] or ''):gmatch('%d+') do t[tonumber(n)] = true end
            gs.locks = t
            gs.beat, gs.off = os.time(), false
        elseif a1 == 'off' then
            gs.off, gs.set, gs.seen, gs.locks = true, nil, -1e9, nil     -- its last packets don't count any more
        end
        if gs_status() ~= gs.shown_status then gs.shown_status = gs_status() end
        mark()
        return
    end

    if cmd == 'pos' or cmd == 'position' then
        if a1 == 'reset' or a1 == 'center' then
            local g = geometry()
            local sw, sh = screen_units()
            settings.pos.x, settings.pos.y = math.floor((sw - g.w) / 2), math.floor((sh - g.h) / 2)
            config.save(settings); mark()
            chat(('Moved to the middle of the screen (%d, %d).'):format(settings.pos.x, settings.pos.y))
            return
        end
        local x, y = tonumber(args[2]), tonumber(args[3])
        if not x or not y then chat(('Position: %d %d'):format(settings.pos.x, settings.pos.y)); return end
        settings.pos.x, settings.pos.y = x, y
        clamp_pos()
        config.save(settings); mark()
        chat(('Moved to %d, %d.'):format(settings.pos.x, settings.pos.y))
    elseif cmd == 'gs' then
        if a1 == 'status' then
            local st = gs_status()
            chat(('GearSwap: %s%s%s'):format(st == 'on' and 'on (hook reporting)' or st == 'nohook' and
                'running, but the GearGrid hook isn\'t loaded' or 'off',
                gs.job and (', job ' .. gs.job) or '', gs.set and (', set: ' .. gs.set) or ''))
            return
        end
        if a1 == 'sets' then
            local n = tonumber(args[3])
            if n then
                settings.gs_sets = math.max(1, math.min(9, math.floor(n)))
                config.save(settings); mark()
            end
            chat('The Set line names the first ' .. settings.gs_sets .. ' set(s); //gg gs status prints them all.')
            return
        end
        if a1 == 'lines' then
            local n = tonumber(args[3])
            if not n then chat('The set name wraps onto ' .. gs_lines() .. ' line(s).'); return end
            settings.gs_lines = math.max(1, math.min(4, math.floor(n)))
            clamp_pos(); config.save(settings); mark()
            chat('The set name wraps onto ' .. gs_lines() .. ' line(s).')
            return
        end
        local on = toggle('gs_row', a1)
        clamp_pos()
        chat('GearSwap row ' .. onoff(on) .. (mode == 'nui' and '.' or ' (shown by the nui display only).'))
    elseif cmd == 'show' or cmd == 'hide' or cmd == 'toggle' then
        if cmd == 'toggle' then settings.shown = (settings.shown == false)
        else settings.shown = (cmd == 'show') end
        config.save(settings)
        apply_shown()
        state.hover, drag = nil, nil
        mark()
        chat(settings.shown and 'Shown.' or 'Hidden (//gg show brings it back).')
    elseif cmd == 'lock' then
        settings.locked = true; config.save(settings); chat('Locked.')
    elseif cmd == 'unlock' then
        settings.locked = false; config.save(settings); chat('Unlocked: drag it anywhere.')
    elseif cmd == 'size' then
        local n = tonumber(args[2])
        if not n then chat('Cell size: ' .. settings.size); return end
        settings.size = math.max(12, math.min(96, math.floor(n)))
        clamp_pos()
        config.save(settings); mark()
        chat('Cell size ' .. settings.size .. '.' .. (jobhud_target() and
            ' (In 4x4 the cells fit Job-HUD\'s height; //gg match off to use this size.)' or ''))
    elseif cmd == 'match' then
        if a1 == 'on' or a1 == 'off' then settings.match_jobhud = a1 == 'on'
        elseif a1 then chat('Use //gg match on|off.'); return
        else settings.match_jobhud = not settings.match_jobhud end
        state.jobhud_h = nil
        clamp_pos(); config.save(settings); mark()
        local t = jobhud_target()
        chat('Match Job-HUD\'s height (4x4) ' .. onoff(settings.match_jobhud) .. '.' ..
            (settings.match_jobhud and not t and ' No Job-HUD height seen yet: load Job-HUD once with Nexus (in the 4x4 layout), and GearGrid keeps that height from then on.' or ''))
    elseif cmd == 'scale' then
        if not a1 then
            chat(('Scale: %s (%.2f window pixels per unit).'):format(tostring(settings.scale), f_scale)); return
        end
        if a1 == 'ui' or a1 == 'one' then settings.scale = a1
        elseif tonumber(a1) and tonumber(a1) >= 0.5 and tonumber(a1) <= 3 then settings.scale = tonumber(a1)
        else chat('Use //gg scale ui, one, or a number from 0.5 to 3.'); return end
        local old_f = f_scale
        if mode == 'nui' then apply_screen() else compute_scale() end
        -- Lua units change size with the scale: keep the grid's top-left where it is on screen
        settings.pos.x = math.floor(settings.pos.x * old_f / f_scale + 0.5)
        settings.pos.y = math.floor(settings.pos.y * old_f / f_scale + 0.5)
        clamp_pos()
        config.save(settings)
        mark()
        chat('Scale ' .. tostring(settings.scale) .. '.')
    elseif cmd == 'reload' or cmd == 'r' then
        chat('Reloading.')
        reload()
    elseif cmd == 'layout' or cmd == 'shape' then
        if not a1 then
            chat('Layout ' .. tostring(settings.layout) .. ' (columns x rows). Options: ' .. table.concat(LAYOUT_ORDER, ', ') .. '.')
            return
        end
        local want = a1
        if want == 'next' then
            local i = 1
            for n, l in ipairs(LAYOUT_ORDER) do if l == tostring(settings.layout) then i = n end end
            want = LAYOUT_ORDER[i % #LAYOUT_ORDER + 1]
        end
        if not LAYOUTS[want] then
            chat('Use //gg layout ' .. table.concat(LAYOUT_ORDER, '|') .. ' (columns x rows), or next.'); return
        end
        settings.layout = want
        clamp_pos()
        config.save(settings); mark()
        chat('Layout ' .. want .. '.')
    elseif cmd == 'flash' then
        local n = tonumber(a1)
        if a1 == 'on' then settings.flash = 0.8
        elseif a1 == 'off' then settings.flash = 0
        elseif n then settings.flash = math.max(0, math.min(5, n))
        elseif a1 then chat('Use //gg flash on|off|<seconds>.'); return
        else settings.flash = (tonumber(settings.flash) or 0) > 0 and 0 or 0.8 end
        config.save(settings)
        local f = tonumber(settings.flash) or 0
        chat(f > 0 and ('Cells glow for %.1f s when their gear changes.'):format(f) or 'Flash on swap off.')
    elseif cmd == 'frame' then
        chat('Window frame ' .. onoff(toggle('frame', a1)) .. '.')
    elseif cmd == 'labels' then
        chat('Slot labels ' .. onoff(toggle('labels', a1)) .. '.')
    elseif cmd == 'tooltip' or cmd == 'tip' or cmd == 'hover' then
        if a1 == 'full' or a1 == 'short' then
            settings.tooltip, settings.tooltip_full = true, (a1 == 'full')
            config.save(settings); mark()
            chat('Tooltip on, ' .. a1 .. (a1 == 'full' and ' (augments and description).' or ' (name and slot).'))
        else
            chat('Tooltip ' .. onoff(toggle('tooltip', a1)) .. '.')
        end
    elseif cmd == 'alpha' or cmd == 'opacity' then
        local a = alpha_arg(args[2])
        if not a then chat(('Icon opacity %d/255.'):format(settings.icon.alpha)); return end
        settings.icon.alpha = a; config.save(settings); mark()
        chat(('Icon opacity %d/255.'):format(a))
    elseif cmd:find('transpar') then
        local t = tonumber(args[2])
        if not t then chat(('Icon transparency %d/255.'):format(255 - settings.icon.alpha)); return end
        if t > 0 and t <= 1 then t = 255 * t end
        settings.icon.alpha = math.max(0, math.min(255, math.floor(255 - t)))
        config.save(settings); mark()
        chat(('Icon transparency %d/255.'):format(255 - settings.icon.alpha))
    elseif cmd == 'background' or cmd == 'bg' then
        local n = #args - 1
        if n == 1 then
            settings.bg.alpha = alpha_arg(args[2]) or settings.bg.alpha
        elseif n >= 3 then
            settings.bg.red = tonumber(args[2]) or settings.bg.red
            settings.bg.green = tonumber(args[3]) or settings.bg.green
            settings.bg.blue = tonumber(args[4]) or settings.bg.blue
            if n >= 4 then settings.bg.alpha = alpha_arg(args[5]) or settings.bg.alpha end
        end
        config.save(settings); mark()
        chat(('Background R%d G%d B%d A%d (shown with the frame off).'):format(
            settings.bg.red, settings.bg.green, settings.bg.blue, settings.bg.alpha))
    elseif cmd:find('encumb') then
        chat('Encumbrance ' .. onoff(toggle('show_encumbrance', a1)) .. '.')
    elseif cmd:find('ammo') or cmd:find('count') then
        if a1 == 'warn' then
            local n = tonumber(args[3])
            if args[3] == 'off' then n = 0 end
            if n then settings.ammo_warn = math.max(0, math.floor(n)); config.save(settings); mark() end
            local w = tonumber(settings.ammo_warn) or 0
            chat(w > 0 and ('Ammo count turns orange at %d or fewer, red at %d or fewer.'):format(w, math.max(1, math.floor(w / 2)))
                or 'Ammo warning off (//gg ammo warn <n> to set it).')
            return
        end
        chat('Ammo count ' .. onoff(toggle('show_ammo_count', a1)) .. '.')
    elseif cmd == 'hideonzone' or cmd == 'zone' then
        chat('Hide while zoning ' .. onoff(toggle('hide_on_zone', a1)) .. '.')
    elseif cmd == 'hideoncutscene' or cmd == 'cutscene' then
        chat('Hide in cutscenes ' .. onoff(toggle('hide_on_cutscene', a1)) .. '.')
    elseif cmd == 'justify' then
        settings.left_justify = not settings.left_justify
        config.save(settings); mark()
        if classic then classic.rebuild() end
        chat('Ammo count ' .. (settings.left_justify and 'left' or 'right') .. ' justified.')
    elseif cmd == 'mouse' then
        if a1 == 'ui' or a1 == 'window' then settings.mouse_space = a1; config.save(settings) end
        chat('Mouse coordinates read as ' .. settings.mouse_space .. ' pixels.')
    elseif cmd == 'ui' then
        if a1 == 'nui' or a1 == 'classic' or a1 == 'text' then
            settings.ui = (a1 == 'nui') and 'nui' or 'classic'
            config.save(settings)
            chat('Switching to ' .. settings.ui .. ' (reloading).')
            reload()
            return
        end
        chat(('Drawn with: %s (setting: %s).'):format(mode, settings.ui))
        if nui then
            local st = nui.status()
            chat(('nui %s: %s'):format(nui_state, tostring(st.describe or st.message or nui_msg)))
            chat(('window style %s, scale %.2f, %s layers, %s quads'):format(
                tostring(wintype_now), f_scale, tostring(st.layers), tostring(st.quads)))
        elseif nui_msg ~= '' then
            chat('nui: ' .. nui_msg)
        end
    elseif cmd == 'gamepath' or cmd == 'game_path' then
        if not args[2] then chat('Game path: ' .. tostring(settings.game_path or windower.ffxi_path)); return end
        local p = table.concat(args, ' ', 2)
        settings.game_path = (p:lower() ~= 'default') and p or nil
        config.save(settings)
        if classic then classic.set_game_path(settings.game_path) end
        chat('Game path set (used by the classic display; nui reads the game\'s own install).')
    elseif cmd == 'testenc' then
        state.enc = 0xFFFF; mark()
    elseif cmd == 'refresh' then
        update_all('command')
    elseif cmd == 'debug' then
        if a1 == 'on' or a1 == '1' or a1 == 'true' then evdebug = true
        elseif a1 == 'off' or a1 == '0' or a1 == 'false' then evdebug = false
        else
            for id = 0, 15 do
                local s = slots[id]
                chat(('%s[%d] item=%d bag=%s index=%s'):format(s.name, id, s.item, tostring(s.bag), tostring(s.index)))
            end
        end
    else
        help()
    end
end)

if windower.ffxi.get_info().logged_in then
    update_all('init')
    -- after a reload, the last job info packet still holds the encumbrance flags
    local last = windower.packets.last_incoming(0x01B)
    if last then
        local ok, p = pcall(packets.parse, 'incoming', last)
        if ok and p then state.enc = p['Encumbrance Flags'] or 0 end
    end
    local me = windower.ffxi.get_player()
    if me and me.status == 4 and settings.hide_on_cutscene then state.hidden.cutscene = true end
end
chat(('Author: Valdimar @ Phoenix v%s  -  //gg help for commands'):format(_addon.version))
if settings.shown == false then chat('The grid is hidden: //gg show brings it back.') end
