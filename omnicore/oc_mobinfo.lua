-------------------------------------------------------------------------------
-- Omni Core: Mob info - a strip under the game's Target window (ported from omni's omni_mobinfo.lua)
--     Lv 63-65  WAR  NM   Aggro: Sound Low HP   Links   Weak: Fire Light   Resists: Water   Immune: Sleep   TH3   ID 02D
--   The facts come from the mobdb addon's database (Thorny's mobdb: its data\<zone>.lua files), read straight from its
--   folder (addons\ashita\mobdb\data) - mobdb needn't be loaded. Hover: drops, spells, the full id. Treasure Hunter's
--   level from oc_th when it's known. /oc mobinfo turns it off / on.
-------------------------------------------------------------------------------

local L = require('oc_look')
local imgui = vana.imgui
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local T = { id = 'mobinfo', name = 'Mob info', icon = 'circle-info', hidden = true }
local TH = nil
function T.attach_th(th) TH = th end

local cache = { zone = -1, names = {}, indices = {}, found = false, dir = nil }
local function data_dir()
    if cache.dir ~= nil then return cache.dir end
    local base = (addon and addon.path or '.')
    for _, d in ipairs({ '\\..\\..\\ashita\\mobdb\\data\\', '\\..\\..\\mobdb\\data\\' }) do
        local f = io.open(base .. d .. '1.lua', 'r')
        if f then f:close() cache.dir = base .. d return cache.dir end
    end
    cache.dir = false
    return false
end
local function load_zone(zone)
    if zone == cache.zone then return end
    cache.zone, cache.names, cache.indices, cache.found = zone, {}, {}, false
    local dir = data_dir()
    if not dir or not zone or zone == 0 then return end
    local fn = loadfile(('%s%d.lua'):format(dir, zone))
    if fn == nil then return end
    local ok, t = pcall(fn)
    if ok and type(t) == 'table' then cache.names, cache.indices, cache.found = t.Names or {}, t.Indices or {}, true end
end
local function zone_now() local ok, _, z = pcall(vana.game.self) return (ok and tonumber(z)) or 0 end

local band = (bit and bit.band) or function (a, b)
    local r, m = 0, 1
    while a > 0 and b > 0 do
        if a % 2 == 1 and b % 2 == 1 then r = r + m end
        a, b, m = math.floor(a / 2), math.floor(b / 2), m * 2
    end
    return r
end

local IMMUNE = { { 0x01, 'Sleep' }, { 0x02, 'Gravity' }, { 0x04, 'Bind' }, { 0x08, 'Stun' }, { 0x10, 'Silence' },
    { 0x20, 'Paralyze' }, { 0x40, 'Blind' }, { 0x80, 'Slow' }, { 0x100, 'Poison' }, { 0x200, 'Elegy' },
    { 0x400, 'Requiem' }, { 0x800, 'Lullaby' }, { 0x1000, 'Dark Sleep' }, { 0x2000, 'Petrify' } }
local ELEM = { 'Fire', 'Ice', 'Wind', 'Earth', 'Lightning', 'Water', 'Light', 'Dark' }
local PHYS = { 'Slashing', 'Piercing', 'H2H', 'Impact' }
local ELEM_COL = { Fire = '#FF735A', Ice = '#8CD9FF', Wind = '#73F28C', Earth = '#D9B366', Lightning = '#D98CFF',
    Water = '#6699FF', Light = '#FFFFD9', Dark = '#A68CCC' }

-- the pieces of the strip: { text, colour }
local function pieces(r, th_label)
    local out = {}
    local function put(t, c) out[#out + 1] = { t, c } end
    put((r.MinLevel == r.MaxLevel) and ('Lv ' .. tostring(r.MinLevel)) or ('Lv %d-%d'):format(r.MinLevel or 0, r.MaxLevel or 0), P.text)
    if r.Job and r.Job > 0 and L.JOBS[r.Job] then put(L.JOBS[r.Job], P.dim) end
    if r.Notorious then put('NM', P.gold2) end
    if r.Aggro then
        local how = {}
        for _, k in ipairs({ 'Sight', 'Sound', 'Scent', 'Magic', 'JA', 'Blood' }) do if r[k] then how[#how + 1] = (k == 'Blood') and 'Low HP' or k end end
        if r.TrueSight then how[#how + 1] = 'True Sight' end
        put('Aggro' .. (#how > 0 and (': ' .. table.concat(how, ' ')) or ''), P.danger)
    else
        put('Passive', P.ok)
    end
    if r.Link then put('Links', P.warn) end
    local m = r.Modifiers or {}
    local weak, res = {}, {}
    local sum, n = 0, 0
    for _, k in ipairs(ELEM) do if m[k] then sum, n = sum + m[k], n + 1 end end
    local avg = n > 0 and sum / n or 1
    for _, k in ipairs(ELEM) do
        local v = m[k]
        if v and v > avg * 1.08 and v > 1.0 then weak[#weak + 1] = k
        elseif v and v < avg * 0.80 and v < 1.0 then res[#res + 1] = k end
    end
    local p1, same = m.Slashing, true
    for _, k in ipairs(PHYS) do if m[k] ~= p1 then same = false end end
    if same and p1 then
        if p1 > 1.05 then weak[#weak + 1] = 'Physical' elseif p1 <= 0.55 then res[#res + 1] = 'Physical' end
    else
        for _, k in ipairs(PHYS) do
            local v = m[k]
            if v and v > 1.05 then weak[#weak + 1] = k elseif v and v <= 0.55 then res[#res + 1] = k end
        end
    end
    if #weak > 0 then put('Weak:', P.dim) for _, k in ipairs(weak) do put(k, ELEM_COL[k] or P.text) end end
    if #res > 0 then put('Resists:', P.dim) for _, k in ipairs(res) do put(k, ELEM_COL[k] or P.text) end end
    if r.Immunities and r.Immunities > 0 then
        local im = {}
        for _, f in ipairs(IMMUNE) do if band(r.Immunities, f[1]) ~= 0 then im[#im + 1] = f[2] end end
        put('Immune: ' .. table.concat(im, ' '), '#D9A6FF')
    end
    if r.Respawn and r.Respawn > 0 then put(('Respawn %d:%02d'):format(math.floor(r.Respawn / 60), r.Respawn % 60), P.dim) end
    if th_label then put(th_label, P.ok) end
    return out
end

-- for the row under the main bar (oc_strip): what to show about a target entity
--   returns pieces { {text, colour}, ... }, the id text, and the hover lines; nil if there's nothing to say
function T.info(e, index)
    if not e or not e.is_monster then return nil end
    load_zone(zone_now())
    local rec = cache.indices[index] or cache.names[e.name or '']
    local th_label = TH and TH.label_for and TH.label_for(e.id) or nil
    local id = e.id or 0
    local id_txt = id ~= 0 and ('ID %03X (%d)'):format(id % 0x1000, id) or nil
    if not rec then
        return { { 'No mobdb entry', P.dim } }, id_txt, { e.name or '', id ~= 0 and ('ID %d  (0x%X)   index %d'):format(id, id, index) or '' }
    end
    local list = pieces(rec, nil)
    local lines = { rec.Name or e.name or '' }
    local dn = {}
    for _, did in ipairs(rec.Drops or {}) do
        local ok, row = pcall(function () return vana.gamedata.items[did] end)
        if ok and row and row.name then dn[#dn + 1] = row.name end
    end
    lines[#lines + 1] = 'Drops: ' .. (#dn > 0 and table.concat(dn, ', ') or 'none listed')
    if rec.Spells and #rec.Spells > 0 then lines[#lines + 1] = ('Casts %d spells'):format(#rec.Spells) end
    if id ~= 0 then lines[#lines + 1] = ('ID %d  (0x%X)   index %d'):format(id, id, index) end
    lines[#lines + 1] = '(from the mobdb database)'
    return list, id_txt, lines
end

-- each frame: the strip under the target window (if the target is a monster mobdb knows) - only when the row under
-- the main bar is off (that row shows it under its target bar)
function T.overlay(cfg)
    if cfg.mobinfo == false then return end
    if cfg.show_strip ~= false then return end
    local okr, l, t, r_, b = pcall(vana.gameui.rect, 'target_window')
    if not okr or not l or not b then return end
    local okt, tg = pcall(vana.game.target)
    if not okt or not tg or not tg.index or tg.index == 0 then return end
    local oke, e = pcall(vana.game.entity, tg.index)
    if not oke or not e or not e.is_monster then return end
    load_zone(zone_now())
    local rec = cache.indices[tg.index] or cache.names[e.name or '']
    local th_label = TH and TH.label_for and TH.label_for(e.id) or nil
    if not rec and not th_label then return end
    local list = rec and pieces(rec, th_label) or { { th_label, P.ok } }
    local id = e.id or 0
    local id_txt = id ~= 0 and ('ID %03X'):format(id % 0x1000) or nil
    local sw = vana.ui.screen()
    local w = math.max(r_ - l, S(300))
    local h = S(20)
    local x, y = math.max(0, math.min(sw - w, l + (r_ - l - w) / 2)), b + S(2)
    imgui.SetNextWindowPos({ x, y }, 1)
    imgui.SetNextWindowSize({ w, h }, 1)
    if imgui.Begin('##omnicore_mobinfo', nil, 1 + 2 + 8 + 16 + 32 + 128 + 256 + 4096 + 65536) then
        local dl = imgui.GetWindowDrawList()
        dl:AddRectFilled({ x, y }, { x + w, y + h }, u32(P.glass, 0.82), S(5))
        dl:AddRect({ x, y }, { x + w, y + h }, u32(P.line, 1), S(5), 240, 1)
        local px = x + S(8)
        local limit = x + w - S(8) - (id_txt and (L.measure(id_txt, F.text, 11) + S(10)) or 0)
        local hidden = {}
        for _, pc in ipairs(list) do
            local tw = L.measure(pc[1], F.text, 11)
            if px + tw > limit then hidden[#hidden + 1] = pc[1]
            else
                L.text_mid(dl, px, y + h / 2, pc[1], pc[2], F.text, 11)
                px = px + tw + S(7)
            end
        end
        if id_txt then L.text_mid(dl, x + w - S(8) - L.measure(id_txt, F.text, 11), y + h / 2, id_txt, P.faint, F.text, 11) end
        if imgui.IsWindowHovered() and rec then
            local lines = { rec.Name or e.name or '' }
            if #hidden > 0 then lines[#lines + 1] = 'Not shown (no room): ' .. table.concat(hidden, ' ') end
            local dn = {}
            for _, did in ipairs(rec.Drops or {}) do
                local ok, row = pcall(function () return vana.gamedata.items[did] end)
                if ok and row and row.name then dn[#dn + 1] = row.name end
            end
            lines[#lines + 1] = 'Drops: ' .. (#dn > 0 and table.concat(dn, ', ') or 'none listed')
            if rec.Spells and #rec.Spells > 0 then lines[#lines + 1] = ('Casts %d spells'):format(#rec.Spells) end
            if id ~= 0 then lines[#lines + 1] = ('ID %d  (0x%X)   index %d'):format(id, id, tg.index) end
            lines[#lines + 1] = '(from the mobdb database)'
            L.tooltip(table.concat(lines, '\n'))
        end
    end
    imgui.End()
end

T.commands = { mobinfo = function () end } -- (toggled in omnicore.lua, needs cfg)

return T
