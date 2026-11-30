-------------------------------------------------------------------------------
-- Omni Core: a small Ashita stand-in, so some of omni's own files run inside Omni Core unchanged (omni itself is
-- never edited: its file is copied into Omni Core's folder and loaded here).
--   AshitaCore (party, entities, player, chat, install path), ashita.events / misc / fs / memory, require('imgui')
--   (VanaCore's own Ashita imgui library, for ImGui's names), print -> Omni Core's chat note, string:args().
--   A loaded file's events (text_in, packet_in/out, d3d_present, command) are handed to the tool that loaded it.
-------------------------------------------------------------------------------

local A = {}

-- load a file with its own globals (LuaJIT: setfenv; newer Lua: load's env)
local function loadfile_env(path, env)
    if setfenv then
        local fn, err = loadfile(path)
        if fn then setfenv(fn, env) end
        return fn, err
    end
    local f = io.open(path, 'rb')
    if not f then return nil, 'cannot open ' .. path end
    local src = f:read('*a')
    f:close()
    return load(src, '@' .. path, 't', env)
end

-- the install path: VanaCore's folder (omni's config\addons\omni\ is under it)
local function root()
    local p = (addon and addon.path or '.'):gsub('[\\/]+$', '')
    local r = p:gsub('[\\/]addons[\\/]vanacore[\\/]omnicore$', '')
    return (r ~= p) and r or (p .. '\\..\\..\\..')
end
A.root = root
A.loaded = {}
-- omni's files: the copy that comes with Omni Core (its omni folder), else the Ashita omni addon on this PC
local OMNI_DIR = nil
function A.omni_dir()
    if OMNI_DIR then return OMNI_DIR end
    local own = (addon and addon.path or '.'):gsub('[\\/]+$', '') .. '\\omni\\'
    local f = io.open(own .. 'trove_host.lua', 'rb')
    if f then f:close() OMNI_DIR = own else OMNI_DIR = root() .. '\\addons\\ashita\\omni\\' end
    return OMNI_DIR
end
-- 1.2.1: one set of files for both versions - the author's own copy has private.txt beside it, which turns on what
-- the public version leaves out (the Ventures page asking !ventures by itself)
local PRIVATE = nil
function A.private()
    if PRIVATE == nil then
        local f = io.open((addon and addon.path or '.'):gsub('[\\/]+$', '') .. '\\private.txt', 'rb')
        PRIVATE = f ~= nil
        if f then f:close() end
    end
    return PRIVATE
end

-- VanaCore's Ashita imgui library: ImGui's names (ImGuiCol_*, ImGuiTableFlags_* ...) and its helpers
local IM, K = nil, {}
local function imgui_lib()
    if IM then return IM end
    local path = root() .. '\\addons\\vanacore\\libs\\ashita-4.30\\imgui.lua'
    local env = setmetatable({}, { __index = function (_, k)
        if k == 'AshitaCore' then return { GetGuiManager = function () return vana.imgui end } end
        return _G[k]
    end })
    local fn = loadfile_env(path, env)
    if fn then
        local ok, lib = pcall(fn)
        if ok and type(lib) == 'table' then
            IM = lib
            for k, v in pairs(env) do if type(k) == 'string' and k:match('^ImGui') then K[k] = v end end
        end
    end
    IM = IM or vana.imgui
    return IM
end

-- string:args() as Ashita's common library has it (words, "quoted words" kept together)
if not string.args then
    function string.args(s)
        local out = {}
        local i = 1
        while i <= #s do
            local c = s:sub(i, i)
            if c:match('%s') then i = i + 1
            elseif c == '"' then
                local j = s:find('"', i + 1, true) or (#s + 1)
                out[#out + 1] = s:sub(i + 1, j - 1)
                i = j + 1
            else
                local j = s:find('%s', i) or (#s + 1)
                out[#out + 1] = s:sub(i, j - 1)
                i = j
            end
        end
        return out
    end
end

-- the game, the Ashita way
local function party_t()
    local ok, p = pcall(vana.game.party)
    return ok and p and p.members or {}
end
local function self_t() local ok, r = pcall(function () return { vana.game.self() } end) return ok and r or {} end
local function ent(i) local ok, e = pcall(vana.game.entity, i) return ok and e or nil end
local Party = {
    GetMemberZone = function (_, i) if i == 0 then return self_t()[2] or 0 end local m = party_t()[i + 1] return m and m.zone or 0 end,
    GetMemberName = function (_, i) local m = party_t()[i + 1] return m and m.name or '' end,
    GetMemberIsActive = function (_, i) local m = party_t()[i + 1] return (m and m.active and m.active ~= 0) and 1 or 0 end,
    GetMemberServerId = function (_, i) local m = party_t()[i + 1] return m and m.id or 0 end,
    GetMemberTargetIndex = function (_, i) local m = party_t()[i + 1] return m and (m.index or m.target_index) or 0 end,
    GetMemberHPPercent = function (_, i) local m = party_t()[i + 1] return m and m.hpp or 0 end,
    GetMemberMainJob = function (_, i) local m = party_t()[i + 1] return m and m.main_job or 0 end,
}
local Entity = {
    GetName = function (_, i) local e = ent(i) return e and e.name or nil end,
    GetRenderFlags0 = function (_, i) local e = ent(i) return e and (e.render_flags or (e.render and e.render[1]) or 1) or 0 end,
    GetHPPercent = function (_, i) local e = ent(i) return e and e.hpp or 0 end,
    GetClaimStatus = function (_, i) local e = ent(i) return e and (e.claim_id or e.claim) or 0 end,
    GetServerId = function (_, i) local e = ent(i) return e and e.id or 0 end,
    GetStatus = function (_, i) local e = ent(i) return e and e.status or 0 end,
    GetDistance = function (_, i) local e = ent(i) return e and e.distance or 0 end,
    GetSpawnFlags = function (_, i) local e = ent(i) return e and e.spawn_flags or 0 end,
}
local Player = {
    GetMainJob = function () local ok, p = pcall(vana.game.player) return ok and p and p.main_job or 0 end,
    GetSubJob = function () local ok, p = pcall(vana.game.player) return ok and p and p.sub_job or 0 end,
    GetMainJobLevel = function () local ok, p = pcall(vana.game.player) return ok and p and p.main_job_level or 0 end,
    GetSubJobLevel = function () local ok, p = pcall(vana.game.player) return ok and p and p.sub_job_level or 0 end,
}
local Target = {
    GetTargetIndex = function () local ok, t = pcall(vana.game.target) return ok and t and t.index or 0 end,
    GetIsSubTargetActive = function () return 0 end,
}
A.AshitaCore = {
    GetMemoryManager = function () return {
        GetParty = function () return Party end, GetEntity = function () return Entity end,
        GetPlayer = function () return Player end, GetTarget = function () return Target end,
    } end,
    GetChatManager = function () return {
        QueueCommand = function (_, _, cmd) pcall(vana.chat.run, cmd) end,
        AddChatMessage = function (_, mode, _, text) pcall(vana.chat.write, text, mode) end,
    } end,
    GetInstallPath = function () return root() end,
    GetGuiManager = function () return vana.imgui end,
}

-------------------------------------------------------------------------------
-- VanaCore's own Ashita layer (the one omni itself runs on): its script is inside VanaCore.Core.dll; read it from
-- there once and run it in a separate set of globals, so omni's files get the whole AshitaCore (resources,
-- inventory, recasts, packets, settings, struct, bits...) and their events go straight to VanaCore's. Omni Core's
-- own globals stay as they are. If it can't be read, the small stand-in above is used instead.
-------------------------------------------------------------------------------
local CENV, cenv_err = nil, nil

-- 0.19.42: a copy of each character's omni settings files, once a day, before omni's files are run here
-- (config\addons\omni\<character>\backup_<date>\); a reset can then be put right
local SETTINGS_FILES = { 'omni.lua', 'settings.lua', 'omni_sidekick.lua', 'omni_av.lua', 'omni_craftbook.lua', 'omni_folds.lua',
    'omni_ms.lua', 'omni_sea.lua', 'omni_sell.lua', 'omni_sky_marks.lua', 'omni_ventures.lua', 'training_data.lua' }
function A.backup_settings()
    pcall(function ()
        local ok, p = pcall(vana.game.party)
        local m = ok and p and p.members and p.members[1]
        if not m or not m.name or not m.id then return end
        local dir = root() .. '\\config\\addons\\omni\\' .. m.name .. '_' .. tostring(m.id) .. '\\'
        local probe = io.open(dir .. 'omni.lua', 'rb') or io.open(dir .. 'settings.lua', 'rb')
        if not probe then return end
        probe:close()
        local bdir = dir .. 'backup_' .. os.date('%Y-%m-%d') .. '\\'
        local done = io.open(bdir .. 'done.txt', 'rb')
        if done then done:close() return end
        pcall(function () vana.fs.create_dir(bdir) end)
        pcall(function () vana.fs.mkdir(bdir) end)
        for _, f in ipairs(SETTINGS_FILES) do
            local i = io.open(dir .. f, 'rb')
            if i then
                local data = i:read('*a')
                i:close()
                local o = io.open(bdir .. f, 'wb')
                if o then o:write(data) o:close() end
            end
        end
        local d = io.open(bdir .. 'done.txt', 'wb')
        if d then d:write(os.date('%Y-%m-%d %H:%M:%S')) d:close() end
    end)
end
local MARK = 'Compatibility layer: lets addons written for the Ashita v4 addon API run on VanaCore'
local lib_cache = {}
A.own_preload = setmetatable({}, { __mode = 'k' })
function A.compat_env(note)
    if CENV ~= nil or cenv_err then return CENV end
    local ok, err = pcall(function ()
        local f = io.open(root() .. '\\VanaCore.Core.dll', 'rb')
        if not f then error('VanaCore.Core.dll not found') end
        local data = f:read('*a')
        f:close()
        local i = data:find(MARK, 1, true)
        if not i then error('the Ashita layer is not in VanaCore.Core.dll') end
        local a = i
        while a > 1 and data:byte(a - 1) ~= 0 do a = a - 1 end
        local b = data:find('\0', i, true) or (#data + 1)
        local src = data:sub(a, b - 1)
        data = nil
        local env = setmetatable({}, { __index = _G })
        local fn, e2 = (setfenv and loadstring or load)(src, '@compat\\ashita.lua (Omni Core)')
        if not fn then error(e2) end
        if setfenv then setfenv(fn, env) end
        local ok2, e3 = pcall(fn)
        if not ok2 then error(e3) end
        -- require: the Ashita libraries (4.30's, then the shared ones), then omni's folder
        -- (Omni Core's own folder first: its renamed copies of omni's files - SideKick UI - are used over omni's)
        local own = (addon and addon.path or ''):gsub('[\\/]+$', '') .. '\\'
        local dirs = {
            own, root() .. '\\addons\\vanacore\\libs\\ashita-4.30\\', root() .. '\\addons\\vanacore\\libs\\ashita\\',
            A.omni_dir(), root() .. '\\addons\\ashita\\',
        }
        env.require = function (name)
            -- (what's been put in package.loaded first: Trove's host loads its screens with a stand-in imgui put there,
            -- whose Begin / End do nothing, so a screen draws inside the panel instead of opening its own window)
            if package.loaded[name] ~= nil then return package.loaded[name] end
            if lib_cache[name] ~= nil then return lib_cache[name] end
            local pre = package.preload[name]
            if pre and A.own_preload[pre] then pre = nil end -- (ours, below: it comes back here)
            if pre then local r = pre(name) lib_cache[name] = (r == nil) and true or r return lib_cache[name] end
            local rel = name:gsub('%.', '\\')
            for _, d in ipairs(dirs) do
                for _, cand in ipairs({ d .. rel .. '.lua', d .. rel .. '\\init.lua' }) do
                    local fh = io.open(cand, 'rb')
                    if fh then
                        local code = fh:read('*a')
                        fh:close()
                        local lf, le = (setfenv and loadstring or load)(code, '@' .. cand)
                        if not lf then error(le) end
                        if setfenv then setfenv(lf, env) end
                        local r = lf(name)
                        lib_cache[name] = (r == nil) and true or r
                        return lib_cache[name]
                    end
                end
            end
            return require(name)
        end
        -- (0.19.19: omni's saved settings files start with require('common') and the settings library runs them with
        -- the ordinary require, which doesn't look in libs\ashita: "module 'common' not found", and the settings were
        -- put back to their defaults. The ordinary require now finds the Ashita libraries through this one.)
        for _, lib in ipairs({ 'common', 'settings', 'sugar', 'switch', 'json', 'bitreader' }) do
            if package.preload[lib] == nil and package.loaded[lib] == nil then
                local fnp = function (n) return env.require(n) end
                A.own_preload[fnp] = true
                package.preload[lib] = fnp
            end
        end
        -- (0.19.42: a file loaded by loadfile / dofile from inside - the settings library reading a saved settings file -
        -- gets these globals too: run with the game's own, it had no T{} ("attempt to call global 'T'"), the settings
        -- were reset to defaults and saved over the real ones)
        env.loadfile = function (path, ...)
            local fn, e = loadfile(path, ...)
            if fn and setfenv then setfenv(fn, env) end
            return fn, e
        end
        env.dofile = function (path)
            local fn, e = env.loadfile(path)
            if not fn then error(e, 2) end
            return fn()
        end
        env.loadstring = function (src, name)
            local fn, e = (loadstring or load)(src, name)
            if fn and setfenv then setfenv(fn, env) end
            return fn, e
        end
        if not setfenv then
            env.load = function (src, name, mode, e2) return load(src, name, mode, e2 or env) end
        end
        A.backup_settings()
        -- omni's files look for their own things (assets, settings) by addon.path / addon.name: omni's folder
        env.addon = setmetatable({ name = 'omni', path = A.omni_dir() }, { __index = addon })
        -- (0.19.18: straight into the chat as the file wrote it - "[Happy Translate] ..." - as when omni ran it,
        -- not as an "[Omni Core]" note)
        env.print = function (...)
            local p = {}
            for i2 = 1, select('#', ...) do p[#p + 1] = tostring(select(i2, ...)) end
            local line = table.concat(p, ' ')
            if not pcall(vana.chat.write, line, 207) and note then note((line:gsub('[\30\31].', ''))) end
        end
        CENV = env
    end)
    if not ok then cenv_err = tostring(err) vana.log('omnicore: the Ashita layer could not be used: ' .. cenv_err) end
    return CENV
end
function A.compat_error() return cenv_err end
function A.require(name, note)
    local env = A.compat_env(note)
    if env then return env.require(name) end
    local r = A.load_shim(A.omni_dir() .. name .. '.lua', note)
    return r
end

-- load one of omni's files; returns the file's result and its events (nil events: they go to VanaCore directly)
function A.load(file, note)
    local env = A.compat_env(note)
    if env then
        -- a file in omni's folder: through its require, so omni's files that require each other share one copy
        local dir, name = file:match('^(.*[\\/])([^\\/]+)%.lua$')
        if dir and name and dir:lower():gsub('/', '\\') == A.omni_dir():lower():gsub('/', '\\') then
            local ok, res = pcall(env.require, name)
            if not ok then return nil, nil, res end
            return res, { compat = true, text_in = {}, packet_in = {}, packet_out = {}, d3d_present = {}, command = {}, load = {}, unload = {} }
        end
        local fh = io.open(file, 'rb')
        if not fh then return nil, nil, 'cannot open ' .. file end
        local code = fh:read('*a')
        fh:close()
        local fn, err = (setfenv and loadstring or load)(code, '@' .. file)
        if not fn then return nil, nil, err end
        if setfenv then setfenv(fn, env) end
        local ok, res = pcall(fn)
        if not ok then return nil, nil, res end
        return res, { compat = true, text_in = {}, packet_in = {}, packet_out = {}, d3d_present = {}, command = {}, load = {}, unload = {} }
    end
    return A.load_shim(file, note)
end

-- (the small stand-in)
function A.load_shim(file, note)
    local events = { text_in = {}, packet_in = {}, packet_out = {}, d3d_present = {}, command = {}, load = {}, unload = {} }
    local ashita = {
        events = { register = function (ev, _, f) if events[ev] then table.insert(events[ev], f) end end, unregister = function () end },
        misc = { play_sound = function (p) return pcall(function (...) return vana.system.play_sound(...) end, p) end },
        fs = { create_dir = function (p) return vana.fs.create_dir(p) end, create_directory = function (p) return vana.fs.create_dir(p) end,
               exists = function (p) return vana.fs.exists(p) end },
        memory = { find = function (...) return vana.memory.find(...) end, read_uint32 = function (a) return vana.memory.read_uint32(a) end,
                   read_uint8 = function (a) return vana.memory.read_uint8(a) end },
    }
    local function clean(t) return (tostring(t):gsub('[\30\31].', '')) end
    local env = setmetatable({}, { __index = function (_, k)
        if k == 'AshitaCore' then return A.AshitaCore end
        if k == 'ashita' then return ashita end
        if k == 'print' then return function (...) local p = {} for i = 1, select('#', ...) do p[#p + 1] = clean(select(i, ...)) end if note then note(table.concat(p, ' ')) end end end
        if k == 'LogManager' then return { Log = function () end } end
        if k == 'require' then return function (name)
            if name == 'imgui' then return imgui_lib() end
            if name == 'common' or name == 'sugar' then return true end
            if name == 'ffi' or name == 'bit' then return require(name) end
            -- omni's own data files (qdata.quests...): from omni's folder, with the same stand-in
            local mine = A.omni_dir() .. name:gsub('%.', '\\') .. '.lua'
            if vana.fs.exists(mine) then
                local cache = A.loaded
                if cache[mine] == nil then
                    local r = A.load(mine, note)
                    cache[mine] = (r == nil) and false or r
                end
                if cache[mine] ~= false then return cache[mine] end
            end
            return require(name)
        end end
        if k == 'T' then return function (t) return t end end
        local v = K[k]
        if v ~= nil then return v end
        imgui_lib()
        v = K[k]
        if v ~= nil then return v end
        return _G[k]
    end })
    local fn, err = loadfile_env(file, env)
    if not fn then return nil, nil, err end
    imgui_lib()
    local ok, res = pcall(fn)
    if not ok then return nil, nil, res end
    return res, events
end

-- run a loaded file's events
function A.fire(events, ev, e)
    if events and events.compat then
        -- (their events are VanaCore's own already; a command typed through /oc goes to the game's command line)
        if ev == 'command' and e and e.command then pcall(vana.chat.run, e.command) end
        return false
    end
    local blocked = false
    for _, f in ipairs(events[ev] or {}) do
        local ok, r = pcall(f, e)
        if ok and r == true then blocked = true end
        if type(e) == 'table' and e.blocked then blocked = true end
    end
    return blocked
end

-- a Tools page made from one of omni's files: spec { id, name, icon, file, render = fn(mod, cfg, w, h, sub), subs?,
-- command = word, note = fn }; the file is read from omni's own folder (never copied or changed)
function A.tool(spec)
    local T = { id = spec.id, name = spec.name, icon = spec.icon or 'circle-info', widgets = true, subs = spec.subs }
    local mod, ev, err
    local tried = false
    local function load_now()
        if tried then return end
        tried = true
        -- (spec.skip_events = { unload = true }: those of its events left out - e.g. Happy Translate's unload, which
        -- stops the translate helper omni's own copy is using too, every time Omni Core reloads)
        local env, real = A.compat_env(spec.note), nil
        if spec.skip_events and env and env.ashita and env.ashita.events then
            real = env.ashita.events.register
            env.ashita.events.register = function (e, n, f) if spec.skip_events[e] then return end return real(e, n, f) end
        end
        mod, ev, err = A.load(spec.path or (A.omni_dir() .. spec.file), spec.note)
        if real then env.ashita.events.register = real end
        if ev then A.fire(ev, 'load', {}) end
        if mod and spec.after then local ok, e = pcall(spec.after, mod, T) if not ok then err = e end end
    end
    T.load_now = load_now
    -- (lazy: loaded the first time its page opens - nothing of it runs before then)
    function T.seed() if not spec.lazy then load_now() end end
    function T.widgets(cfg, w, h, sub)
        T.cfg = cfg
        load_now()
        if not mod then vana.imgui.TextColored({ 1, 0.5, 0.5, 1 }, spec.name .. ' did not load: ' .. tostring(err)) return end
        local ok, e = pcall(spec.render, mod, cfg, w, h, sub)
        if not ok then vana.imgui.TextColored({ 1, 0.5, 0.5, 1 }, spec.name .. ': ' .. tostring(e)) end
    end
    function T.tick(cfg)
        T.cfg = cfg
        if ev and #ev.d3d_present > 0 then A.fire(ev, 'd3d_present', {}) end
        if mod and spec.frame then pcall(spec.frame, mod, cfg) end
    end
    function T.on_packet(id, data)
        if ev and #ev.packet_in > 0 then
            return A.fire(ev, 'packet_in', { id = id, data = data, data_raw = data, data_modified = data, size = #data, injected = false })
        end
    end
    function T.on_packet_out(id, data)
        if ev and #ev.packet_out > 0 then
            A.fire(ev, 'packet_out', { id = id, data = data, data_raw = data, data_modified = data, size = #data, injected = false })
        end
    end
    function T.on_text(mode, msg, raw)
        if ev and #ev.text_in > 0 then return A.fire(ev, 'text_in', { mode = mode, message = raw or msg, injected = false }) end
    end
    if spec.command then
        T.commands = { [spec.command] = function (rest)
            if ev then A.fire(ev, 'command', { command = '/' .. (spec.slash or spec.command) .. ' ' .. (rest or ''), blocked = false }) end
        end }
    end
    T.mod = function () return mod end
    return T
end

return A
