-------------------------------------------------------------------------------
-- Omni Core: Records of Eminence on by themselves (Omni Core's own code, MIT - see LICENSE).
--   Kept on: any objective you tick in RoE > All objectives is kept on (put back when it finishes, if it repeats).
--   Zones: in a zone with a kill objective (Conflict: West Ronfaure, Conflict: Rala Waterways I ...), it's turned on.
--   Zone bosses: in a zone with a Subjugation objective (its NM), that's turned on too.
--   Drops: an item that counts for a Spoils objective drops into the treasure pool -> that objective is turned on
--   before it's yours, so it counts.
--   It only ever takes off objectives it put on itself, and only when it needs the room (30 at most): yours stay.
--   Never one you've finished that can't be repeated, and never again one the server turned down this session.
--   It sends what the game's own RoE menu sends (0x10C start, 0x10D take off), one at a time, never while zoning.
--   What's on comes from the server (0x111 - each objective and its progress; 0x112 - what's finished).
--   The objectives' data (oc_roe_data.lua) is from LandSandBoat (GPL v3 data).
--   Pages: RoE > Automatic, RoE > All objectives.   /oc roe [on | off | zones / drops / bosses on|off | status]
-------------------------------------------------------------------------------

local L = require('oc_look')
local P, F, S, u32 = L.P, L.F, L.S, L.u32
local imgui = vana.imgui

local T = { id = 'roe', name = 'Automatic', icon = 'list-check', group = 'RoE', order = 1 }
local st = { active = {}, progress = {}, done = {}, got_active = false, zone = nil, zone_at = 0, queue = {}, sent = {},
    failed = {}, mine = {}, log = {}, next_send = 0, last_check = 0 }
T.st = st

local function clock() local ok, t = pcall(vana.time.clock) return ok and t or os.clock() end
local function note(t) pcall(vana.chat.write, '[Omni Core] RoE: ' .. t, 207) end
local function u16(d, o) local a, b = d:byte(o + 1, o + 2) return (a or 0) + (b or 0) * 256 end
local function u32le(d, o) local a, b, c, e = d:byte(o + 1, o + 4) return (a or 0) + (b or 0) * 256 + (c or 0) * 65536 + (e or 0) * 16777216 end

-------------------------------------------------------------------------------
-- the data
-------------------------------------------------------------------------------
local D, BY_ID, BY_ITEM, ZONE_IDS, ALL
local function data()
    if D then return D end
    local ok, d = pcall(require, 'oc_roe_data')
    D = (ok and type(d) == 'table') and d or { zone = {}, loot = {}, boss = {}, all = {} }
    D.boss, D.all = D.boss or {}, D.all or {}
    BY_ID, BY_ITEM, ALL = {}, {}, {}
    for _, r in ipairs(D.all) do ALL[r[1]] = { id = r[1], name = r[2], section = r[3], goal = r[4], rep = r[5], kind = 'other' } end
    for _, r in ipairs(D.boss) do BY_ID[r[1]] = { id = r[1], name = r[2], zone_ids = r[3], goal = r[4], rep = r[5], kind = 'boss' } end
    for _, r in ipairs(D.zone) do BY_ID[r[1]] = { id = r[1], name = r[2], zones = r[3], mobs = r[4], goal = r[5], rep = r[6], kind = 'zone' } end
    for _, r in ipairs(D.loot) do
        local o = { id = r[1], name = r[2], items = r[3], goal = r[4], rep = r[5], kind = 'loot' }
        BY_ID[r[1]] = o
        for _, it in ipairs(r[3]) do BY_ITEM[it] = BY_ITEM[it] or {} table.insert(BY_ITEM[it], o) end
    end
    return D
end
-- the game's zone names as LandSandBoat's keys: "Batallia Downs [S]" -> BATALLIA_DOWNS_S, "Ifrit's Cauldron" -> IFRITS_CAULDRON
local function key_of(name)
    local k = (name or ''):upper():gsub("'", ''):gsub('%[S%]', 'S'):gsub('[^%w]+', '_'):gsub('^_+', ''):gsub('_+$', '')
    return k
end
local function zone_key(id)
    ZONE_IDS = ZONE_IDS or {}
    if ZONE_IDS[id] == nil then
        local ok, row = pcall(function () return vana.gamedata.zones[id] end)
        ZONE_IDS[id] = (ok and row and key_of(row.name or row.en)) or false
    end
    return ZONE_IDS[id] or nil
end
local function obj(id) data() return BY_ID[id] or ALL[id] end
T.obj = obj
local function name_of(id) local o = obj(id) return o and o.name or ('#' .. tostring(id)) end
T.name_of = name_of
-- the ones you keep on (per character: cfg.roe_pins, "12 215 4008")
local PINS, PINS_SRC = {}, nil
local function pins(cfg)
    local src = cfg and cfg.roe_pins or ''
    if src ~= PINS_SRC then
        PINS, PINS_SRC = {}, src
        for n in src:gmatch('%d+') do PINS[tonumber(n)] = true end
    end
    return PINS
end
T.pins = pins
function T.set_pin(cfg, id, on)
    local p = pins(cfg)
    p[id] = on or nil
    local t = {}
    for k in pairs(p) do t[#t + 1] = k end
    table.sort(t)
    cfg.roe_pins = table.concat(t, ' ')
    PINS_SRC = cfg.roe_pins
    T.dirty = true
end

-------------------------------------------------------------------------------
-- what's on (from the server)
-------------------------------------------------------------------------------
local function count_active() local n = 0 for _ in pairs(st.active) do n = n + 1 end return n end
local function read_active(d)
    if #d < 4 + 30 * 4 then return end
    local act, prog = {}, {}
    for i = 0, 29 do
        local v = u32le(d, 4 + i * 4)
        local id, c = v % 4096, math.floor(v / 4096)
        if id ~= 0 then act[id] = true prog[id] = c end
    end
    st.active, st.progress, st.got_active = act, prog, true
    -- what was sent and is now on: no longer waiting
    for id, s in pairs(st.sent) do
        if s.kind == 'start' and act[id] then st.sent[id] = nil end
        if s.kind == 'remove' and not act[id] then st.sent[id] = nil st.mine[id] = nil end
    end
end
local function read_done(d)
    if #d < 4 + 128 + 2 then return end
    local base = u16(d, 4 + 128) * 1024
    for b = 0, 127 do
        local byte = d:byte(4 + b + 1) or 0
        for bit = 0, 7 do
            local id = base + b * 8 + bit
            st.done[id] = (math.floor(byte / 2 ^ bit) % 2) == 1 or nil
        end
    end
end
function T.seed()
    -- (after a reload: the last ones the game had)
    pcall(function ()
        local d = vana.packets.last(true, 0x111)
        if type(d) == 'string' then read_active(d) end
        local d2 = vana.packets.last(true, 0x112)
        if type(d2) == 'string' then read_done(d2) end
    end)
    pcall(function ()
        local f = io.open((addon and addon.path or '.') .. '\\roe_mine.txt', 'rb')
        if f then for id in f:read('*a'):gmatch('%d+') do st.mine[tonumber(id)] = true end f:close() end
    end)
end
local function save_mine()
    pcall(function ()
        local t = {}
        for id in pairs(st.mine) do t[#t + 1] = tostring(id) end
        local f = io.open((addon and addon.path or '.') .. '\\roe_mine.txt', 'wb')
        if f then f:write(table.concat(t, ' ')) f:close() end
    end)
end

-------------------------------------------------------------------------------
-- sending (one at a time)
-------------------------------------------------------------------------------
local function logit(t)
    table.insert(st.log, 1, os.date('%H:%M ') .. t)
    if #st.log > 12 then table.remove(st.log) end
end
local function queued(id) for _, q in ipairs(st.queue) do if q.id == id then return q end end end
local function can_take(o)
    if not o then return false end
    if st.active[o.id] or st.failed[o.id] or st.sent[o.id] or queued(o.id) then return false end
    if st.done[o.id] and not o.rep then return false end
    return true
end
local function want(o, why, front)
    if not can_take(o) then return end
    local q = { kind = 'start', id = o.id, why = why }
    if front then table.insert(st.queue, 1, q) else st.queue[#st.queue + 1] = q end
end
local function send(q)
    local pid = (q.kind == 'start') and 0x10C or 0x10D
    local data = string.char(pid % 256, 0x04 + math.floor(pid / 256) % 2, 0, 0, q.id % 256, math.floor(q.id / 256), 0, 0)
    local ok = pcall(function () return vana.packets.inject(false, pid, data) end)
    if ok then
        st.sent[q.id] = { kind = q.kind, at = clock(), why = q.why }
        if q.kind == 'start' then st.mine[q.id] = true save_mine() end
        logit((q.kind == 'start' and 'on: ' or 'off: ') .. name_of(q.id) .. (q.why and (' (' .. q.why .. ')') or ''))
        if T.cfg and T.cfg.roe_quiet ~= true then note((q.kind == 'start' and 'turned on ' or 'took off ') .. name_of(q.id) .. (q.why and (' - ' .. q.why) or '')) end
    end
    return ok
end
-- room for one more: take off the oldest one Omni Core put on that isn't for here (never yours)
local function make_room(keep)
    local here = st.zone and zone_key(st.zone)
    for id in pairs(st.mine) do
        local o = BY_ID[id]
        local for_here = o and o.kind == 'zone' and here and (function () for _, z in ipairs(o.zones) do if z == here then return true end end end)()
        local pinned = T.cfg and pins(T.cfg)[id]
        local boss_here = o and o.kind == 'boss' and st.zone and (function () for _, z in ipairs(o.zone_ids) do if z == st.zone then return true end end end)()
        if st.active[id] and not keep[id] and not for_here and not boss_here and not pinned and not st.sent[id] then
            table.insert(st.queue, 1, { kind = 'remove', id = id, why = 'making room' })
            return true
        end
    end
    return false
end

-------------------------------------------------------------------------------
-- each frame
-------------------------------------------------------------------------------
function T.tick(cfg)
    T.cfg = cfg
    if cfg.roe_auto == false then st.queue = {} return end
    local now = clock()
    -- never while zoning, or in the first seconds in a zone (the server's list comes first)
    local zok, zoning = pcall(function () return vana.game.zoning() end)
    if zok and zoning then st.zone_at = now return end
    local sok, id, zone = pcall(function () return vana.game.self() end)
    if not sok or id == nil then return end
    if zone ~= st.zone then st.zone, st.zone_at = zone, now end
    if now - st.zone_at < 4 or not st.got_active then return end
    -- something sent that never came back on: the server said no - not again this session
    for oid, s in pairs(st.sent) do
        if now - s.at > 8 then
            if s.kind == 'start' then st.failed[oid] = true st.mine[oid] = nil logit('the server said no: ' .. name_of(oid)) end
            st.sent[oid] = nil
        end
    end
    -- once a second: this zone's objectives
    if now - st.last_check > 1 then
        st.last_check = now
        data()
        for pid in pairs(pins(cfg)) do want(obj(pid) or { id = pid, rep = true }, 'kept on') end
        if cfg.roe_bosses ~= false then
            for _, r in ipairs(D.boss) do
                for _, z in ipairs(r[3]) do if z == zone then want(BY_ID[r[1]], 'zone boss') break end end
            end
        end
        local here = zone_key(zone)
        if cfg.roe_zones ~= false and here then
            for _, r in ipairs(D.zone) do
                for _, z in ipairs(r[3]) do if z == here then want(BY_ID[r[1]], 'in this zone') break end end
            end
        end
    end
    -- the next one out (1.5 s apart)
    if #st.queue > 0 and now >= st.next_send then
        local q = table.remove(st.queue, 1)
        if q.kind == 'start' and not can_take(obj(q.id) or { id = q.id, rep = true }) then return end
        if q.kind == 'start' then
            local pending = 0
            for _, s in pairs(st.sent) do if s.kind == 'start' then pending = pending + 1 end end
            if count_active() + pending >= 30 then
                if cfg.roe_free ~= false and make_room({ [q.id] = true }) then
                    table.insert(st.queue, 2, q) -- (after the one coming off)
                else
                    logit('no room for ' .. name_of(q.id) .. ' (30 on)')
                end
                return
            end
        end
        send(q)
        st.next_send = now + 1.5
    end
end

function T.on_packet(id, d)
    if id == 0x111 then read_active(d)
    elseif id == 0x112 then read_done(d)
    elseif id == 0x0D2 and T.cfg and T.cfg.roe_auto ~= false and T.cfg.roe_drops ~= false and #d >= 0x12 then
        -- an item into the treasure pool: a Spoils objective for it goes on first, so it counts when it's yours
        data()
        local item = u16(d, 0x10)
        for _, o in ipairs(BY_ITEM[item] or {}) do want(o, 'it dropped', true) end
    end
end

-------------------------------------------------------------------------------
-- the page (Dailies > Records of Eminence)
-------------------------------------------------------------------------------
local function sw(dl, key, x, y, label, on)
    local w = L.measure(label, F.semi, 13) + S(34)
    if L.button(dl, key, x, y, w, S(22), (on and '[on]  ' or '[off]  ') .. label, on and P.ok or P.dim) then return w, true end
    return w, false
end
function T.draw(dl, x, y, w, h, cfg)
    T.cfg = cfg
    data()
    local yy = y + S(4)
    L.text(dl, x, yy, 'RECORDS OF EMINENCE', P.gold, F.semi, 15)
    L.text(dl, x + L.measure('RECORDS OF EMINENCE', F.semi, 15) + S(12), yy + S(2),
        st.got_active and (count_active() .. ' of 30 on') or 'waiting for the server\'s list (zone once)', P.dim, F.text, 13)
    yy = yy + S(28)
    local xx = x
    local bw, hit = sw(dl, 'roe_auto', xx, yy, 'Automatic', cfg.roe_auto ~= false)
    if hit then cfg.roe_auto = (cfg.roe_auto == false) T.dirty = true end
    xx = xx + bw + S(8)
    bw, hit = sw(dl, 'roe_zones', xx, yy, 'This zone\'s kills', cfg.roe_zones ~= false)
    if hit then cfg.roe_zones = (cfg.roe_zones == false) T.dirty = true end
    xx = xx + bw + S(8)
    bw, hit = sw(dl, 'roe_drops', xx, yy, 'Drops', cfg.roe_drops ~= false)
    if hit then cfg.roe_drops = (cfg.roe_drops == false) T.dirty = true end
    xx = xx + bw + S(8)
    bw, hit = sw(dl, 'roe_bosses', xx, yy, 'Zone bosses', cfg.roe_bosses ~= false)
    if hit then cfg.roe_bosses = (cfg.roe_bosses == false) T.dirty = true end
    xx = xx + bw + S(8)
    bw, hit = sw(dl, 'roe_free', xx, yy, 'Make room', cfg.roe_free ~= false)
    if hit then cfg.roe_free = (cfg.roe_free == false) T.dirty = true end
    xx = xx + bw + S(8)
    bw, hit = sw(dl, 'roe_quiet', xx, yy, 'Quiet', cfg.roe_quiet == true)
    if hit then cfg.roe_quiet = not (cfg.roe_quiet == true) T.dirty = true end
    yy = yy + S(32)
    -- left: what's on; right: this zone's and what was done
    local colw = (w - S(16)) / 2
    L.text(dl, x, yy, 'ON NOW', P.dim, F.semi, 11)
    L.text(dl, x + colw + S(16), yy, 'THIS ZONE', P.dim, F.semi, 11)
    local ly = yy + S(18)
    local list = {}
    for id in pairs(st.active) do list[#list + 1] = id end
    table.sort(list, function (a, b) return name_of(a) < name_of(b) end)
    for _, id in ipairs(list) do
        if ly > y + h - S(16) then break end
        local o = obj(id)
        local prog = st.progress[id] or 0
        local tag = o and o.goal and (prog .. '/' .. o.goal) or tostring(prog)
        L.text(dl, x, ly, (pins(cfg)[id] and '* ' or '') .. name_of(id), st.mine[id] and P.gold2 or P.text, F.text, 13)
        local tw = L.measure(tag, F.semi, 12)
        L.text(dl, x + colw - tw, ly + S(1), tag, P.text2, F.semi, 12)
        ly = ly + S(18)
    end
    if #list == 0 then L.text(dl, x, ly, st.got_active and 'none' or '-', P.dim, F.text, 13) end
    local ry = yy + S(18)
    local here = st.zone and zone_key(st.zone)
    local n = 0
    for _, r in ipairs(D.zone) do
        for _, z in ipairs(r[3]) do
            if z == here then
                n = n + 1
                local col = st.active[r[1]] and P.ok or (st.failed[r[1]] and P.danger or ((st.done[r[1]] and not r[6]) and P.dim or P.text))
                local tag = st.active[r[1]] and 'on' or (st.failed[r[1]] and 'server said no' or ((st.done[r[1]] and not r[6]) and 'finished' or 'next'))
                L.text(dl, x + colw + S(16), ry, r[2], col, F.text, 13)
                L.text(dl, x + w - L.measure(tag, F.text, 11), ry + S(1), tag, P.dim, F.text, 11)
                ry = ry + S(18)
                break
            end
        end
    end
    for _, r in ipairs(D.boss) do
        for _, z in ipairs(r[3]) do
            if z == st.zone then
                n = n + 1
                local col = st.active[r[1]] and P.ok or (st.failed[r[1]] and P.danger or ((st.done[r[1]] and not r[5]) and P.dim or P.text))
                local tag = st.active[r[1]] and 'on' or (st.failed[r[1]] and 'server said no' or ((st.done[r[1]] and not r[5]) and 'finished' or 'next'))
                L.text(dl, x + colw + S(16), ry, r[2], col, F.text, 13)
                L.text(dl, x + w - L.measure(tag, F.text, 11), ry + S(1), tag, P.dim, F.text, 11)
                ry = ry + S(18)
                break
            end
        end
    end
    if n == 0 then L.text(dl, x + colw + S(16), ry, 'no kill or boss objectives here', P.dim, F.text, 13) ry = ry + S(18) end
    ry = ry + S(12)
    L.text(dl, x + colw + S(16), ry, 'DONE BY OMNI CORE', P.dim, F.semi, 11)
    ry = ry + S(18)
    for _, line in ipairs(st.log) do
        if ry > y + h - S(16) then break end
        L.text(dl, x + colw + S(16), ry, line, P.text2, F.text, 12)
        ry = ry + S(16)
    end
    L.text(dl, x, y + h - S(14), 'Gold = put on by Omni Core (only those are ever taken off, and only to make room).  * = kept on (RoE > All objectives).', P.dim, F.text, 11)
end

T.commands = { roe = function (rest)
    local cfg = T.cfg
    if not cfg then return end
    rest = (rest or ''):lower()
    local function say(t) note(t) end
    if rest == 'on' or rest == 'off' then cfg.roe_auto = rest == 'on' T.dirty = true say('automatic ' .. rest)
    elseif rest:match('^zones? ') then cfg.roe_zones = rest:match('on$') ~= nil T.dirty = true say('zone kills ' .. (cfg.roe_zones and 'on' or 'off'))
    elseif rest:match('^boss') then cfg.roe_bosses = rest:match('on$') ~= nil T.dirty = true say('zone bosses ' .. (cfg.roe_bosses and 'on' or 'off'))
    elseif rest:match('^drops? ') then cfg.roe_drops = rest:match('on$') ~= nil T.dirty = true say('drops ' .. (cfg.roe_drops and 'on' or 'off'))
    else say(('%s; %s of 30 on; %d put on by Omni Core. Dailies > Records of Eminence for more.'):format(
        cfg.roe_auto == false and 'automatic off' or 'automatic on', st.got_active and tostring(count_active()) or '?',
        (function () local k = 0 for _ in pairs(st.mine) do k = k + 1 end return k end)())) end
end }

-------------------------------------------------------------------------------
-- RoE > All objectives: every one, by the game menu's sections; tick to keep it on; On / Off now
-------------------------------------------------------------------------------
local function text_w(t)
    local a, b = imgui.CalcTextSize(t)
    if type(a) == 'table' then return a[1] or a.x or 0 end
    return tonumber(a) or (#t * 7)
end
local fit_memo = {}
local function fit(t, room)
    if room <= 20 then return '' end
    room = math.floor(room / 8) * 8
    local key = room .. '|' .. t
    if fit_memo[key] then return fit_memo[key] end
    local r = (function ()
    if text_w(t) <= room then return t end
    local n = #t
    while n > 1 and text_w(t:sub(1, n) .. '...') > room do n = n - 1 end
    return t:sub(1, n) .. '...'
    end)()
    fit_memo[key] = r
    return r
end
local Lst = { id = 'roe_list', name = 'All objectives', icon = 'list', group = 'RoE', order = 2, widgets = true }
local ui = { find = { '' }, only = { false }, open = {} }
function Lst.widgets(cfg, w, h)
    T.cfg = cfg
    data()
    local p = pins(cfg)
    local np = 0 for _ in pairs(p) do np = np + 1 end
    imgui.TextColored(L.rgba and L.rgba(P.gold) or { 1, 0.8, 0.4, 1 }, ('%s of 30 on now  -  %d kept on'):format(st.got_active and tostring(count_active()) or '?', np))
    imgui.SameLine(0, 16)
    imgui.PushItemWidth(240)
    imgui.InputTextWithHint('##roe_find', 'find an objective', ui.find, 64)
    imgui.PopItemWidth()
    imgui.SameLine(0, 12)
    imgui.Checkbox('only ticked / on##roe_only', ui.only)
    imgui.TextDisabled('Tick = keep it on all the time (put back on when it finishes, if it repeats; never taken off for room).')
    imgui.Separator()
    local find = (ui.find[1] or ''):lower()
    local sections, order = {}, {}
    for _, r in ipairs(D.all) do
        local id = r[1]
        local show = (find == '' or r[2]:lower():find(find, 1, true) or r[3]:lower():find(find, 1, true))
        if show and ui.only[1] and not (p[id] or st.active[id]) then show = false end
        if show then
            if not sections[r[3]] then sections[r[3]] = {} order[#order + 1] = r[3] end
            table.insert(sections[r[3]], r)
        end
    end
    if imgui.BeginChild('##roe_list_scroll', { 0, 0 }, false, 0) then
        for _, sec in ipairs(order) do
            local list = sections[sec]
            local on_n = 0
            for _, r in ipairs(list) do if st.active[r[1]] or p[r[1]] then on_n = on_n + 1 end end
            local label = sec .. '  (' .. #list .. (on_n > 0 and (', ' .. on_n .. ' on / kept') or '') .. ')##roesec_' .. sec
            if find ~= '' or ui.only[1] then imgui.SetNextItemOpen(true) end
            if imgui.CollapsingHeader(label) then
                for _, r in ipairs(list) do
                    local id = r[1]
                    local tick = { p[id] == true }
                    local finished = st.done[id] and not r[5]
                    if imgui.Checkbox('##roe_pin' .. id, tick) then T.set_pin(cfg, id, tick[1]) end
                    if imgui.IsItemHovered() then imgui.SetTooltip(finished and 'Finished - it can\'t be done again' or 'Keep this one on') end
                    imgui.SameLine(0, 6)
                    local col = st.active[id] and { 0.55, 0.9, 0.55, 1 } or (finished and { 0.5, 0.5, 0.55, 1 } or { 0.92, 0.92, 0.95, 1 })
                    -- 1.3.31: the name cut to the room before the state column (it ran under it), the whole name on hover
                    local col_state = math.max(200, w - 200)
                    local cx = imgui.GetCursorPosX and imgui.GetCursorPosX() or 30
                    imgui.TextColored(col, fit(r[2], col_state - cx - 10))
                    if imgui.IsItemHovered() then imgui.SetTooltip(r[2]) end
                    imgui.SameLine(col_state)
                    local state
                    if st.active[id] then state = ('on  %d/%d'):format(st.progress[id] or 0, r[4])
                    elseif finished then state = 'finished'
                    elseif st.failed[id] then state = 'server said no'
                    else state = (r[5] and 'repeats' or '') end
                    imgui.TextDisabled(state)
                    imgui.SameLine(col_state + 105)
                    if st.active[id] then
                        if imgui.SmallButton('Take off##roe_off' .. id) then
                            table.insert(st.queue, 1, { kind = 'remove', id = id, why = 'you took it off' })
                            if p[id] then T.set_pin(cfg, id, false) end
                        end
                    elseif not finished then
                        if imgui.SmallButton('Put on##roe_on' .. id) then st.failed[id] = nil want(obj(id) or { id = id, rep = r[5] }, 'you put it on', true) end
                    end
                end
            end
        end
    end
    imgui.EndChild()
end
function Lst.tick(cfg) if T.dirty then T.dirty = nil Lst.dirty = true end end
T.list_tool = Lst

return T
