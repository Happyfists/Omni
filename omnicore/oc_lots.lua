-------------------------------------------------------------------------------
-- Omni Core: who lotted what (0.19.30)
--   From the treasure pool's packets: 0x0D2 (an item into the pool: its slot and item), 0x0D3 (someone lots or passes:
--   the slot, their name and their lot - 0xFFFF a pass; or the item leaves the pool). The chat lines ("Yoxi's lot for
--   the nightfall cuisses: 35 points.") are read as well, in case a packet was missed.
--   Shown on the party list (the LOT column / badge) and in a small Lots panel under the game's treasure pool window:
--   each item, then everyone's lot, highest first, passes after.
-------------------------------------------------------------------------------

local L = require('oc_look')
local P, F, S, u32 = L.P, L.F, L.S, L.u32
local imgui = vana.imgui
local K = { id = 'lots', name = 'Lots', hidden = true }
local slots = {}  -- pool slot -> { id, name, at, by = { [player] = points or false (passed) } }
local KEEP = 330  -- (an item stays in the pool 5 minutes)

-- 0.19.36: the item's name from the game's own data first (CatsEyeXI's items - Artisan Seal, Twilight Gold - have
-- their own names there; VanaCore's item list gives the old names for those ids: "MMM Robe", "Black Fluid")
local function game_item_name(id)
    local n = nil
    pcall(function ()
        local A = require('oc_ashim')
        local env = A.compat_env and A.compat_env()
        local it = env and env.AshitaCore:GetResourceManager():GetItemById(id)
        local names = it and it.Name
        if type(names) == 'table' then
            for _, k in ipairs({ 3, 1 }) do
                local v = names[k]
                if type(v) == 'string' and v ~= '' and v ~= '.' and not v:find('[\128-\255]') then n = v break end
            end
        end
    end)
    return n
end
local function game_log_name(id)
    local n = nil
    pcall(function ()
        local A = require('oc_ashim')
        local env = A.compat_env and A.compat_env()
        local it = env and env.AshitaCore:GetResourceManager():GetItemById(id)
        local t = it and it.LogNameSingular
        if type(t) == 'table' then
            for _, k in ipairs({ 3, 1 }) do
                local v = t[k]
                if type(v) == 'string' and v ~= '' and not v:find('[\128-\255]') then n = v break end
            end
        end
    end)
    return n
end
local names = {}
local function item_name(id)
    if names[id] then return names[id] end
    local gn = game_item_name(id)
    if gn then names[id] = gn return gn end
    local ok, row = pcall(function () return vana.gamedata.items[id] end)
    local n = ok and type(row) == 'table' and (row.name or row.en)
    return (n and n ~= '') and n or ('item #' .. tostring(id))
end
local function u16(d, o) local a, b = d:byte(o + 1, o + 2) return (a or 0) + (b or 0) * 256 end
local function cstr(d, o, n) return (d:sub(o + 1, o + n):match('^[^%z]*') or '') end
local function key(s) return (s or ''):lower():gsub('^the ', ''):gsub('^an? ', ''):gsub('%.$', ''):gsub('%s+$', '') end

function K.on_packet(id, d)
    if id == 0x00A or id == 0x00B then slots = {} return end
    if id == 0x0D2 and #d >= 0x16 then
        local item, slot = u16(d, 0x10), d:byte(0x14 + 1)
        if item == 0 or item == 0xFFFF or slot == nil then return end
        local s = slots[slot]
        if not s or s.id ~= item then slots[slot] = { id = item, name = item_name(item), at = os.time(), first = os.time(), by = {} } end
    elseif id == 0x0D3 and #d >= 0x36 then
        local slot, drop = d:byte(0x14 + 1), d:byte(0x15 + 1)
        if drop ~= 0 then slots[slot] = nil return end
        local s = slots[slot]
        if not s then s = { id = 0, name = 'item in slot ' .. tostring(slot), at = os.time(), by = {} } slots[slot] = s end
        local who, lot = cstr(d, 0x26, 16), u16(d, 0x12)
        if who ~= '' then s.by[who] = (lot ~= 0xFFFF) and lot or false end
        local hn, hl = cstr(d, 0x16, 16), u16(d, 0x0E)
        if hn ~= '' and hl > 0 and hl ~= 0xFFFF and s.by[hn] == nil then s.by[hn] = hl end
        s.at = os.time()
    end
end

-- the chat lines as a back-up (matched to the pool's item by name)
-- (0.19.38: the chat says an item's long name - "artisan seal: feet" - the pool its short one - "Artisan Seal: Ft." -
-- so each slot also keeps the long name; a chat line for an item not in the pool makes nothing new while the game's
-- pool can be read)
local function same(s, k)
    if key(s.name) == k then return true end
    if s.id and s.id ~= 0 then
        if s.log == nil then s.log = game_log_name(s.id) or false end
        if s.log and key(s.log) == k then return true end
    end
    return false
end
local function by_name(item)
    local k = key(item)
    for _, s in pairs(slots) do if same(s, k) then return s end end
    local okA, A = pcall(require, 'oc_ashim')
    if okA and A.compat_env and A.compat_env() then return { by = {} } end -- (the pool's read from the game: not needed)
    local s = { id = 0, name = item:gsub('^the ', ''), at = os.time(), by = {} }
    slots['c:' .. k] = s
    return s
end
function K.on_text(mode, text)
    if type(text) ~= 'string' then return end
    local who, item, pts = text:match("^([%w_]+)'s lot for the (.-): (%d+) points?%.?$")
    if who then by_name(item).by[who] = tonumber(pts) return end
    who, item = text:match('^([%w_]+) passe[sd] over the (.-)%.?$')
    if who then by_name(item).by[who] = false return end
    local w2, it2 = text:match('^([%w_]+) obtains? (.-)%.?$')
    if w2 and it2 then
        local k = key(it2)
        for sk, s in pairs(slots) do if same(s, k) then slots[sk] = nil end end
        return
    end
    local lost = text:match('^(.-) is lost%.?$')
    if lost then
        local k = key(lost)
        for sk, s in pairs(slots) do if same(s, k) then slots[sk] = nil end end
    end
end

-- 0.19.31: the pool as the game has it (through VanaCore's Ashita layer): each slot's item - so items already in the
-- pool when Omni Core started get their names - and every party member's lot on it (GetMemberTreasureLot: 0 none,
-- 65535 passed), so lots made before a reload show too. Read once a second.
local read_at = -10
local function from_game()
    local t = os.clock()
    if t - read_at < 1 then return end
    read_at = t
    local okA, A = pcall(require, 'oc_ashim')
    local env = okA and A.compat_env and A.compat_env()
    local core = env and env.AshitaCore
    if not core then return end
    pcall(function ()
        local mm = core:GetMemoryManager()
        local inv, party = mm:GetInventory(), mm:GetParty()
        local seen = {}
        for slot = 0, 9 do
            local it = inv:GetTreasurePoolItem(slot)
            local id = it and tonumber(it.ItemId) or 0
            if it and id ~= 0 and id ~= 0xFFFF and (tonumber(it.Use) or 1) ~= 0 then
                seen[slot] = true
                local s = slots[slot]
                if not s or (s.id ~= id and s.id ~= 0) then s = { id = id, name = item_name(id), at = os.time(), first = os.time(), by = {} } slots[slot] = s
                elseif s.id == 0 then s.id, s.name = id, item_name(id) end
                local dt = tonumber(it.DropTime) or 0
                if dt > 1600000000 and dt < 2100000000 then s.drop = dt end
                s.at = os.time()
                for mi = 0, 17 do
                    local okn, nm = pcall(function () return party:GetMemberName(mi) end)
                    if okn and nm and nm ~= '' then
                        local okl, lot = pcall(function () return party:GetMemberTreasureLot(mi, slot) end)
                        lot = okl and tonumber(lot) or 0
                        if lot == 0xFFFF then s.by[nm] = false
                        elseif lot > 0 and lot <= 999 then s.by[nm] = lot end
                    end
                end
            end
        end
        -- (slots the game says are empty: gone)
        for k, _ in pairs(slots) do if type(k) == 'number' and not seen[k] then slots[k] = nil end end
        -- (chat-only entries now matched to a real slot's item: merged)
        for k, s in pairs(slots) do
            if type(k) == 'string' then
                for sk, r in pairs(slots) do
                    if type(sk) == 'number' and same(r, key(s.name)) then
                        for who, v in pairs(s.by) do if r.by[who] == nil then r.by[who] = v end end
                        slots[k] = nil
                        break
                    end
                end
            end
        end
    end)
end

local function tidy()
    pcall(from_game)
    local now = os.time()
    for k, s in pairs(slots) do if now - s.at > KEEP then slots[k] = nil end end
end
local function ranked(s)
    local list = {}
    for who, v in pairs(s.by) do list[#list + 1] = { who = who, v = v } end
    table.sort(list, function (a, b)
        if (a.v and 1 or 0) ~= (b.v and 1 or 0) then return a.v ~= false end
        if a.v and b.v and a.v ~= b.v then return a.v > b.v end
        return a.who < b.who
    end)
    return list
end

-- for a member: { best, top, passed, lines }
function K.for_member(name)
    if not name or name == '' then return nil end
    tidy()
    local out = { lines = {} }
    for _, s in pairs(slots) do
        local v = s.by[name]
        if v ~= nil then
            local r = ranked(s)
            local hn, hv = r[1] and r[1].v and r[1].who, r[1] and r[1].v
            if v then
                local top = hn == name
                out.lines[#out.lines + 1] = s.name .. ':  ' .. v .. (top and '  (highest)' or ('  (' .. tostring(hn) .. ' ' .. tostring(hv) .. ')'))
                if not out.best or v > out.best then out.best, out.top = v, top end
            else
                out.lines[#out.lines + 1] = s.name .. ':  passed'
                out.passed = true
            end
        end
    end
    if #out.lines == 0 then return nil end
    table.sort(out.lines)
    return out
end

-- 0.19.33: Omni Core's own treasure pool (under the game's, top left): each item with its time left, who's highest
-- (crown) and with what, your own lot - and Lot / Pass buttons on the item itself (the same 0x041 / 0x042 the game sends)
local function me_name()
    local ok, p = pcall(vana.game.party)
    local m = ok and p and p.members and p.members[1]
    return m and m.name or nil
end
local function send(kind, slot)
    local id = (kind == 'pass') and 0x042 or 0x041
    return pcall(function (...) return vana.packets.inject(...) end, false, id, string.char(id, 0x04, 0, 0, slot, 0, 0, 0))
end
local pending = {} -- slot -> 'lot' | 'pass' (sent, waiting for the game to say so)

-- 0.19.39: compact - one short row per item (name, the highest lot, time, you / Lot / Pass) - and see-through until
-- the mouse is over it, when it fades in
local look = { a = 0.4 }
function K.draw(cfg)
    if cfg.lots_panel == false then return end
    tidy()
    local items = {}
    for k, s in pairs(slots) do s.slot = (type(k) == 'number') and k or nil items[#items + 1] = s end
    if #items == 0 then return end
    table.sort(items, function (a, b) return (a.slot or 99) < (b.slot or 99) end)
    local me = me_name()
    local rh, fs = S(16), 10   -- (1.1.2: tighter still)
    local w = S(240) -- (1.2.16: room for Auto lot / Auto pass)
    local h = S(4) + #items * rh + S(3)
    local x, y = S((cfg.lots_x or -1) >= 0 and cfg.lots_x or 16), S((cfg.lots_y or -1) >= 0 and cfg.lots_y or 246)
    -- (see-through, fading in while the mouse is over it)
    local mx, my = imgui.GetMousePos()
    local over = (mx and my and mx >= x and mx <= x + w and my >= y and my <= y + h) or not cfg.lots_locked
    local want = over and 1 or (cfg.lots_idle_alpha or 0.4)
    look.a = look.a + (want - look.a) * math.min(1, (L.dt or 0.016) * (over and 10 or 4))
    imgui.SetNextWindowPos({ x, y }, 1)
    imgui.SetNextWindowSize({ w, h }, 1)
    local saved = L.alpha
    L.alpha = (saved or 1) * look.a
    if imgui.Begin('##omnicore_lots', nil, 1 + 2 + 8 + 16 + 32 + 128 + 256 + 65536) then
        local dl = imgui.GetWindowDrawList()
        pcall(function ()
            L.panel(dl, x, y, w, h, S(7), 0.5 * look.a)
            local now = os.time()
            -- (1.1.4: laid out from the right so nothing can overlap - you / Lot Pass, the time, the highest lot - and
            -- the item's name takes what's left; the highest lotter's name is on hover)
            local mxp, myp = imgui.GetMousePos()
            for i, s in ipairs(items) do
                local ry = y + S(3) + (i - 1) * rh
                local cy = ry + rh / 2
                if i > 1 then dl:AddLine({ x + S(6), ry }, { x + w - S(6), ry }, u32(P.line, 0.5), 1) end
                local rx = x + w - S(6)
                -- you
                local mine = me and s.by[me]
                local pd = s.slot and pending[s.slot]
                if pd and os.clock() - pd[2] > 6 then pending[s.slot], pd = nil, nil end
                if mine == nil and pd then mine = pd[1] end
                if mine == 'lot' or mine == 'pass' then
                    local t = '...'
                    rx = rx - L.measure(t, F.text, 9)
                    L.text_mid(dl, rx, cy, t, P.dim, F.text, 9)
                elseif mine ~= nil then
                    local t = mine and tostring(mine) or 'pass'
                    rx = rx - L.measure(t, F.semi, fs)
                    L.text_mid(dl, rx, cy, t, mine and P.text or P.dim, F.semi, fs)
                elseif s.slot then
                    local bw, bh = S(16), S(13)
                    local px_ = rx - bw
                    local lx_ = px_ - S(3) - bw
                    if L.button(dl, '##oc_lot' .. s.slot, lx_, cy - bh / 2, bw, bh, '', P.ok) then
                        if send('lot', s.slot) then pending[s.slot] = { 'lot', os.clock() } end
                    end
                    L.icon(dl, lx_ + bw / 2, cy, 'check', P.ok, 8)
                    if L.button(dl, '##oc_pass' .. s.slot, px_, cy - bh / 2, bw, bh, '', P.danger) then
                        if send('pass', s.slot) then pending[s.slot] = { 'pass', os.clock() } end
                    end
                    L.icon(dl, px_ + bw / 2, cy, 'xmark', P.danger, 8)
                    if mxp >= lx_ and mxp <= px_ + bw and myp >= cy - bh / 2 and myp <= cy + bh / 2 then
                        L.tooltip(mxp < px_ and 'Lot' or 'Pass')
                    end
                    rx = lx_
                end
                rx = rx - S(6)
                -- time left
                local left = 300 - (now - (s.drop or s.first or s.at))
                if left > 0 then
                    local ts = string.format('%d:%02d', math.floor(left / 60), left % 60)
                    rx = rx - L.measure(ts, F.text, 9)
                    L.text_mid(dl, rx, cy, ts, left <= 30 and P.warn or P.dim, F.text, 9)
                    rx = rx - S(6)
                end
                -- the highest lot (crown + number; whose, on hover)
                local r = ranked(s)
                local top = r[1] and r[1].v and r[1] or nil
                if top then
                    local vs = tostring(top.v)
                    local vw = L.measure(vs, F.semi, fs)
                    rx = rx - vw
                    L.text_mid(dl, rx, cy, vs, top.who == me and P.ok or P.gold, F.semi, fs)
                    rx = rx - S(10)
                    L.icon(dl, rx + S(4), cy, 'crown', P.gold, 7)
                    if mxp >= rx and mxp <= rx + vw + S(10) and myp >= ry and myp <= ry + rh then
                        L.tooltip(top.who .. ' ' .. top.v .. (top.who == me and '  (you)' or ''))
                    end
                    rx = rx - S(5)
                end
                -- 1.2.16: Auto lot / Auto pass, always there at the left of each item: saved in Happy Loot's list and
                -- Lootwhore's profile; lit when it's on a list, click again to take it off
                local HL = package.loaded['oc_loot']
                local listed = HL and HL.listed and HL.listed(s.id, s.name) or nil
                local nx = x + S(6)
                if HL and HL.remember then
                    local bw2, bh2 = S(18), S(13)
                    for k, act in ipairs({ 'lot', 'pass' }) do
                        local bx2 = x + S(4) + (k - 1) * (bw2 + S(2))
                        local col = act == 'lot' and P.ok or P.danger
                        local on = listed == act
                        if on then dl:AddRectFilled({ bx2, cy - bh2 / 2 }, { bx2 + bw2, cy + bh2 / 2 }, L.u32(col, 0.35), S(3)) end
                        if L.button(dl, '##oc_auto' .. act .. i, bx2, cy - bh2 / 2, bw2, bh2, '', col) then
                            if on then HL.forget(s.id, s.name) else HL.remember(s.id, s.name, act) end
                        end
                        L.text_center(dl, bx2, cy, bw2, act == 'lot' and 'AL' or 'AP', on and '#FFFFFF' or col, F.semi, 8)
                        if mxp >= bx2 and mxp <= bx2 + bw2 and myp >= cy - bh2 / 2 and myp <= cy + bh2 / 2 then
                            L.tooltip(on and ('Auto ' .. act .. ' is on for ' .. (s.name or 'this') .. ' - click to take it off')
                                or ('Auto ' .. act .. ': always ' .. act .. ' ' .. (s.name or 'this') .. '\n(Happy Loot\'s list and Lootwhore\'s profile)'))
                        end
                    end
                    nx = x + S(4) + (bw2 + S(2)) * 2 + S(3)
                end
                -- the item: what room is left
                local nm = s.name
                local room = rx - nx
                if L.measure(nm, F.semi, fs) > room then
                    while #nm > 3 and L.measure(nm .. '.', F.semi, fs) > room do nm = nm:sub(1, -2) end
                    nm = nm .. '.'
                end
                L.text_mid(dl, nx, cy, nm, listed == 'lot' and P.ok or (listed == 'pass' and P.danger or P.gold2), F.semi, fs)
                if s.slot and pending[s.slot] and me and s.by[me] ~= nil then pending[s.slot] = nil end
            end
        end)
        if L.mover(dl, 'lots', x, y, w, h, cfg, 'lots_x', 'lots_y', 'lots_locked') then K.moved = true end
    end
    imgui.End()
    L.alpha = saved
end

return K
