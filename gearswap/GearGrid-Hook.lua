--[[
    GearGrid hook for GearSwap (Selindrile's libraries) - tells GearGrid that GearSwap is running
    and which set it is putting on, for GearGrid's "GS" light and "Set" line.

    Install (Selindrile's GearSwap):
      1. Copy this file to   Windower4/addons/GearSwap/data/User/GearGrid-Hook.lua
      2. Add this line at the very end of your character's globals file,
         Windower4/addons/GearSwap/data/<Character>/<Character>-Globals.lua (Valdimar-Globals.lua):
             include('User/GearGrid-Hook.lua')
      3. //gs reload. Chat says "[GearGrid hook] loaded in GearSwap" and GearGrid "connected".
    <Character>-Globals.lua loads for every job, so the hook does too. (Valdimar's GearSwap didn't load
    data/User/User-Globals.lua, so the line there never ran.) Loading it twice is harmless.

    What it does:
      * Wraps GearSwap's equip(): each set handed to it is named, by finding that exact table under
        `sets` (e.g. "precast.WS.Stardiver", "MaxTP"), or from the path the library walked to build
        it (mote_vars.set_breadcrumbs, e.g. "engaged.Acc.PDT").
      * Once a frame at most, if the names changed, sends them to GearGrid:
            //geargrid gearswap set precast.WS.Stardiver_+_MaxTP     (spaces sent as _)
      * Every 10 seconds: //geargrid gearswap beat <job>, so GearGrid knows GearSwap is on.
      * When GearSwap unloads: //geargrid gearswap off.
    Set geargrid_hook = false (in your <Character>-Globals.lua, say) to turn it all off.
]]

if geargrid_hook == nil then geargrid_hook = true end
local GEARGRID_HOOK_VERSION = '1.5'

if not geargrid_hook_loaded then      -- loaded once per job file, even if included twice
    geargrid_hook_loaded = true
    local index, index_at = nil, -1e9     -- [set table] = 'path.under.sets'
    local pending, pending_n = {}, 0      -- names equipped since the last send
    local last_sent, last_beat = nil, -1e9

    local function key_text(k)
        return type(k) == 'string' and k or ('[' .. tostring(k) .. ']')
    end

    -- Walk `sets` once: every table under it, with its path. Item tables ({name=...}) are skipped.
    local function build_index()
        index, index_at = {}, os.clock()
        local seen = {}
        local function walk(t, path, depth)
            if depth > 8 or seen[t] then return end
            seen[t] = true
            if path ~= '' and index[t] == nil then index[t] = path end
            for k, v in pairs(t) do
                if type(v) == 'table' and rawget(v, 'name') == nil then
                    walk(v, path == '' and key_text(k) or (path .. '.' .. key_text(k)), depth + 1)
                end
            end
        end
        if type(sets) == 'table' then walk(sets, '', 0) end
    end

    local function name_of(set)
        if type(set) ~= 'table' then return nil end
        if not index then build_index() end
        local n = index[set]
        if not n and os.clock() - index_at > 5 then build_index(); n = index[set] end
        if n then return n end
        -- a set the library built (set_combine): the path it walked to get there
        local crumbs = mote_vars and mote_vars.set_breadcrumbs
        if crumbs and #crumbs > 0 then
            local parts = {}
            for i, c in ipairs(crumbs) do
                if not (i == 1 and c == 'sets') then parts[#parts + 1] = tostring(c) end
            end
            if #parts > 0 then return table.concat(parts, '.') end
        end
        return nil
    end

    -- Straight to Windower (GearSwap's own send_command puts '@' in front; this skips that layer).
    local raw = (type(gearswap) == 'table' and type(gearswap.windower) == 'table' and gearswap.windower) or windower
    local function send(s)
        if geargrid_hook then raw.send_command('geargrid gearswap ' .. s) end
    end

    -- Once per GearSwap session: say in chat that the hook is loaded, so a missing GS light can be
    -- told apart from a hook that never loaded. (GearGrid then says "GearSwap hook connected".)
    if type(gearswap) == 'table' and not rawget(gearswap, 'geargrid_hook_said') then
        rawset(gearswap, 'geargrid_hook_said', true)
        add_to_chat(207, '[GearGrid hook ' .. GEARGRID_HOOK_VERSION .. '] loaded in GearSwap ('
            .. tostring(player and player.main_job or '?') .. ').')
    end
    send('beat ' .. tostring(player and player.main_job or '?'))   -- right away, not on the next frame

    local gs_equip = equip
    function equip(...)
        if geargrid_hook then
            for i = 1, select('#', ...) do
                local n = name_of((select(i, ...)))
                if n and not pending[n] then
                    pending[n] = true
                    pending_n = pending_n + 1
                    pending[pending_n] = n
                end
            end
        end
        return gs_equip(...)
    end

    windower.raw_register_event('prerender', function()
        if not geargrid_hook then return end
        local now = os.clock()
        if pending_n > 0 then
            local names = {}
            for i = 1, pending_n do names[i] = pending[i] end
            pending, pending_n = {}, 0
            local text = table.concat(names, ' + '):gsub('%s', '_')
            if text ~= last_sent then
                last_sent = text
                send('set ' .. text)
            end
        end
        if now - last_beat >= 10 then
            last_beat = now
            send('beat ' .. tostring(player and player.main_job or '?'))
        end
    end)

    windower.raw_register_event('unload', function() send('off') end)
end
