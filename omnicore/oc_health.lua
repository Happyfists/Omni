-------------------------------------------------------------------------------
-- Omni Core: keeping it running (Omni Core's own code, MIT - see LICENSE).
--   H.run(part, fn, ...)  runs one part of Omni Core (the bar, the chat, a page...) so that a mistake in it only
--                         stops that part: the error is kept (/oc report), written to VanaCore's log once, and
--                         said in the chat once a session. (VanaCore unloads an addon after 5 seconds of errors in
--                         a row, so a part failing every frame must never reach it.) A part that keeps failing is
--                         rested for a while, then tried again.
--   H.check()             on load: is Omni Core in boot.txt (else it's gone at the next start), is everything it
--                         uses in this VanaCore there.
--   H.backup()            once a day: Omni Core's settings (each character), its saved files, and the bundled
--                         addons' settings, copied to settings\addons\omnicore\_backups\<date>\. The last 7 kept.
--   H.restore(date)       puts a backup's files back.
--   H.report()            what to send when something's wrong.
-------------------------------------------------------------------------------

local H = { errors = {}, order = {}, told = {}, rest = {}, notes = {} }
local say = function (t) pcall(vana.chat.write, '[Omni Core] ' .. t, 106) end
function H.set_say(f) say = f end

local function clock() local ok, t = pcall(function () return vana.time.clock() end) return ok and t or os.clock() end

-------------------------------------------------------------------------------
-- errors
-------------------------------------------------------------------------------
local function keep(part, err)
    err = tostring(err)
    local key = part .. '|' .. err
    local e = H.errors[key]
    if not e then
        e = { part = part, err = err, n = 0, first = os.date('%H:%M:%S') }
        H.errors[key] = e
        H.order[#H.order + 1] = key
        if #H.order > 30 then H.errors[table.remove(H.order, 1)] = nil end
        pcall(vana.log, 'omnicore error in ' .. part .. ': ' .. err .. '\n' .. (debug and debug.traceback and debug.traceback('', 3) or ''))
    end
    e.n, e.last = e.n + 1, os.date('%H:%M:%S')
    if not H.told[part] then
        H.told[part] = true
        say(('something went wrong in %s - the rest carries on. (/oc report for the details)'):format(part))
    end
    -- failing again and again: rested for 10 seconds, then tried again (never long enough to unload Omni Core)
    local r = H.rest[part] or { n = 0, at = 0 }
    local now = clock()
    if now - r.at > 2 then r.n = 0 end
    r.n, r.at = r.n + 1, now
    if r.n >= 60 then r.until_ = now + 10 r.n = 0 end
    H.rest[part] = r
end

local function pack(...) return { n = select('#', ...), ... } end
function H.run(part, fn, ...)
    local r = H.rest[part]
    if r and r.until_ and clock() < r.until_ then return nil end
    if type(fn) ~= 'function' then return nil end
    local res = pack(xpcall(fn, function (e) return e end, ...))
    if res[1] then return (unpack or table.unpack)(res, 2, res.n) end
    keep(part, res[2])
    return nil
end
-- (for code that already catches its own errors: just keep it)
function H.note(part, err) keep(part, err) end
function H.count() local n = 0 for _ in pairs(H.errors) do n = n + 1 end return n end

-------------------------------------------------------------------------------
-- paths
-------------------------------------------------------------------------------
local function vroot()
    local p = (addon and addon.path or '.'):gsub('[\\/]+$', '')
    local r = p:gsub('[\\/]addons[\\/]vanacore[\\/]omnicore$', '')
    return (r ~= p) and r or (p .. '\\..\\..\\..')
end
H.vroot = vroot
local function read(path)
    local f = io.open(path, 'rb')
    if not f then return nil end
    local d = f:read('*a')
    f:close()
    return d
end
local function write(path, data)
    if vana.fs and vana.fs.write then
        local ok, r = pcall(function (...) return vana.fs.write(...) end, path, data)
        if ok and r then return true end
    end
    local f = io.open(path, 'wb')
    if not f then return false end
    f:write(data)
    f:close()
    return true
end
local function mkdir(p) pcall(function () vana.fs.create_dir(p) end) end
local function list(dir, which)
    local ok, r = pcall(function (...) return vana.fs.list(...) end, dir, nil, which)
    return (ok and type(r) == 'table') and r or {}
end

-------------------------------------------------------------------------------
-- the startup check
-------------------------------------------------------------------------------
local NEEDS = {
    'vana.events.on', 'vana.imgui.Begin', 'vana.imgui.End', 'vana.imgui.GetWindowDrawList', 'vana.imgui.GetMousePos',
    'vana.ui.screen', 'vana.gameui.window', 'vana.gameui.hide', 'vana.gameui.show', 'vana.gameui.move', 'vana.gameui.rect',
    'vana.config.get', 'vana.config.set', 'vana.game.party', 'vana.game.player', 'vana.game.self', 'vana.game.target',
    'vana.game.entity', 'vana.chat.write', 'vana.settings.register', 'vana.gamedata.items', 'vana.gamedata.zones',
    'vana.fs.exists', 'vana.fs.create_dir', 'vana.fs.list', 'vana.time.clock',
}
local function lookup(path)
    local t = { vana = vana } -- (the addon's own vana, whether or not it's in _G)
    for part in path:gmatch('[^%.]+') do
        if type(t) ~= 'table' and type(t) ~= 'userdata' then return nil end
        local ok, v = pcall(function () return t[part] end)
        if not ok then return nil end
        t = v
    end
    return t
end
function H.missing()
    local out = {}
    for _, p in ipairs(NEEDS) do if lookup(p) == nil then out[#out + 1] = p end end
    return out
end
function H.in_boot()
    local data = read(vroot() .. '\\scripts\\boot.txt')
    if not data then return nil end
    for line in data:gmatch('[^\r\n]+') do
        local l = line:lower()
        if not l:match('^%s*#') and not l:match('^%s*;') and l:match('^%s*/+addon%s+load%s+omnicore') then return true end
    end
    return false
end
function H.check(version)
    H.notes = {}
    local miss = H.missing()
    if #miss > 0 then
        H.notes[#H.notes + 1] = 'this VanaCore (' .. tostring(vana.version) .. ') is missing: ' .. table.concat(miss, ', ')
        say(('this VanaCore (%s) is missing things Omni Core uses: %s. Some parts may not show - update VanaCore, or tell the author.'):format(tostring(vana.version), table.concat(miss, ', ')))
    end
    local b = H.in_boot()
    if b == false then
        H.notes[#H.notes + 1] = 'not in scripts\\boot.txt'
        say("isn't in VanaCore's scripts\\boot.txt, so it won't be there next time the game starts. Type /oc boot to add it.")
    end
end
function H.add_to_boot()
    local p = vroot() .. '\\scripts\\boot.txt'
    local data = read(p)
    if not data then return false, 'boot.txt not found at ' .. p end
    if H.in_boot() then return true, 'already there' end
    local nl = data:find('\r\n', 1, true) and '\r\n' or '\n'
    if #data > 0 and not data:match('[\r\n]$') then data = data .. nl end
    data = data .. '//addon load omnicore vanacore' .. nl
    if write(p, data) then return true, 'added' end
    return false, 'could not write ' .. p
end

-------------------------------------------------------------------------------
-- backups
-------------------------------------------------------------------------------
-- Omni Core's own saved files (beside it) - your data, never part of an update
local OWN = { 'adeptus.txt', 'roe_mine.txt', 'tdebuff.txt', 'jachat.txt', 'loot.txt', 'loot_seen.txt', 'rollorder.txt', 'training.txt' }
local function bdir() return vroot() .. '\\settings\\addons\\omnicore\\_backups\\' end

-- every file to copy: { from, to-inside-the-backup }
local function sources()
    local out = {}
    local sroot = vroot() .. '\\settings\\addons\\omnicore\\'
    for _, ch in ipairs(list(sroot, 'folders')) do
        if ch ~= '_backups' and not ch:match('^%.') then
            local f = sroot .. ch .. '\\settings.json'
            if read(f) then out[#out + 1] = { f, 'omnicore\\' .. ch .. '\\settings.json' } end
        end
    end
    local ap = (addon and addon.path or '.'):gsub('[\\/]+$', '') .. '\\'
    for _, n in ipairs(OWN) do if read(ap .. n) then out[#out + 1] = { ap .. n, 'files\\' .. n } end end
    for _, n in ipairs(list(ap, 'files')) do
        if n:match('^ultimates_.*%.txt$') then out[#out + 1] = { ap .. n, 'files\\' .. n } end
    end
    -- the bundled addons' settings (SideKick, Happy Healer, the omni pages): config\addons\omni\<character_id>\
    local oroot = vroot() .. '\\config\\addons\\omni\\'
    for _, ch in ipairs(list(oroot, 'folders')) do
        for _, n in ipairs(list(oroot .. ch, 'files')) do
            if n:match('%.lua$') or n:match('%.json$') then out[#out + 1] = { oroot .. ch .. '\\' .. n, 'omni\\' .. ch .. '\\' .. n } end
        end
    end
    return out
end

function H.backups()
    local names = {}
    for _, n in ipairs(list(bdir(), 'folders')) do if n:match('^%d%d%d%d%-%d%d%-%d%d') then names[#names + 1] = n end end
    table.sort(names)
    return names
end

local function remove_tree(dir)
    for _, n in ipairs(list(dir, 'files')) do pcall(function (...) return vana.fs.remove(...) end, dir .. '\\' .. n) end
    for _, n in ipairs(list(dir, 'folders')) do remove_tree(dir .. '\\' .. n) end
    pcall(function (...) return vana.fs.remove(...) end, dir)
end

function H.backup(force, name)
    name = name or os.date('%Y-%m-%d')
    local dir = bdir() .. name
    if not force and read(dir .. '\\done.txt') then return true, 0 end
    local n = 0
    for _, s in ipairs(sources()) do
        local data = read(s[1])
        if data and #data > 0 then
            local to = dir .. '\\' .. s[2]
            mkdir((to:gsub('\\[^\\]+$', '')))
            if write(to, data) then n = n + 1 end
        end
    end
    mkdir(dir)
    write(dir .. '\\done.txt', os.date('%Y-%m-%d %H:%M:%S') .. '\r\n' .. n .. ' files\r\n')
    -- the last 7 kept
    local all = H.backups()
    for i = 1, #all - 7 do remove_tree(bdir() .. all[i]) end
    return true, n
end

-- put a backup back: the files are copied over the live ones. Omni Core's own settings.json for the character you're
-- on is handed back as a table (the running settings are replaced from it by omnicore.lua, so it's not written over
-- when Omni Core saves)
function H.restore(name, me)
    local all = H.backups()
    if #all == 0 then return false, 'there are no backups yet' end
    if not name or name == '' or name == 'latest' then name = all[#all] end
    local found
    for _, n in ipairs(all) do if n == name then found = true end end
    if not found then return false, 'no backup called ' .. name .. ' (there are: ' .. table.concat(all, ', ') .. ')' end
    -- today's state first, so a restore can be undone
    H.backup(true, os.date('%Y-%m-%d_%H%M%S') .. '_before_restore')
    local dir = bdir() .. name
    local n, mine = 0, nil
    local sroot = vroot() .. '\\settings\\addons\\omnicore\\'
    local ap = (addon and addon.path or '.'):gsub('[\\/]+$', '') .. '\\'
    local oroot = vroot() .. '\\config\\addons\\omni\\'
    local function walk(sub)
        for _, f in ipairs(list(dir .. '\\' .. sub, 'files')) do
            local rel = sub .. '\\' .. f
            local data = read(dir .. '\\' .. rel)
            if data then
                local top, rest = rel:match('^([^\\]+)\\(.*)$')
                if top == 'omnicore' then
                    local ch = rest:match('^([^\\]+)\\')
                    if me and ch and ch:lower() == me:lower() then
                        local ok, t = pcall(function (...) return vana.json.decode(...) end, data)
                        if ok and type(t) == 'table' then mine = t n = n + 1 end
                    else
                        mkdir(sroot .. (rest:gsub('\\[^\\]+$', '')))
                        if write(sroot .. rest, data) then n = n + 1 end
                    end
                elseif top == 'files' then if write(ap .. rest, data) then n = n + 1 end
                elseif top == 'omni' then
                    mkdir(oroot .. (rest:gsub('\\[^\\]+$', '')))
                    if write(oroot .. rest, data) then n = n + 1 end
                end
            end
        end
        for _, d in ipairs(list(dir .. '\\' .. sub, 'folders')) do walk(sub .. '\\' .. d) end
    end
    for _, top in ipairs({ 'omnicore', 'files', 'omni' }) do walk(top) end
    return true, n, mine, name
end

-------------------------------------------------------------------------------
-- the report
-------------------------------------------------------------------------------
function H.report(version, extra)
    local out = {}
    out[#out + 1] = ('Omni Core %s on VanaCore %s, %s'):format(tostring(version), tostring(vana.version), os.date('%Y-%m-%d %H:%M'))
    local b = H.in_boot()
    out[#out + 1] = 'in boot.txt: ' .. (b == nil and '? (not found)' or (b and 'yes' or 'NO'))
    local miss = H.missing()
    out[#out + 1] = 'VanaCore pieces missing: ' .. (#miss == 0 and 'none' or table.concat(miss, ', '))
    local okl, al = pcall(function () return vana.addons.loaded() end)
    if okl and type(al) == 'table' then
        local names = {}
        for _, a in ipairs(al) do names[#names + 1] = tostring(a.name) .. ((a.state and a.state ~= 1) and ('(state ' .. tostring(a.state) .. ')') or '') end
        out[#out + 1] = 'addons loaded: ' .. table.concat(names, ', ')
    end
    local bk = H.backups()
    out[#out + 1] = 'backups: ' .. (#bk == 0 and 'none yet' or (bk[#bk] .. ' (' .. #bk .. ' kept)'))
    for _, l in ipairs(extra or {}) do out[#out + 1] = l end
    if #H.order == 0 then
        out[#out + 1] = 'errors this session: none'
    else
        out[#out + 1] = 'errors this session:'
        for _, k in ipairs(H.order) do
            local e = H.errors[k]
            if e then out[#out + 1] = ('  [%s] x%d (%s-%s) %s'):format(e.part, e.n, e.first, e.last or e.first, e.err) end
        end
    end
    return out
end
function H.write_report(version, extra)
    local lines = H.report(version, extra)
    local p = (addon and addon.path or '.'):gsub('[\\/]+$', '') .. '\\report.txt'
    write(p, table.concat(lines, '\r\n') .. '\r\n')
    return lines, p
end

return H
