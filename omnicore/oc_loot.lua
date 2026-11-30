-------------------------------------------------------------------------------
-- Omni Core tool: Happy Loot (ported from omni's omni_loot.lua) - lots or passes what drops, by profile
--   A profile is a named list ("Dynamis - Jeuno", "Ores & ingots") of items to Lot and items to Pass, plus what to do
--   with anything not on either (leave / lot / pass). Each character loads its own profile and switches it on.
--   Every drop is remembered for the zone it fell in ("Seen drops"). It watches the pool from the server's packets
--   (0x0D2 found, 0x0D3 lot / pass / gone); lots and passes go out one at a time, a moment after the drop, tried
--   again if the server doesn't answer. /oc loot on | off | profile <name> | lot | pass
--   Saved in Omni Core's folder: loot.txt (profiles - the first time, omni's are copied in) and loot_seen.txt.
--   OFF by default for every character - turn omni's Happy Loot off (/loot off) before turning this one on, or both
--   would lot.
-------------------------------------------------------------------------------

local L = require('oc_look')
local imgui = vana.imgui
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local T = { id = 'loot', name = 'Happy Loot', icon = 'box-open', widgets = true }
local W
function T.attach(w) W = w end
local function msg(t) if W then W.note('Happy Loot: ' .. t) end end

local data = { order = {}, profiles = {}, use = {} }
local function dir() return (addon and addon.path or '.') end
local function path() return dir() .. '\\loot.txt' end
local function seen_path() return dir() .. '\\loot_seen.txt' end
local function omni_dir() return dir() .. '\\..\\..\\..\\config\\addons\\omni\\' end

local function me()
    local ok, p = pcall(vana.game.party)
    local m = ok and p and p.members and p.members[1]
    return (m and m.name and m.name ~= '') and m.name or nil
end

local function new_profile(name, default)
    if data.profiles[name] == nil then
        data.profiles[name] = { name = name, default = default or 'leave', items = {} }
        data.order[#data.order + 1] = name
    end
    return data.profiles[name]
end

local function save()
    pcall(function ()
        local f = io.open(path(), 'w')
        if f == nil then return end
        for _, n in ipairs(data.order) do
            local p = data.profiles[n]
            if p then
                f:write('profile\t', p.name, '\t', p.default, '\n')
                for _, it in ipairs(p.items) do
                    f:write('item\t', p.name, '\t', it.action, '\t', tostring(it.id or 0), '\t', it.name, '\t', (it.on == false) and '0' or '1', '\n')
                end
            end
        end
        for c, u in pairs(data.use) do f:write('use\t', c, '\t', u.profile or '', '\t', u.on and '1' or '0', '\n') end
        f:close()
    end)
end

local ORES = {
    { 640, "Copper Ore" },
    { 641, "Tin Ore" },
    { 642, "Zinc Ore" },
    { 643, "Iron Ore" },
    { 644, "Mythril Ore" },
    { 645, "Darksteel Ore" },
    { 646, "Adaman Ore" },
    { 647, "Molybdenum Ore" },
    { 648, "Copper Ingot" },
    { 649, "Bronze Ingot" },
    { 650, "Brass Ingot" },
    { 651, "Iron Ingot" },
    { 652, "Steel Ingot" },
    { 653, "Mythril Ingot" },
    { 654, "Darksteel Ingot" },
    { 655, "Adaman Ingot" },
    { 658, "Damascus Ingot" },
    { 659, "Tin Ingot" },
    { 678, "Aluminum Ore" },
    { 679, "Aluminum Ingot" },
    { 685, "Khroma Ore" },
    { 686, "Imperial Wootz Ingot" },
    { 687, "Scarletite Ingot" },
    { 734, "Thokcha Ore" },
    { 735, "Thokcha Ingot" },
    { 736, "Silver Ore" },
    { 737, "Gold Ore" },
    { 738, "Platinum Ore" },
    { 739, "Orichalcum Ore" },
    { 740, "Phrygian Ore" },
    { 741, "Palladian Brass Ore" },
    { 742, "Palladian Brass Ingot" },
    { 743, "Phrygian Gold Ingot" },
    { 744, "Silver Ingot" },
    { 745, "Gold Ingot" },
    { 746, "Platinum Ingot" },
    { 747, "Orichalcum Ingot" },
    { 756, "Durium Ore" },
    { 757, "Durium Ingot" },
    { 766, "Ormolu Ingot" },
    { 1255, "Fire Ore" },
    { 1256, "Ice Ore" },
    { 1257, "Wind Ore" },
    { 1258, "Earth Ore" },
    { 1259, "Lightning Ore" },
    { 1260, "Water Ore" },
    { 1261, "Light Ore" },
    { 1262, "Dark Ore" },
    { 1461, "Wootz Ingot" },
    { 1469, "Wootz Ore" },
    { 1635, "Paktong Ingot" },
    { 1650, "Kopparnickel Ore" },
    { 1670, "Spirit Orichalcum Ingot" },
    { 1674, "Indurated Gold Ingot" },
    { 1675, "Neutralizing Silver Ingot" },
    { 1676, "Frigid Orichalcum Ingot" },
    { 1677, "Aqueous Orichalcum Ingot" },
    { 1678, "Rogues Silver Ingot" },
    { 1679, "Bewitched Gold Ingot" },
    { 1681, "Light Steel Ingot" },
    { 1682, "Royal Treasury Gold Ingot" },
    { 1696, "Magicked Steel Ingot" },
    { 1703, "Kunwu Ore" },
    { 1711, "Molybdenum Ingot" },
    { 1738, "Shakudo Ingot" },
    { 1835, "Vivified Mythril Ingot" },
    { 1858, "Moblumin Ingot" },
    { 1879, "Vivio Platinum Ingot" },
    { 1933, "Ancient Brass Ingot" },
    { 1944, "Dark Orichalcum Ingot" },
    { 1989, "Dark Bronze Ingot" },
    { 2000, "Dark Adaman Ingot" },
    { 2134, "Lucent Iron Ingot" },
    { 2135, "Lucent Steel Ingot" },
    { 2228, "Luminium Ore" },
    { 2275, "Scintillant Ingot" },
    { 2302, "Troll Bronze Ingot" },
    { 2418, "Aht Urhgan Brass Ingot" },
    { 2536, "Electrum Ingot" },
    { 2763, "Swamp Ore" },
    { 2764, "Dweomer Steel Ingot" },
    { 2765, "Fools Gold Ore" },
    { 2766, "Oberons Gold Ingot" },
    { 2823, "Iridium Ingot" },
    { 2841, "Quadav Silver Ingot" },
    { 2844, "Penumbral Brass Ingot" },
    { 2850, "Sahagin Gold Ingot" },
    { 2852, "Tenebrium Ingot" },
    { 2858, "Wolfram Steel Ingot" },
    { 2859, "Cobalt Ore" },
    { 2876, "Muculent Ingot" },
    { 2877, "Befouled Silver Ingot" },
    { 2886, "Mildewy Ingot" },
    { 2887, "Decayed Ingot" },
    { 2995, "Warped Ingot" },
    { 3003, "Gilt Ingot" },
    { 3892, "Fulgent Ore" },
    { 3918, "Midrium Ore" },
    { 3919, "Midrium Ingot" },
    { 3920, "Vanadium Ore" },
    { 3922, "Rhodium Ore" },
    { 3923, "Rhodium Ingot" },
    { 4020, "Titanium Ore" },
    { 4021, "Titanium Ingot" },
    { 4023, "Snowsteel Ore" },
    { 4042, "Acuex Ore" },
    { 4046, "Corroded Ore" },
    { 4058, "Bismuth Ore" },
    { 8704, "Bismuth Ingot" },
    { 8721, "Hepatizon Ore" },
    { 8722, "Hepatizon Ingot" },
    { 8723, "Beryllium Ore" },
    { 8724, "Beryllium Ingot" },
    { 8747, "Rakaznar Ore" },
    { 8748, "Rakaznar Ingot" },
    { 8974, "Hugemaw Harolds Red Ore" },
    { 9058, "Specters Ore" },
    { 9075, "Vulcanite Ore" },
    { 9130, "Eschite Ore" },
    { 9247, "Niobium Ore" },
    { 9248, "Niobium Ingot" },
    { 9249, "Ruthenium Ore" },
    { 9250, "Ruthenium Ingot" },
    { 10011, "Tellurium Ingot" },
}
local DYNA_CURRENCY = { 'Ordelle Bronzepiece', 'Montiont Silverpiece', 'Ranperre Goldpiece', 'Tukuku Whiteshell',
    'Lungo-Nango Jadeshell', 'Rimilala Stripeshell', 'One Byne Bill', 'One Hundred Byne Bill', 'Ten Thousand Byne Bill' }
local DYNA_ZONES = { 'Jeuno', "San d'Oria", 'Bastok', 'Windurst', 'Beaucedine', 'Xarcabard', 'Valkurm', 'Buburimu', 'Qufim', 'Tavnazia' }

local function starter()
    local p = new_profile('Ores & ingots (from Lootwhore)', 'leave')
    for _, o in ipairs(ORES) do p.items[#p.items + 1] = { id = o[1], name = o[2], action = 'lot' } end
    for _, z in ipairs(DYNA_ZONES) do
        local d = new_profile('Dynamis - ' .. z, 'leave')
        for _, c in ipairs(DYNA_CURRENCY) do d.items[#d.items + 1] = { id = 0, name = c, action = 'lot' } end
    end
end

-- (`use` lines from omni's file are left out: every character starts with Happy Loot OFF here)
local function load_file(file, take_use)
    local f = io.open(file, 'r')
    if f == nil then return false end
    for raw in f:lines() do
        local line = raw:gsub('\r$', '')
        local cols = {}
        for c in (line .. '\t'):gmatch('([^\t]*)\t') do cols[#cols + 1] = c end
        if cols[1] == 'profile' and cols[2] and cols[2] ~= '' then
            new_profile(cols[2], cols[3])
        elseif cols[1] == 'item' and cols[2] and cols[5] then
            local p = new_profile(cols[2])
            p.items[#p.items + 1] = { id = tonumber(cols[4]) or 0, name = cols[5], action = (cols[3] == 'pass') and 'pass' or 'lot', on = (cols[6] ~= '0') }
        elseif cols[1] == 'use' and cols[2] then
            if take_use then data.use[cols[2]] = { profile = cols[3], on = cols[4] == '1' }
            else data.use[cols[2]] = { profile = cols[3] ~= '' and cols[3] or nil, on = false } end
        end
    end
    f:close()
    return true
end

local seen = {} -- seen[zone] = { [item id] = { n, last } }
local function seen_save()
    pcall(function ()
        local f = io.open(seen_path(), 'w')
        if f == nil then return end
        for z, items in pairs(seen) do
            for id, s in pairs(items) do f:write('seen\t', z, '\t', id, '\t', s.n, '\t', s.last, '\n') end
        end
        f:close()
    end)
end
local function seen_load(file)
    local f = io.open(file, 'r')
    if f == nil then return false end
    for raw in f:lines() do
        local z, id, n, last = raw:match('^seen\t(%d+)\t(%d+)\t(%d+)\t(%d+)')
        if z then
            z, id = tonumber(z), tonumber(id)
            seen[z] = seen[z] or {}
            seen[z][id] = { n = tonumber(n), last = tonumber(last) }
        end
    end
    f:close()
    return true
end

function T.seed()
    if not load_file(path(), true) then
        if not load_file(omni_dir() .. 'loot.txt', false) then starter() end
        save()
    end
    if #data.order == 0 then starter() save() end
    if not seen_load(seen_path()) then
        if seen_load(omni_dir() .. 'loot_seen.txt') then seen_save() end
    end
end

local function my_use()
    local c = me() or '?'
    data.use[c] = data.use[c] or { profile = nil, on = false }
    return data.use[c]
end
local function active() local u = my_use() return u.profile and data.profiles[u.profile] or nil end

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
local gnames = {}
local function item_name(id)
    if gnames[id] then return gnames[id] end
    local gn = game_item_name(id)
    if gn then gnames[id] = gn return gn end
    local ok, row = pcall(function () return vana.gamedata.items[id] end)
    local n = ok and type(row) == 'table' and (row.name or row.en)
    return (n and n ~= '') and n or ('item #' .. tostring(id))
end

-- every item name for Find (built the first time)
local index = nil
local function build_index()
    index = {}
    for id = 1, 65535 do
        local ok, row = pcall(function () return vana.gamedata.items[id] end)
        local n = ok and type(row) == 'table' and (row.name or row.en)
        if n and n ~= '' and n ~= '.' then index[#index + 1] = { id = id, name = n, low = n:lower() } end
    end
end
local function find(text, max)
    if index == nil then pcall(build_index) end
    local q = text:lower():gsub('^%s+', ''):gsub('%s+$', '')
    if q == '' or index == nil then return {} end
    local exact, starts, has = {}, {}, {}
    local num = tonumber(q)
    for _, e in ipairs(index) do
        if (num ~= nil and e.id == num) or e.low == q then exact[#exact + 1] = e
        elseif e.low:sub(1, #q) == q then starts[#starts + 1] = e
        elseif e.low:find(q, 1, true) then has[#has + 1] = e end
    end
    local out, seen_ = {}, {}
    for _, list in ipairs({ exact, starts, has }) do
        for _, e in ipairs(list) do
            if #out >= (max or 12) then return out end
            if not seen_[e.low] then seen_[e.low] = true out[#out + 1] = e end
        end
    end
    return out
end

local function rule_for(p, id)
    if p == nil then return nil end
    local low = item_name(id):lower()
    for _, it in ipairs(p.items) do
        if it.on ~= false and ((it.id ~= 0 and it.id == id) or it.name:lower() == low) then
            if it.id == 0 then it.id = id end
            return it.action
        end
    end
    if p.default == 'lot' or p.default == 'pass' then return p.default end
end
local function on_list(p, id, name)
    for i, it in ipairs(p.items) do
        if (it.id ~= 0 and it.id == id) or it.name:lower() == name:lower() then return i, it end
    end
end
local function add_item(p, id, name, action)
    if p == nil then return end
    local _, it = on_list(p, id, name)
    if it then it.action, it.id, it.on = action, id, true else p.items[#p.items + 1] = { id = id, name = name, action = action, on = true } end
    table.sort(p.items, function (a, b) return a.name:lower() < b.name:lower() end)
    save()
end

-- 1.2.14: from the Lots box - put an item on this character's loaded profile's Lot or Pass list (a "My list" profile
-- is made and loaded if none is), and switch Happy Loot on for this character so it starts working
function T.remember(id, name, action)
    local u = my_use()
    local p = active()
    if not p then
        p = new_profile('My list', 'leave')
        u.profile = p.name
    end
    add_item(p, id, name, action)
    T.lw(('/lw add %d %s'):format(id, action == 'pass' and 'pass' or 'lot'))
    T.lw('/lw export')
    local was_on = u.on
    u.on = true
    save()
    msg(('%s: auto %s (Happy Loot "%s"%s)%s.'):format(name or ('#' .. tostring(id)), action == 'pass' and 'pass' or 'lot', p.name,
        (T.cfg and T.cfg.loot_lw == false) and '' or ' and Lootwhore',
        was_on and '' or ' - Happy Loot is now on for this character'))
    return true
end
-- 1.2.16: Lootwhore (the Ashita plugin) kept the same: "/lw add <id> lot|pass" or "/lw remove <id>", then "/lw export" so
-- its loaded profile is saved (cfg.loot_lw = false to leave Lootwhore alone)
local function lw_loaded()
    local ok, r = pcall(function ()
        for _, pl in ipairs(vana.plugins and vana.plugins.loaded and vana.plugins.loaded() or {}) do
            if tostring(pl.name or pl):lower():find('lootwhore', 1, true) then return true end
        end
        return nil
    end)
    if ok and r ~= nil then return r end
    return true -- (can't tell: the commands are harmless if it isn't there)
end
local function lw(cmdline)
    if T.cfg and T.cfg.loot_lw == false then return end
    if not lw_loaded() then return end
    pcall(function () vana.chat.run(cmdline) end)
end
T.lw = lw
function T.forget(id, name)
    local p = active()
    if not p then return end
    local i = on_list(p, id, name)
    if i then table.remove(p.items, i) save() end
    lw('/lw remove ' .. tostring(id))
    lw('/lw export')
    msg(('%s taken off the auto lists.'):format(name or ('#' .. tostring(id))))
end
function T.listed(id, name)
    local p = active()
    if not p then return nil end
    local _, it = on_list(p, id, name)
    return it and it.on ~= false and it.action or nil
end

local function zone_now()
    local ok, _, z = pcall(vana.game.self)
    return (ok and z) or 0
end
local function zone_name(z)
    local ok, row = pcall(function () return vana.gamedata.zones[z] end)
    local n = ok and type(row) == 'table' and (row.name or row.en)
    return (n and n ~= '') and n or ('Zone ' .. tostring(z))
end
local function remember(id)
    local z = zone_now()
    if z == 0 then return end
    seen[z] = seen[z] or {}
    local s = seen[z][id] or { n = 0, last = 0 }
    s.n, s.last = s.n + 1, os.time()
    seen[z][id] = s
    seen_save()
end

-- the pool: pool[slot] = { id, count, at, done = 'lot'|'pass', want, tries, next_try }
local pool = {}
T.pool = pool
local queue_at, zoning = 0, false
local function my_id()
    local ok, p = pcall(vana.game.party)
    local m = ok and p and p.members and p.members[1]
    return m and m.id or 0
end
local function send(action, slot)
    local id = (action == 'pass') and 0x042 or 0x041
    pcall(function (...) return vana.packets.inject(...) end, false, id, string.char(id, 0x04, 0, 0, slot, 0, 0, 0))
end
local function act(slot, action)
    local e = pool[slot]
    if e == nil then return end
    e.want, e.tries, e.next_try, e.done = action, 0, 0, nil
end
local function decide(slot)
    local e = pool[slot]
    if e == nil or e.want ~= nil then return end
    if not my_use().on then return end
    local r = rule_for(active(), e.id)
    if r then e.want, e.tries, e.next_try = r, 0, L.t + 0.5 + math.random() * 1.5 end
end
local function all(action)
    local n = 0
    for slot = 0, 9 do
        local e = pool[slot]
        if e ~= nil and e.done == nil then act(slot, action) n = n + 1 end
    end
    return n
end

local function u16(d, o) local a, b = d:byte(o + 1, o + 2) return (a or 0) + (b or 0) * 256 end
local function u32_(d, o) local a, b, c, e = d:byte(o + 1, o + 4) return (a or 0) + (b or 0) * 256 + (c or 0) * 65536 + (e or 0) * 16777216 end
function T.on_packet(id, d)
    if id == 0x00B then zoning = true for k in pairs(pool) do pool[k] = nil end return end
    if id == 0x00A then zoning = false for k in pairs(pool) do pool[k] = nil end return end
    if id == 0x0D2 and #d >= 0x16 then
        local item = u16(d, 0x10)
        local count = u32_(d, 0x0C)
        local slot = d:byte(0x14 + 1)
        if item == 0 or item == 0xFFFF then return end
        pool[slot] = { id = item, count = count, at = L.t }
        remember(item)
        decide(slot)
    elseif id == 0x0D3 and #d >= 0x16 then
        local slot = d:byte(0x14 + 1)
        local drop = d:byte(0x15 + 1)
        if drop ~= 0 then pool[slot] = nil return end
        local who = u32_(d, 0x08)
        local lotv = u16(d, 0x12)
        local p = pool[slot]
        if p ~= nil and who == my_id() then p.done = (lotv == 0xFFFF) and 'pass' or 'lot' p.want = nil end
    end
end

-- one lot / pass at a time, tried again after 3.5 s (3 tries)
function T.tick(cfg)
    T.cfg = cfg
    if zoning or L.t < queue_at then return end
    for slot = 0, 9 do
        local e = pool[slot]
        if e ~= nil and e.want ~= nil and e.done ~= e.want and L.t >= (e.next_try or 0) then
            if (e.tries or 0) >= 3 then e.want = nil
            else
                send(e.want, slot)
                e.tries = (e.tries or 0) + 1
                e.next_try = L.t + 3.5
                queue_at = L.t + 0.8
                return
            end
        end
    end
end

local function set_profile(name)
    for _, n in ipairs(data.order) do
        if n:lower() == name:lower() then
            local u = my_use()
            u.profile = n
            save()
            for slot = 0, 9 do if pool[slot] and not pool[slot].done then pool[slot].want = nil decide(slot) end end
            msg('profile: ' .. n .. (u.on and '' or '  (Happy Loot is off - /oc loot on)'))
            return true
        end
    end
    msg('no profile called "' .. name .. '".')
end

T.commands = { loot = function (rest)
    local sub, more = (rest or ''):match('^(%S*)%s*(.-)$')
    sub = (sub or ''):lower()
    local u = my_use()
    if sub == 'on' or sub == 'off' then
        u.on = (sub == 'on') save()
        if u.on then for slot = 0, 9 do decide(slot) end end
        msg((u.on and 'on' or 'off') .. (u.profile and (' - profile: ' .. u.profile) or ' - no profile loaded'))
    elseif sub == 'profile' and more ~= '' then set_profile(more)
    elseif sub == 'lot' or sub == 'pass' then msg(string.format('%s %d item(s) in the pool.', sub == 'lot' and 'lotting' or 'passing', all(sub)))
    else msg('/oc loot on | off  -  /oc loot profile <name>  -  /oc loot lot | pass') end
end }

-------------------------------------------------------------------------------
-- The page (ImGui widgets, in the theme)
-------------------------------------------------------------------------------
local ui = { name = { '' }, find = { '' }, results = {}, confirm_delete = nil, seen_zone = nil, confirm_clear = nil }
local function C(hex) return L.rgba(hex) end

local function list_column(p, action, title, col, h)
    local c = 0
    for _, it in ipairs(p.items) do if it.action == action and it.on ~= false then c = c + 1 end end
    imgui.TextColored(C(col), string.format('%s (%d)', title, c))
    if imgui.BeginChild('##ocloot_' .. action, { 0, h }, true, 0) then
        local remove = nil
        for i, it in ipairs(p.items) do
            if it.action == action then
                if imgui.SmallButton('x##ocl_rm' .. action .. i) then remove = i end
                if imgui.IsItemHovered() then imgui.SetTooltip('Take it off the list') end
                imgui.SameLine()
                if imgui.SmallButton((action == 'lot' and '>' or '<') .. '##ocl_mv' .. action .. i) then
                    it.action = (action == 'lot') and 'pass' or 'lot' save()
                end
                if imgui.IsItemHovered() then imgui.SetTooltip(action == 'lot' and 'Move to Pass' or 'Move to Lot') end
                imgui.SameLine()
                local tick = { it.on ~= false }
                if imgui.Checkbox('##ocl_chk' .. action .. i, tick) then it.on = tick[1] save() end
                imgui.SameLine()
                imgui.TextColored(C(it.on == false and P.dim or P.text), it.name)
            end
        end
        if remove then table.remove(p.items, remove) save() end
    end
    imgui.EndChild()
end

function T.widgets(cfg, w, h)
    local u = my_use()
    local p = active()
    local on = { u.on }
    if imgui.Checkbox('Happy Loot on##ocl_on', on) then
        u.on = on[1] save()
        if u.on then for slot = 0, 9 do decide(slot) end end
    end
    if imgui.IsItemHovered() then imgui.SetTooltip('Lots and passes for you by the loaded profile (this character).\nTurn omni\'s Happy Loot off first (/loot off), or both would lot.') end
    imgui.SameLine(0, 18)
    imgui.TextColored(C(P.dim), 'Profile:')
    imgui.SameLine()
    imgui.TextColored(C(p and P.gold2 or P.danger), p and p.name or 'none - click one below')
    imgui.SameLine(0, 18)
    if imgui.SmallButton('Lot all in pool') then msg(string.format('lotting %d item(s).', all('lot'))) end
    imgui.SameLine()
    if imgui.SmallButton('Pass all in pool') then msg(string.format('passing %d item(s).', all('pass'))) end

    imgui.Separator()
    imgui.TextColored(C(P.dim), 'Profiles (click to load):')
    local avail = w - S(10)
    local xx = 0
    for _, n in ipairs(data.order) do
        local bw = imgui.CalcTextSize(n) + S(18)
        if xx > 0 and xx + bw < avail then imgui.SameLine() else xx = 0 end
        local is = (u.profile == n)
        if is then imgui.PushStyleColor(W.COL.Button, L.rgba(P.accent, 0.35)) end
        if imgui.Button(n .. '##ocl_p') then set_profile(n) end
        if is then imgui.PopStyleColor(1) end
        xx = xx + bw + S(8)
    end

    imgui.PushItemWidth(S(220))
    imgui.InputTextWithHint('##ocl_pname', 'profile name', ui.name, 64)
    imgui.PopItemWidth()
    local nm = ui.name[1]:gsub('^%s+', ''):gsub('%s+$', ''):gsub('\t', ' ')
    imgui.SameLine()
    if imgui.SmallButton('New') and nm ~= '' then new_profile(nm, 'leave') save() set_profile(nm) ui.name[1] = '' end
    if p then
        imgui.SameLine()
        if imgui.SmallButton('Rename') and nm ~= '' and data.profiles[nm] == nil then
            local old = p.name
            data.profiles[old] = nil p.name = nm data.profiles[nm] = p
            for i, n in ipairs(data.order) do if n == old then data.order[i] = nm end end
            for _, uu in pairs(data.use) do if uu.profile == old then uu.profile = nm end end
            save() ui.name[1] = ''
        end
        imgui.SameLine()
        if imgui.SmallButton('Copy') and nm ~= '' and data.profiles[nm] == nil then
            local c = new_profile(nm, p.default)
            for _, it in ipairs(p.items) do c.items[#c.items + 1] = { id = it.id, name = it.name, action = it.action, on = it.on } end
            save() set_profile(nm) ui.name[1] = ''
        end
        imgui.SameLine()
        if ui.confirm_delete == p.name then
            if imgui.SmallButton('Really delete?') then
                data.profiles[p.name] = nil
                for i, n in ipairs(data.order) do if n == p.name then table.remove(data.order, i) break end end
                for _, uu in pairs(data.use) do if uu.profile == p.name then uu.profile = nil end end
                ui.confirm_delete = nil save() return
            end
            imgui.SameLine()
            if imgui.SmallButton('No') then ui.confirm_delete = nil end
        elseif imgui.SmallButton('Delete') then ui.confirm_delete = p.name end
    end
    if p == nil then return end
    imgui.Separator()

    imgui.TextColored(C(P.dim), 'Items not on a list:')
    for _, o in ipairs({ { 'leave', 'Leave them' }, { 'lot', 'Lot them' }, { 'pass', 'Pass them' } }) do
        imgui.SameLine()
        if imgui.RadioButton(o[2] .. '##ocl_def', p.default == o[1]) then p.default = o[1] save() end
    end
    imgui.PushItemWidth(S(260))
    local enter = imgui.InputTextWithHint('##ocl_find', 'item name or part of it, or an item id', ui.find, 64, 32)
    imgui.PopItemWidth()
    imgui.SameLine()
    if imgui.SmallButton('Find') or enter then
        ui.results = find(ui.find[1], 12)
        if #ui.results == 0 then msg('no item matches "' .. ui.find[1] .. '".') end
    end
    for i, r in ipairs(ui.results) do
        if imgui.SmallButton('+ Lot##ocl_fl' .. i) then add_item(p, r.id, r.name, 'lot') end
        imgui.SameLine()
        if imgui.SmallButton('+ Pass##ocl_fp' .. i) then add_item(p, r.id, r.name, 'pass') end
        imgui.SameLine()
        imgui.Text(r.name)
    end

    local cw = (w - S(24)) / 2
    imgui.BeginGroup()
    if imgui.BeginChild('##ocl_lotcol', { cw, S(190) }, false, 0) then list_column(p, 'lot', 'Lot', P.ok, S(160)) end
    imgui.EndChild()
    imgui.EndGroup()
    imgui.SameLine(0, S(10))
    if imgui.BeginChild('##ocl_passcol', { cw, S(190) }, false, 0) then list_column(p, 'pass', 'Pass', P.danger, S(160)) end
    imgui.EndChild()

    imgui.Separator()
    imgui.TextColored(C(P.dim), 'Treasure pool:')
    local any = false
    for slot = 0, 9 do
        local e = pool[slot]
        if e ~= nil then
            any = true
            local name = item_name(e.id)
            if imgui.SmallButton('Lot##ocl_pl' .. slot) then act(slot, 'lot') end
            imgui.SameLine()
            if imgui.SmallButton('Pass##ocl_pp' .. slot) then act(slot, 'pass') end
            imgui.SameLine()
            if imgui.SmallButton('+Lot list##ocl_al' .. slot) then add_item(p, e.id, name, 'lot') end
            imgui.SameLine()
            if imgui.SmallButton('+Pass list##ocl_ap' .. slot) then add_item(p, e.id, name, 'pass') end
            imgui.SameLine()
            local state = e.done and (e.done == 'lot' and '  (lotted)' or '  (passed)') or (e.want and (e.want == 'lot' and '  (lotting...)' or '  (passing...)') or '')
            imgui.TextColored(C(e.done == 'lot' and P.ok or (e.done == 'pass' and P.danger or P.gold2)),
                (e.count and e.count > 1 and (e.count .. ' x ') or '') .. name .. state)
        end
    end
    if not any then imgui.TextColored(C(P.dim), '  empty (drops show here as they fall, from when Omni Core was loaded)') end

    imgui.Separator()
    local zones = {}
    for z, items in pairs(seen) do if next(items) ~= nil then zones[#zones + 1] = z end end
    table.sort(zones, function (a, b) return zone_name(a) < zone_name(b) end)
    local here = zone_now()
    if ui.seen_zone == nil or seen[ui.seen_zone] == nil then ui.seen_zone = (seen[here] ~= nil) and here or zones[1] end
    imgui.TextColored(C(P.dim), 'Seen drops in')
    imgui.SameLine()
    imgui.PushItemWidth(S(240))
    if imgui.BeginCombo('##ocl_seenzone', ui.seen_zone and (zone_name(ui.seen_zone) .. (ui.seen_zone == here and '  (here)' or '')) or 'nothing yet') then
        for _, z in ipairs(zones) do
            if imgui.Selectable(zone_name(z) .. (z == here and '  (here)' or '') .. '##ocl_z' .. z, z == ui.seen_zone) then ui.seen_zone = z end
        end
        imgui.EndCombo()
    end
    imgui.PopItemWidth()
    if ui.seen_zone and seen[ui.seen_zone] then
        imgui.SameLine()
        if ui.confirm_clear == ui.seen_zone then
            if imgui.SmallButton('Really clear?') then seen[ui.seen_zone] = nil ui.confirm_clear = nil seen_save() return end
            imgui.SameLine()
            if imgui.SmallButton('No##ocl_clr') then ui.confirm_clear = nil end
        elseif imgui.SmallButton('Clear this zone') then ui.confirm_clear = ui.seen_zone end
        local rows = {}
        for id, s in pairs(seen[ui.seen_zone]) do rows[#rows + 1] = { id = id, n = s.n, name = item_name(id) } end
        table.sort(rows, function (a, b) return a.name:lower() < b.name:lower() end)
        if imgui.BeginChild('##ocl_seenlist', { 0, math.min(S(240), S(24) + #rows * S(24)) }, true, 0) then
            for i, r in ipairs(rows) do
                local _, it = on_list(p, r.id, r.name)
                if imgui.SmallButton('+ Lot##ocl_sl' .. i) then add_item(p, r.id, r.name, 'lot') end
                imgui.SameLine()
                if imgui.SmallButton('+ Pass##ocl_sp' .. i) then add_item(p, r.id, r.name, 'pass') end
                imgui.SameLine()
                local tag, col = '  (not on a list)', P.dim
                if it then
                    tag = (it.action == 'lot' and '  on Lot' or '  on Pass') .. (it.on == false and ' (off)' or '')
                    col = it.action == 'lot' and P.ok or P.danger
                end
                imgui.Text(string.format('%s  x%d', r.name, r.n))
                imgui.SameLine()
                imgui.TextColored(C(col), tag)
            end
        end
        imgui.EndChild()
    else
        imgui.TextColored(C(P.dim), '  Drops are remembered per zone from now on - each Dynamis builds its own list.')
    end
end

return T
