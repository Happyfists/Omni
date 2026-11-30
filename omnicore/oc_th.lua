-------------------------------------------------------------------------------
-- Omni Core tool: Treasure Hunter (ported from omni's omni_th.lua; idea from easyTH by Arielfy, omni's own code)
--   Watches your party's action packets (0x028): "Additional effect: Treasure Hunter effectiveness against <mob>
--   increases to N" (603) and abilities that raise it (608). Remembers each monster's TH, can say it in party chat
--   ("Happyfists lands TH5 on Ogre Beetle"), moves defeated monsters (0x029, message 6 / 20) to a short history.
--   The game's own chat line is a back-up. A zone (0x00A) clears the list.
-------------------------------------------------------------------------------

local L = require('oc_look')
local A = require('oc_action')
local imgui = vana.imgui
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local T = { id = 'th', name = 'Treasure Hunter', icon = 'gem' }
local mobs = {}     -- server id -> { name, level, by, at, first, base, last_hit }
local history = {}  -- newest first
local pending = {}  -- announcements due shortly
local cfgref = {}
T.mobs = mobs

local function now() return L.t end

local function raise(id, name, lvl, who, actor)
    local m = mobs[id]
    if m == nil then m = { name = name or 'Monster', level = 0, first = os.time() } mobs[id] = m end
    if name and (m.name == nil or m.name == 'Monster') then m.name = name end
    if lvl <= (m.level or 0) then return end
    who = who or m.last_hit or 'someone'
    m.level, m.by, m.at = lvl, who, os.time()
    pending[#pending + 1] = { id = id, lvl = lvl, who = who, actor = actor, due = now() + 0.4 }
end

local function announce(p)
    local m = mobs[p.id]
    local name = (m and m.name) or 'Monster'
    if name == 'Monster' then name = A.name_of(p.id) or 'the monster' end
    local line = string.format('%s lands TH%d on %s', p.who, p.lvl, name)
    local mode = cfgref.th_announce or 'anyone'
    local r = A.party(now())
    local mine = (p.actor and p.actor == r.me) or (p.who and p.who == r.me_name)
    if mode == 'anyone' or (mode == 'mine' and mine) then
        pcall(vana.chat.run, '/p ' .. line)
    else
        pcall(vana.chat.write, '[Omni Core] ' .. line, 207)
    end
end

function T.tick(cfg)
    cfgref = cfg
    if #pending == 0 then return end
    local i = 1
    while i <= #pending do
        if now() >= pending[i].due then pcall(announce, table.remove(pending, i)) else i = i + 1 end
    end
end

local function on_action(data)
    local act = A.parse(data)
    local r = A.party(now())
    local who = r.list[act.actor_id]
    if who == nil then return end -- (not your party / alliance)
    for _, t in ipairs(act.targets) do
        for _, a in ipairs(t.actions) do
            if a.add and a.add.message == 603 then raise(t.id, A.name_of(t.id), a.add.param or 0, who.name, act.actor_id) end
            if a.message == 608 then raise(t.id, A.name_of(t.id), a.param or 0, who.name, act.actor_id) end
        end
        if act.category == 1 or act.category == 3 then
            if mobs[t.id] == nil then mobs[t.id] = { name = A.name_of(t.id) or 'Monster', level = 0, first = os.time() } end
            if who.main == 6 or who.sub == 6 then mobs[t.id].base = true end -- (a thief has hit it)
        end
        if mobs[t.id] then mobs[t.id].last_hit = who.name end
    end
end

local function on_message(data)
    if #data < 0x1C then return end
    local function u32_(o) local a, b, c, d = data:byte(o + 1, o + 4) return a + b * 256 + c * 65536 + d * 16777216 end
    local function u16(o) local a, b = data:byte(o + 1, o + 2) return a + b * 256 end
    local target = u32_(0x08)
    local msg = u16(0x18) % 0x8000
    if (msg == 6 or msg == 20) and mobs[target] then
        local m = mobs[target]
        if (m.level or 0) > 0 then
            table.insert(history, 1, { name = m.name, level = m.level, by = m.by, at = os.time() })
            while #history > 12 do table.remove(history) end
        end
        mobs[target] = nil
    end
end

function T.on_packet(id, data)
    if id == 0x028 then pcall(on_action, data)
    elseif id == 0x029 then pcall(on_message, data)
    elseif id == 0x00A then for k in pairs(mobs) do mobs[k] = nil end end
end

-- back-up: the game's own chat line
function T.on_text(mode, text)
    local name, lvl = text:match('Treasure Hunter effectiveness against (.-) increases to (%d+)')
    if name == nil then return end
    name = name:gsub('^[Tt]he ', '')
    lvl = tonumber(lvl)
    for id, m in pairs(mobs) do if m.name == name then raise(id, name, lvl) return end end
    for _, m in pairs(mobs) do if m.name == 'Monster' and (m.level or 0) == lvl then m.name = name return end end
    raise('name:' .. name, name, lvl)
end

-- for other parts (the target window, a bar): 'TH3' / 'TH Base' / 'TH -' and whether it's procced
function T.label_for(id)
    local m = mobs[id]
    if m == nil then return nil end
    if (m.level or 0) > 0 then return 'TH' .. m.level, true end
    if m.base then return 'TH Base', false end
    return 'TH -', false
end

local function ago(t)
    local s = os.time() - (t or os.time())
    if s < 60 then return s .. 's ago' end
    if s < 3600 then return math.floor(s / 60) .. 'm ago' end
    return math.floor(s / 3600) .. 'h ago'
end

local function badge(dl, x, cy, level, base)
    local txt = (level and level > 0) and ('TH' .. level) or (base and 'Base' or 'TH -')
    local good = (level or 0) >= 2
    local w = L.measure(txt, F.semi, 12) + S(12)
    local h = S(18)
    if good then dl:AddRectFilled({ x - S(2), cy - h / 2 - S(2) }, { x + w + S(2), cy + h / 2 + S(2) }, u32(P.ok, 0.10 + 0.08 * math.sin(L.t * 3)), S(5)) end
    dl:AddRectFilled({ x, cy - h / 2 }, { x + w, cy + h / 2 }, u32(good and L.mix(P.glass2, P.ok, 0.25) or P.glass2, 0.95), S(4))
    dl:AddRect({ x, cy - h / 2 }, { x + w, cy + h / 2 }, u32(good and P.ok or P.gold, good and 0.8 or 0.4), S(4), 240, 1)
    L.text_center(dl, x, cy, w, txt, good and P.ok or P.text2, F.semi, 12)
end

local function row(dl, x, y, w, name, level, by, at, base, faded)
    local h = S(24)
    local right = by and (by .. '  ' .. ago(at)) or ''
    local rw = L.measure(right, F.text, 11)
    local bx = x + w - rw - S(70)
    local nm = name or 'Monster'
    while #nm > 3 and L.measure(nm, F.text, 13) > bx - x - S(8) do nm = nm:sub(1, -2) end
    L.text_mid(dl, x, y + h / 2, nm, faded and P.dim or P.text, F.text, 13)
    badge(dl, bx, y + h / 2, level, base)
    L.text_mid(dl, x + w - rw, y + h / 2, right, P.faint, F.text, 11)
    return h
end

local function heading(dl, x, y, w, text, right)
    L.text(dl, x, y + S(2), text:upper(), P.accent, F.semi, 11)
    if right then L.text(dl, x + w - L.measure(right, F.text, 11), y + S(2), right, P.dim, F.text, 11) end
    dl:AddRectFilled({ x, y + S(18) }, { x + w, y + S(19) }, u32(P.line, 1))
    return S(24)
end

function T.draw(dl, x, y, w, h, cfg)
    cfgref = cfg
    local yy = y
    -- your target
    yy = yy + heading(dl, x, yy, w, 'Target')
    local tn, tm = nil, nil
    pcall(function ()
        local t = vana.game.target()
        if t and t.index and t.index ~= 0 then
            local e = vana.game.entity(t.index)
            if e and e.name and e.name ~= '' then tn, tm = e.name, mobs[e.id] end
        end
    end)
    if tn then
        yy = yy + row(dl, x, yy, w, tn, tm and tm.level, tm and tm.by, tm and tm.at, tm and tm.base, false)
    else
        L.text_mid(dl, x, yy + S(12), 'No target.', P.faint, F.text, 13) yy = yy + S(24)
    end
    yy = yy + S(8)
    -- fighting (most TH first)
    local list = {}
    for _, m in pairs(mobs) do list[#list + 1] = m end
    table.sort(list, function (a, b) return (a.level or 0) > (b.level or 0) end)
    yy = yy + heading(dl, x, yy, w, 'Fighting', tostring(#list))
    for i, m in ipairs(list) do if i <= 6 then yy = yy + row(dl, x, yy, w, m.name, m.level, m.by, m.at, m.base, false) end end
    if #list == 0 then L.text_mid(dl, x, yy + S(12), 'Nothing yet.', P.faint, F.text, 13) yy = yy + S(24) end
    yy = yy + S(8)
    yy = yy + heading(dl, x, yy, w, 'Defeated', 'final TH')
    for i, m in ipairs(history) do if i <= 5 then yy = yy + row(dl, x, yy, w, m.name, m.level, m.by, m.at, nil, true) end end
    if #history == 0 then L.text_mid(dl, x, yy + S(12), 'None yet.', P.faint, F.text, 13) yy = yy + S(24) end
    -- announcing, at the bottom
    local by_ = y + h - S(30)
    local mode = cfg.th_announce or 'anyone'
    local half = (w - S(100)) / 2
    local v, c = L.switch_row(dl, '##oc_th_ann', x, by_, half - S(8), 'Say it in party chat', mode ~= 'off')
    if c then
        if v then cfg.th_announce = cfg.th_announce_was or 'anyone' else cfg.th_announce_was = mode cfg.th_announce = 'off' end
        T.dirty = true
    end
    if mode ~= 'off' then
        local v2, c2 = L.switch_row(dl, '##oc_th_mine', x + half + S(8), by_, half - S(8), 'Only mine', mode == 'mine')
        if c2 then cfg.th_announce = v2 and 'mine' or 'anyone' T.dirty = true end
    end
    if L.button(dl, '##oc_th_clear', x + w - S(84), by_, S(84), S(24), 'Clear', P.accent) then
        for k in pairs(mobs) do mobs[k] = nil end
        for k in pairs(history) do history[k] = nil end
    end
end

return T
