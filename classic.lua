--[[
    classic.lua - GearGrid's fallback display: Equipviewer's own drawing (Windower images and
    texts, icons extracted to icons/*.bmp), used when the nui DLL is missing or can't hook the
    game, or with //gg ui classic.

    Adapted from Equipviewer 3.3.1 by Tako and Rubenator (BSD licence, see GearGrid.lua).
]]
local bit = require('bit')
local images = require('images')
local texts = require('texts')
local icon_extractor = require('icon_extractor')

local M = {}

local settings, state, get_scale
local bg, ammo_text
local icons, encs = {}, {}
local shown_item = {}
local built = false

local pending = {}
local function extract(i, item, path)
    pcall(icon_extractor.item_by_id, item, path)
    pending[item] = nil
    if shown_item[i] == item and icons[i] and windower.file_exists(path) then
        icons[i]:path(path); icons[i]:update()
    end
end

local function k()
    local f, uiscale = get_scale()
    return f / uiscale            -- Lua units -> UI pixels
end

local LAYOUTS = {['4x4'] = {4, 4}, ['8x2'] = {8, 2}, ['2x8'] = {2, 8}, ['16x1'] = {16, 1}, ['1x16'] = {1, 16}}
local function dims()
    local l = LAYOUTS[tostring(settings.layout or '4x4'):lower()] or LAYOUTS['4x4']
    return l[1], l[2]
end

local function cell(order, size)
    local cols = dims()
    local x = settings.pos.x * k() + (order % cols) * size
    local y = settings.pos.y * k() + math.floor(order / cols) * size
    return x, y
end

function M.destroy()
    if bg then bg:destroy(); bg = nil end
    for i = 0, 15 do
        if icons[i] then icons[i]:destroy(); icons[i] = nil end
        if encs[i] then encs[i]:destroy(); encs[i] = nil end
        shown_item[i] = nil
    end
    if ammo_text then ammo_text:destroy(); ammo_text = nil end
    built = false
end

local function build()
    M.destroy()
    local size = math.floor(settings.size * k() + 0.5)
    local ox, oy = cell(0, size)
    local cols, rows = dims()
    bg = images.new({
        color = {alpha = settings.bg.alpha, red = settings.bg.red, green = settings.bg.green, blue = settings.bg.blue},
        pos = {x = ox, y = oy}, size = {width = size * cols, height = size * rows}, draggable = false,
    })
    for i = 0, 15 do
        local x, y = cell(state.cell(i), size)
        icons[i] = images.new({
            color = {alpha = settings.icon.alpha, red = settings.icon.red, green = settings.icon.green, blue = settings.icon.blue},
            texture = {fit = false}, size = {width = size, height = size}, pos = {x = x, y = y}, draggable = false,
        })
        encs[i] = images.new({
            color = {alpha = settings.icon.alpha * 0.8, red = settings.icon.red, green = settings.icon.green, blue = settings.icon.blue},
            texture = {fit = false}, size = {width = size, height = size}, pos = {x = x, y = y}, draggable = false,
        })
        encs[i]:path(windower.addon_path .. 'encumbrance.png')
    end
    local t = settings.ammo_text
    local ui_x_res = windower.get_windower_settings().ui_x_res
    local ax, ay = cell(state.cell(3), size)     -- the ammo cell, wherever the layout puts it
    ammo_text = texts.new({
        text = {
            size = size * 0.27, alpha = t.alpha, red = t.red, green = t.green, blue = t.blue,
            stroke = {width = t.stroke.width, alpha = t.stroke.alpha, red = t.stroke.red, green = t.stroke.green, blue = t.stroke.blue},
        },
        bg = {alpha = 0, red = 255, green = 255, blue = 255},
        pos = {
            x = settings.left_justify and ax or -(ui_x_res - (ax + size)),
            y = ay + size * 0.58,
        },
        flags = {draggable = false, right = not settings.left_justify, bold = t.flags.bold, italic = t.flags.italic},
    })
    built = true
end

function M.render()
    -- rebuild when anything that changes geometry or colours has changed
    local sig = table.concat({settings.pos.x, settings.pos.y, settings.size, k(), settings.icon.alpha,
        settings.bg.red, settings.bg.green, settings.bg.blue, settings.bg.alpha, tostring(settings.left_justify),
        tostring(settings.layout)}, ',')
    if not built or sig ~= M.sig then build(); M.sig = sig end

    local hidden = next(state.hidden) ~= nil or not windower.ffxi.get_info().logged_in
    if hidden then bg:hide() else bg:show() end
    for i = 0, 15 do
        local s = state.slots[i]
        local img = icons[i]
        if s.item == 0 then
            if shown_item[i] ~= 0 then img:clear(); shown_item[i] = 0 end
            img:hide()
        else
            if shown_item[i] ~= s.item then
                local path = ('%sicons/%d.bmp'):format(windower.addon_path, s.item)
                shown_item[i] = s.item
                if windower.file_exists(path) then img:path(path)
                elseif not pending[s.item] then
                    -- the extractor yields, so it runs in its own coroutine, not in prerender
                    pending[s.item] = true
                    extract:schedule(0, i, s.item, path)
                end
            end
            if hidden then img:hide() else img:show() end
        end
        img:update()
        local enc = settings.show_encumbrance and bit.band(state.enc, bit.lshift(1, i)) ~= 0
        if enc and not hidden then encs[i]:show() else encs[i]:hide() end
    end
    local ammo = state.slots[3]
    if hidden or not settings.show_ammo_count or ammo.item == 0 or not ammo.count or ammo.count <= 1 then
        ammo_text:hide()
    else
        ammo_text:text(tostring(ammo.count))
        ammo_text:show()
    end
end

function M.rebuild() built = false end

function M.set_game_path(p)
    icon_extractor.ffxi_path(p)
    for i = 0, 15 do shown_item[i] = nil end
end

function M.init(s, st, scale_fn)
    settings, state, get_scale = s, st, scale_fn
    if not windower.dir_exists(windower.addon_path .. 'icons') then windower.create_dir(windower.addon_path .. 'icons') end
    if settings.game_path then icon_extractor.ffxi_path(settings.game_path) end
end

return M
