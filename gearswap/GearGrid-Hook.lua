--[[
    GearGrid hook for GearSwap (Windower 4) - tells GearGrid that GearSwap is running and which set it
    is putting on, for GearGrid's "GS" light and Set line. Works with any GearSwap files: Selindrile's,
    Mote's, or your own. GearGrid itself doesn't load this file; GearSwap does.

    Install (full steps in GearGrid's README, "GearSwap"):
      1. Copy this file into  Windower4/addons/GearSwap/data/  (or a folder under it).
      2. Add  include('GearGrid-Hook.lua')  (with the folder, if any: include('User/GearGrid-Hook.lua'))
         at the end of a file GearSwap loads for every job:
           Selindrile's:  data/<Character>/<Character>-Globals.lua
           Mote's:        data/<Character>-Globals.lua or data/user-globals.lua
           your own:      the end of each job file
      3. //gs reload. Chat: "[GearGrid hook] loaded in GearSwap", then GearGrid's "connected".
    Loading it more than once is harmless.

    What it does:
      * Wraps GearSwap's equip(): each set handed to it is named, by finding that exact table under
        `sets` (e.g. "precast.WS.Stardiver", "MaxTP"), or, with Mote's or Selindrile's library, from the
        path the library walked to build it (mote_vars.set_breadcrumbs, e.g. "engaged.Acc.PDT"). A set
        with no name (built on the fly, no library) is reported as "Unnamed set".
      * Once a frame at most, if the names changed, sends them to GearGrid:
            //geargrid gearswap set precast.WS.Stardiver_+_MaxTP     (spaces sent as _, 300 characters at most)
      * Every 10 seconds: //geargrid gearswap beat <job> <hook version>, so GearGrid knows GearSwap is
        on (and can say when this copy of the hook is older than the one GearGrid ships).
      * When the slots GearSwap won't swap change (gs disable / gs enable): //geargrid gearswap lock 4,5
        (slot ids, '-' for none), so GearGrid can mark those cells.
      * When GearSwap unloads: //geargrid gearswap off.
    Set geargrid_hook = false (in the same file, before the include) to turn it all off.
]]

if geargrid_hook == nil then geargrid_hook = true end
local GEARGRID_HOOK_VERSION = '1.11'

if not geargrid_hook_loaded then      -- loaded once per job file, even if included twice
    geargrid_hook_loaded = true
    local index, index_at = nil, -1e9     -- [set table] = 'path.under.sets'
    -- Tables already looked for and not under `sets` (one-off tables like {neck="Agelast Torque"}):
    -- not looked for again, so they don't make the whole of `sets` be walked over and over.
    local missed = setmetatable({}, {__mode = 'k'})
    local REBUILD = 30                    -- seconds between walks of `sets` on a miss (sets rarely change)
    local pending, pending_n = {}, 0      -- names equipped since the last send
    local unnamed = false                 -- a set with no name was equipped since the last send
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

    -- Sets built by set_combine remember what went into them: [result] = 'idle + ExtraRegen'.
    -- (Weak keys: forgotten once GearSwap drops the set.)
    local combined = setmetatable({}, {__mode = 'k'})

    local function name_of(set)
        if type(set) ~= 'table' then return nil end
        if not index then build_index() end
        local n = index[set]
        if not n and not missed[set] and os.clock() - index_at > REBUILD then build_index(); n = index[set] end
        if n then return n end
        if combined[set] then return combined[set] end
        missed[set] = true
        -- a set the library built (set_combine): the path it walked to get there
        local crumbs = mote_vars and mote_vars.set_breadcrumbs
        if crumbs and #crumbs > 0 then
            -- The library appends to the list without always clearing it first (re-picking the idle
            -- set leaves "sets idle sets idle ..."), so only the path after the last 'sets' counts.
            local start = 1
            for i = #crumbs, 1, -1 do
                if crumbs[i] == 'sets' then start = i + 1; break end
            end
            local parts = {}
            for i = start, #crumbs do parts[#parts + 1] = tostring(crumbs[i]) end
            if #parts > 0 then return table.concat(parts, '.') end
        end
        return nil
    end

    -- Wrap set_combine: the layers a library adds on top of the base set (Selindrile's ExtraRegen,
    -- day/night sets, town and kiting gear, a job file's own customize functions) don't go into its
    -- breadcrumbs, so name the result from the named sets that went into it.
    -- A named set or an earlier combination, never the breadcrumbs (inline tables stay unnamed).
    local function known(set)
        if type(set) ~= 'table' then return nil end
        if not index then build_index() end
        local n = index[set] or combined[set]
        if not n and not missed[set] and os.clock() - index_at > REBUILD then build_index(); n = index[set] end
        if not n then missed[set] = true end
        return n
    end

    local gs_set_combine = set_combine
    function set_combine(...)
        local result = gs_set_combine(...)
        if geargrid_hook and type(result) == 'table' then
            local names, seen = {}, {}
            for i = 1, select('#', ...) do
                local part = (select(i, ...))
                local n = (i == 1) and name_of(part) or known(part)
                if n then
                    for piece in (n .. ' + '):gmatch('(.-) %+ ') do
                        if not seen[piece] then seen[piece] = true; names[#names + 1] = piece end
                    end
                end
            end
            if #names > 0 then combined[result] = table.concat(names, ' + ') end
        end
        return result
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
    -- beat <job> <hook version>: the version lets GearGrid tell you when this copy is out of date
    send('beat ' .. tostring(player and player.main_job or '?') .. ' ' .. GEARGRID_HOOK_VERSION)   -- right away

    local gs_equip = equip
    function equip(...)
        if geargrid_hook then
            for i = 1, select('#', ...) do
                local n = name_of((select(i, ...)))
                if n and not pending[n] then
                    pending[n] = true
                    pending_n = pending_n + 1
                    pending[pending_n] = n
                elseif not n and type((select(i, ...))) == 'table' and next((select(i, ...))) ~= nil then
                    unnamed = true
                end
            end
        end
        return gs_equip(...)
    end

    -- The slots GearSwap won't swap (gs disable): GearSwap's own disable_table, slot ids 0-15.
    local last_locks, last_lock_check = nil, -1e9
    local function locks_text()
        local dt = type(gearswap) == 'table' and rawget(gearswap, 'disable_table') or nil
        if type(dt) ~= 'table' then return '-' end
        local ids = {}
        for id = 0, 15 do if dt[id] then ids[#ids + 1] = tostring(id) end end
        return #ids > 0 and table.concat(ids, ',') or '-'
    end

    windower.raw_register_event('prerender', function()
        if not geargrid_hook then return end
        local now = os.clock()
        if now - last_lock_check >= 0.5 then
            last_lock_check = now
            local lt = locks_text()
            if lt ~= last_locks then last_locks = lt; send('lock ' .. lt) end
        end
        if pending_n == 0 and unnamed then  -- only a set with no name: say so, don't keep the old name
            pending[1], pending_n = 'Unnamed set', 1
        end
        unnamed = false
        if pending_n > 0 then
            local names = {}
            for i = 1, pending_n do names[i] = pending[i] end
            pending, pending_n = {}, 0
            local text = table.concat(names, ' + '):gsub('%s', '_')
            -- Never a long command: Windower's Hook.dll copies a command into a fixed buffer, and one of
            -- about 2,060 characters overran it and closed the game (seen with hook 1.5).
            if #text > 300 then text = text:sub(1, 297) .. '...' end
            if text ~= last_sent then
                last_sent = text
                send('set ' .. text)
            end
        end
        if now - last_beat >= 10 then
            last_beat = now
            send('beat ' .. tostring(player and player.main_job or '?') .. ' ' .. GEARGRID_HOOK_VERSION)
        end
    end)

    windower.raw_register_event('unload', function() send('off') end)
end
