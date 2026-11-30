-------------------------------------------------------------------------------
-- Omni Core tool: Sparks.
-- Omni Core's own code (MIT, see LICENSE); for 1.1.0 its shop list moved to Omni Core's own data file
-- (oc_sparks_shop.lua: item id, cost, menu page and place - facts of the game's shop; names from the game's data).
--   Search the Sparks of Eminence shop, then buy one, a set amount, or as many as you can afford / carry: it talks to
--   the sparks NPC you stand next to, picks the item in the shop menu itself (the menu never opens on screen), buys
--   one every ~1.6 s, then closes the menu (the game's own menu packets). Acheron Shield loop: buy as many as fit,
--   /sellit them (Sell It), again, until the sparks run out. (The idea, and the shop facts, came first from the
--   'Sparks' addon by Brax, Sammeh, Towbes and Winter Solstice.)
-------------------------------------------------------------------------------

local L = require('oc_look')
local imgui = vana.imgui
local P, S = L.P, L.S

local T = { id = 'sparks', name = 'Sparks', icon = 'star', widgets = true }
local W, Sell
function T.attach(w, sell) W, Sell = w, sell end

local NPCS = {
    [230] = { npc = 'Rolandienne', menu = 995, town = "Southern San d'Oria" },
    [235] = { npc = 'Isakoth', menu = 26, town = 'Bastok Markets' },
    [241] = { npc = 'Fhelm Jobeizat', menu = 850, town = 'Windurst Woods' },
    [256] = { npc = 'Eternal Flame', menu = 5081, town = 'Western Adoulin' },
}
local GAP = 1.6

local ITEMS, ACHERON = {}, nil
-- an item's name: the game's own data first (CatsEyeXI's own items have their names there), else VanaCore's list
local function item_name(id)
    local n = nil
    pcall(function ()
        local A = require('oc_ashim')
        local env = A.compat_env and A.compat_env()
        local it = env and env.AshitaCore:GetResourceManager():GetItemById(id)
        local t = it and it.Name
        if type(t) == 'table' then
            for _, k in ipairs({ 3, 1 }) do
                local v = t[k]
                if type(v) == 'string' and v ~= '' and v ~= '.' and not v:find('[\128-\255]') then n = v break end
            end
        end
    end)
    if not n then
        local ok, row = pcall(function () return vana.gamedata.items[id] end)
        n = ok and type(row) == 'table' and (row.name or row.en) or nil
    end
    return n or ('item #' .. id)
end
local ACHERON_ID = 12385
local function load_items()
    if #ITEMS > 0 then return end
    local fn = loadfile((addon and addon.path or '.') .. '\\oc_sparks_shop.lua')
    if not fn then return end
    local ok, rows = pcall(fn)
    if not ok or type(rows) ~= 'table' then return end
    for _, r in ipairs(rows) do
        ITEMS[#ITEMS + 1] = { id = r[1], name = item_name(r[1]), cost = r[2], option = r[3], index = r[4] }
    end
    table.sort(ITEMS, function (a, b) return a.name:lower() < b.name:lower() end)
    for _, it in ipairs(ITEMS) do if it.id == ACHERON_ID then ACHERON = it end end
end

-- little-endian bytes
local function u8(v) return string.char(v % 256) end
local function u16(v) v = math.floor(v) % 65536 return string.char(v % 256, math.floor(v / 256)) end
local function u32(v) v = math.floor(v) % 4294967296 return string.char(v % 256, math.floor(v / 256) % 256, math.floor(v / 65536) % 256, math.floor(v / 16777216)) end
local function rd32(d, o) local a, b, c, e = d:byte(o, o + 3) return (a or 0) + (b or 0) * 256 + (c or 0) * 65536 + (e or 0) * 16777216 end
local function send(id, bytes) return pcall(function (...) return vana.packets.inject(...) end, false, id, bytes) end

local st = { balance = nil, balance_at = -100, asked = -100, job = nil, loop = nil, failed = false, status = nil, col = nil }
local search, buy_n = { '' }, { 1 }
local selected = nil

local function say(text, col)
    st.status, st.col = text, col or P.gold2
    if W then W.note('Sparks: ' .. text) end
end
local function ask_balance() st.asked = L.t send(0x10F, string.char(0, 0, 0, 0)) end

local function bag()
    local ok, c = pcall(vana.game.container, 0)
    return ok and c or nil
end
local function free_slots()
    local c = bag()
    if not c then return 0 end
    local max, used = (c.capacity or 81) - 1, 0
    for i = 1, max do local it = c[i] if it and it.id and it.id ~= 0 and it.id ~= 65535 then used = used + 1 end end
    return max - used
end
local function held(id)
    local c, n = bag(), 0
    if not c then return 0 end
    for i = 1, (c.capacity or 81) - 1 do local it = c[i] if it and it.id == id then n = n + (it.count or 1) end end
    return n
end
local function zone_now() local ok, _, z = pcall(vana.game.self) return (ok and tonumber(z)) or 0 end
local function find_npc()
    local zone = zone_now()
    local where = NPCS[zone]
    if not where then return nil, 'You are not in a town with a sparks NPC.' end
    local me = nil
    local found = nil
    for i = 0, 2303 do
        local ok, e = pcall(vana.game.entity, i)
        if ok and e then
            if e.is_self then me = e.index or i end
            if e.name == where.npc and not found then found = e end
        end
    end
    if not found then return nil, where.npc .. ' is not in range.' end
    local d = math.sqrt(found.distance or 0)
    if d > 6 then return nil, string.format('Stand next to %s first (you are %.1f away).', where.npc, d) end
    return { id = found.id, index = found.index, zone = zone, menu = where.menu, name = where.npc, me = me or 0 }
end

local function menu_packet(npc, option, index, auto)
    return u8(0x5B) .. u8(0x05) .. u8(0) .. u8(0) .. u32(npc.id) .. u16(option) .. u16(index) .. u16(npc.index)
        .. u8(auto) .. u8(0) .. u16(npc.zone) .. u16(npc.menu)
end
local function finish(text, col)
    local job = st.job
    if job and job.in_menu then
        send(0x05B, menu_packet(job.npc, 0, 16384, 0))
        send(0x016, u8(0x16) .. u8(0x02) .. u8(0) .. u8(0) .. u16(job.npc.me) .. u16(0))
    end
    st.job = nil
    st.failed = (col == P.danger)
    say(text, col)
    ask_balance()
end
local function start(item, count)
    if st.job then say('Already buying - wait or press Stop.', P.danger) return end
    if count < 1 then say('Nothing to buy.', P.danger) return end
    local npc, why = find_npc()
    if not npc then say(why, P.danger) return end
    st.job = { item = item, total = count, left = count, npc = npc, in_menu = false, next_at = 0, started = L.t }
    say(string.format('Buying %d x %s from %s...', count, item.name, npc.name), P.warn)
    send(0x01A, u8(0x1A) .. u8(0x07) .. u8(0) .. u8(0) .. u32(npc.id) .. u16(npc.index) .. u16(0) .. u16(0) .. u16(0)
        .. string.rep('\0', 12))
end

-- true = the packet is kept from the game (the shop menu stays off screen)
function T.on_packet(id, d)
    if id == 0x113 and #d >= 0x78 then st.balance, st.balance_at = rd32(d, 0x74 + 1), L.t return false end
    if id == 0x110 and #d >= 8 then st.balance, st.balance_at = rd32(d, 0x04 + 1), L.t return false end
    if (id == 0x032 or id == 0x034) and st.job and not st.job.in_menu then
        st.job.in_menu = true
        st.job.next_at = L.t + 0.5
        return true
    end
    return false
end

local function loop_end(text, col) st.loop = nil say(text, col) end
local function loop_tick()
    local lp = st.loop
    if not lp or L.t < (lp.wait_until or 0) then return end
    if lp.phase == 'check' then
        if st.balance_at < lp.asked then
            if L.t - lp.asked > 6 then return loop_end('Could not read your sparks - stopped.', P.danger) end
            lp.wait_until = L.t + 0.3
            return
        end
        local slots = free_slots()
        local afford = math.floor((st.balance or 0) / ACHERON.cost)
        if afford < 1 then
            if held(ACHERON.id) > 0 then lp.phase, lp.last, lp.sell_started = 'selling', true, false return end
            return loop_end(('Done - out of sparks after %d round%s (%d sold).'):format(lp.rounds, lp.rounds == 1 and '' or 's', lp.sold), P.ok)
        end
        if slots < 1 then
            if held(ACHERON.id) > 0 then lp.phase, lp.sell_started = 'selling', false return end
            return loop_end('Your bag is full of other things - make some room and try again.', P.danger)
        end
        lp.rounds = lp.rounds + 1
        lp.before = held(ACHERON.id)
        lp.phase = 'buying'
        start(ACHERON, math.min(afford, slots))
        if not st.job then return loop_end('Could not start buying - stopped.', P.danger) end
    elseif lp.phase == 'buying' then
        if st.job then return end
        if st.failed then return loop_end('Buying stopped - see the message above.', P.danger) end
        if held(ACHERON.id) - (lp.before or 0) <= 0 then lp.last = true end
        lp.phase, lp.wait_until, lp.sell_started = 'selling', L.t + 1.5, false
    elseif lp.phase == 'selling' then
        if not lp.sell_started then
            lp.sell_started = true
            lp.sell_count = held(ACHERON.id)
            if lp.sell_count > 0 and Sell then Sell.sell_names({ 'Acheron Shield' }, 'Acheron Shields') end
            lp.wait_until = L.t + 0.5
            return
        end
        if Sell and Sell.busy() then return end
        lp.sold = lp.sold + math.max(0, (lp.sell_count or 0) - held(ACHERON.id))
        if lp.last then
            return loop_end(('Done - sold %d Acheron Shield%s in %d round%s.'):format(lp.sold, lp.sold == 1 and '' or 's', lp.rounds, lp.rounds == 1 and '' or 's'), P.ok)
        end
        lp.phase, lp.sell_started = 'check', false
        ask_balance()
        lp.asked = L.t
        lp.wait_until = L.t + 0.5
    end
end
local function loop_start()
    load_items()
    if not ACHERON then return say('Acheron Shield is not in the sparks list.', P.danger) end
    if st.job or st.loop or (Sell and Sell.busy()) then return say('Busy - wait for the current buy or sell to finish.', P.danger) end
    local npc, why = find_npc()
    if not npc then return say(why, P.danger) end
    st.loop = { phase = 'check', asked = L.t, rounds = 0, sold = 0, sell_started = false }
    ask_balance()
    st.loop.asked = L.t
    say('Acheron Shields: buying and selling until your sparks run out...', P.warn)
end

function T.tick()
    pcall(loop_tick)
    local job = st.job
    if not job then return end
    if not job.in_menu then
        if L.t - job.started > 8 then finish('The NPC did not answer. Nothing was bought.', P.danger) end
        return
    end
    if L.t < job.next_at then return end
    if job.left <= 0 then finish(('Done - bought %d x %s.'):format(job.total, job.item.name), P.ok) return end
    send(0x05B, menu_packet(job.npc, job.item.option, job.item.index, 1))
    job.left = job.left - 1
    job.next_at = L.t + GAP + math.random() * 0.5
end

local function commas(n)
    local s = tostring(math.floor(n)):reverse():gsub('(%d%d%d)', '%1,'):reverse()
    return (s:gsub('^,', ''))
end
local function C(hex) return L.rgba(hex) end

function T.widgets(cfg, w, h)
    load_items()
    if L.t - st.asked > 30 then ask_balance() end
    local slots = free_slots()
    imgui.TextColored(C(P.dim), 'Sparks:')
    imgui.SameLine(0, S(6))
    imgui.TextColored(C(P.gold2), st.balance and commas(st.balance) or '...')
    imgui.SameLine(0, S(20))
    imgui.TextColored(C(P.dim), 'Free bag slots:')
    imgui.SameLine(0, S(6))
    imgui.TextColored(C(slots > 0 and P.text or P.danger), tostring(slots))
    imgui.SameLine(0, S(20))
    if imgui.SmallButton('Refresh##ocsp_ref') then ask_balance() end
    local where = NPCS[zone_now()]
    imgui.TextColored(C(P.dim), where and ('Sparks NPC here: ' .. where.npc .. ' - stand next to them to buy.') or
        "Buy at Rolandienne (S. San d'Oria), Isakoth (Bastok Markets), Fhelm Jobeizat (Windurst Woods), Eternal Flame (W. Adoulin).")
    imgui.Spacing()
    if st.job or st.loop then
        if st.job then imgui.TextColored(C(P.warn), ('Buying %s: %d of %d'):format(st.job.item.name, st.job.total - st.job.left, st.job.total)) imgui.SameLine(0, S(12)) end
        if imgui.Button('Stop##ocsp_stop') then
            st.loop = nil
            if st.job then finish('Stopped.', P.warn) end
        end
    elseif ACHERON then
        if imgui.Button('Acheron Shield: buy + sell till out of sparks##ocsp_ach') then loop_start() end
        if imgui.IsItemHovered() then imgui.SetTooltip('Buys as many Acheron Shields as you can carry, sells them with /sellit, and again\nuntil your sparks run out (2,755 sparks each). Stand next to the sparks NPC.') end
    end
    imgui.Separator()
    imgui.PushItemWidth(S(240))
    imgui.InputTextWithHint('##ocsp_search', 'search the shop', search, 64)
    imgui.PopItemWidth()
    local q = tostring(search[1] or ''):lower():gsub('^%s+', ''):gsub('%s+$', '')
    if selected then
        local afford = st.balance and math.floor(st.balance / selected.cost) or 0
        local most = math.min(afford, slots)
        imgui.TextColored(C(P.accent), selected.name)
        imgui.SameLine(0, S(8))
        imgui.TextColored(C(P.dim), commas(selected.cost) .. ' sparks')
        imgui.SameLine(0, S(14))
        if imgui.SmallButton('-##ocsp_m') then buy_n[1] = math.max(1, buy_n[1] - 1) end
        imgui.SameLine()
        imgui.PushItemWidth(S(50))
        imgui.InputInt('##ocsp_n', buy_n, 0, 0)
        imgui.PopItemWidth()
        buy_n[1] = math.max(1, math.min(99, buy_n[1] or 1))
        imgui.SameLine()
        if imgui.SmallButton('+##ocsp_p') then buy_n[1] = math.min(99, buy_n[1] + 1) end
        imgui.SameLine()
        if imgui.SmallButton('Max##ocsp_max') then buy_n[1] = math.max(1, most) end
        imgui.SameLine(0, S(12))
        local short = (st.balance and buy_n[1] * selected.cost > st.balance) or buy_n[1] > slots
        if imgui.Button(('Buy %d##ocsp_buy'):format(buy_n[1])) and not st.job and not st.loop then
            if short then say(('Not enough %s for %d.'):format(buy_n[1] > slots and 'bag room' or 'sparks', buy_n[1]), P.danger)
            else start(selected, buy_n[1]) end
        end
        imgui.SameLine(0, S(8))
        if imgui.SmallButton('x##ocsp_clear') then selected = nil end
    end
    if q ~= '' then
        local n = 0
        for _, it in ipairs(ITEMS) do
            if it.name:lower():find(q, 1, true) then
                n = n + 1
                if n > 14 then imgui.TextColored(C(P.dim), '... more - type more of the name') break end
                if imgui.Selectable(('%s   %s##ocsp_i%d'):format(it.name, commas(it.cost), it.id), selected == it) then selected, buy_n[1] = it, 1 end
            end
        end
        if n == 0 then imgui.TextColored(C(P.danger), 'Nothing in the sparks shop matches that.') end
    end
    if #ITEMS == 0 then imgui.TextColored(C(P.danger), 'oc_sparks_shop.lua is missing from Omni Core\'s folder.') end
    if st.status then imgui.Spacing() imgui.TextColored(C(st.col or P.text), st.status) end
end

return T
