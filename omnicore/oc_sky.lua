-------------------------------------------------------------------------------
-- Omni Core tool: Sky (ported from omni's omni_sky.lua)
--   Sky        Genbu, Seiryu, Byakko, Suzaku, Kirin: their pop items, how many you hold (every bag), where each comes
--              from, and their drops (green = you own it or an upgrade of it; right-click a red one to mark it owned).
--   Sky 2.0    can you pop each god now and do you have its key item - from the server's own !pops answer, which
--              Omni Core asks for every minute while the page is open (and keeps out of chat; yours still shows).
--   Pops       every section of the !pops answer.
--   Pop requirements and drop sources from public CatsEyeXI server data; the live server can differ.
-------------------------------------------------------------------------------

local L = require('oc_look')
local imgui = vana.imgui
local P, S = L.P, L.S

local T = { id = 'sky', name = 'Sky', icon = 'cloud', widgets = true, subs = { 'Sky', 'Sky 2.0', 'Pops' } }
local cfg_ref = nil

local GODS = {
    {
        name = 'Genbu', spawn = "Trade both to the ??? in Ru'Aun Gardens.",
        items = {
            { id = 1424, name = 'Gem of the North', from = "Zipacna - Ve'Lugannon Palace" },
            { id = 1425, name = 'Winterstone', from = "Olla Grande - The Shrine of Ru'Avitau",
              needs = { id = 1195, name = "Ro'Maeve Spring Water", from = "Aura Pot (1%) - starts the Olla chain" } },
        },
    },
    {
        name = 'Seiryu', spawn = "Trade both to the ??? in Ru'Aun Gardens.",
        items = {
            { id = 1418, name = 'Gem of the East', from = "Steam Cleaner - Ve'Lugannon Palace" },
            { id = 1419, name = 'Springstone', from = "Mother Globe - The Shrine of Ru'Avitau" },
        },
    },
    {
        name = 'Byakko', spawn = "Trade both to the ??? in Ru'Aun Gardens.",
        items = {
            { id = 1422, name = 'Gem of the West', from = "Despot - Ru'Aun Gardens" },
            { id = 1423, name = 'Autumnstone', from = "Ullikummi - The Shrine of Ru'Avitau",
              needs = { id = 2388, name = 'Chunk of Diorite', from = "Aura Statue (1%) - pops Ullikummi" } },
        },
    },
    {
        name = 'Suzaku', spawn = "Trade both to the ??? in Ru'Aun Gardens.",
        items = {
            { id = 1420, name = 'Gem of the South', from = "Brigandish Blade - Ve'Lugannon Palace",
              needs = { id = 16575, name = 'Curtana', from = "??? in Ve'Lugannon Palace - pops Brigandish Blade" } },
            { id = 1421, name = 'Summerstone', from = "Faust - The Shrine of Ru'Avitau" },
        },
    },
    {
        name = 'Kirin', spawn = "Trade all four to the ??? in The Shrine of Ru'Avitau.",
        items = {
            { id = 1404, name = 'Seal of Genbu', from = 'Genbu' },
            { id = 1405, name = 'Seal of Seiryu', from = 'Seiryu' },
            { id = 1406, name = 'Seal of Byakko', from = 'Byakko' },
            { id = 1407, name = 'Seal of Suzaku', from = 'Suzaku' },
        },
    },
}

-- What each god drops (gear and abjurations), from the public CatsEyeXI server data and the
-- FFXI Wiki's CatsEyeXI Sky page. "sky2" is the Sky 2.0 (Escha - Ru'Aun) version of the god.
-- An entry without an id is a CatsEyeXI item that is matched by name instead.
local function abj(kind, slot, id) return { id = id, name = kind .. ' Abjuration: ' .. slot } end
local DROPS = {
    Genbu = {
        sky = { { id = 12296, name = "Genbu's Shield" }, { id = 12434, name = "Genbu's Kabuto" },
            abj('Wyrmal', 'Feet', 1338), abj('Aquarian', 'Head', 1324), abj('Aquarian', 'Hands', 1326), abj('Martial', 'Hands', 1331),
            abj('Hadean', 'Head', 2434), abj('Phantasmal', 'Head', 2429) },
        sky2 = { { id = 15831, name = 'Fenian Ring' }, { id = 17758, name = 'Ruler' }, { id = 16158, name = "Gnadbhod's Helm" },
            { id = 15918, name = 'Witch Sash' }, { id = 14964, name = "Deimos's Gauntlets" }, { id = 14976, name = "Enlil's Kolluks" },
            { id = 14968, name = "Freya's Gloves" }, { id = 14972, name = 'Hikazu Gote' }, { id = 14980, name = "Macha's Cuffs" },
            { name = 'Cracked Kabuto' }, { id = 27539, name = 'Genmei Earring' } },
    },
    Seiryu = {
        sky = { { id = 17659, name = "Seiryu's Sword" }, { id = 12690, name = "Seiryu's Kote" },
            abj('Wyrmal', 'Hands', 1336), abj('Dryadic', 'Head', 1314), abj('Aquarian', 'Legs', 1327), abj('Martial', 'Head', 1329),
            abj('Hadean', 'Hands', 2436), abj('Phantasmal', 'Hands', 2431) },
        sky2 = { { id = 18598, name = 'Prester' }, { id = 11392, name = 'Koschei Crackows' }, { id = 16159, name = "Zha'Go's Barbut" },
            { id = 16001, name = 'Crapaud Earring' }, { id = 15729, name = "Bodb's Pigaches" }, { id = 15725, name = "Ea's Crackows" },
            { id = 15717, name = "Freyr's Ledelsens" }, { id = 15713, name = "Phobos's Sabatons" }, { id = 15721, name = 'Tsukikazu Sune-Ate' },
            { name = 'Ruined Kote' }, { id = 26320, name = 'Kobo Obi' } },
    },
    Byakko = {
        sky = { { id = 18198, name = "Byakko's Axe" }, { id = 12818, name = "Byakko's Haidate" },
            abj('Neptunal', 'Hands', 1341), abj('Dryadic', 'Legs', 1317), abj('Earthen', 'Feet', 1323), abj('Aquarian', 'Head', 1324),
            abj('Hadean', 'Feet', 2438), abj('Phantasmal', 'Feet', 2433) },
        sky2 = { { id = 13403, name = 'Assault Earring' }, { id = 18498, name = 'Balestarius' }, { id = 16241, name = "Cuchulain's Mantle" },
            { id = 16356, name = "Nimue's Tights" }, { id = 15714, name = "Deimos's Leggings" }, { id = 15726, name = "Enlil's Crackows" },
            { id = 15718, name = "Freya's Ledelsens" }, { id = 15722, name = 'Hikazu Sune-Ate' }, { id = 15730, name = "Macha's Pigaches" },
            { name = 'Ripped Haidate' }, { id = 27525, name = 'Jokushu Chain' } },
    },
    Suzaku = {
        sky = { { id = 12946, name = "Suzaku's Sune-Ate" }, { id = 18043, name = "Suzaku's Scythe" },
            abj('Neptunal', 'Feet', 1343), abj('Dryadic', 'Hands', 1316), abj('Earthen', 'Head', 1319), abj('Aquarian', 'Legs', 1327),
            abj('Hadean', 'Legs', 2437), abj('Phantasmal', 'Legs', 2432) },
        sky2 = { { id = 16002, name = 'Roundel Earring' }, { id = 13624, name = 'Enhancing Mantle' }, { id = 15917, name = "Cuchulain's Belt" },
            { id = 11365, name = 'Karasutengu' }, { id = 15724, name = "Anu's Gaiters" }, { id = 15712, name = "Enyo's Leggings" },
            { id = 15720, name = 'Hoshikazu Kyahan' }, { id = 15728, name = "Nemain's Sabots" }, { id = 15716, name = "Njord's Ledelsens" },
            { name = 'Scuffed Sune-Ate' }, { id = 26161, name = 'Shukuyu Ring' } },
    },
    Kirin = {
        sky = { { id = 17567, name = "Kirin's Pole" }, { id = 12562, name = "Kirin's Osode" },
            abj('Dryadic', 'Body', 1315), abj('Wyrmal', 'Legs', 1337), abj('Neptunal', 'Body', 1340),
            abj('Hadean', 'Body', 2435), abj('Phantasmal', 'Body', 2430) },
        sky2 = { { id = 16160, name = "Ree's Headgear" }, { id = 19030, name = 'Wise Strap' }, { id = 15833, name = "Diverter's Ring" },
            { id = 11281, name = 'Hachiryu Haramaki' }, { id = 18447, name = 'Nanatsusaya' }, { id = 18759, name = 'Shlang Baghnakhs' },
            { id = 18594, name = 'Dorje' }, { name = 'Tattered Osode' }, { id = 20842, name = 'Reikiono' } },
    },
}


local VNM_CHAINS = {
    { { 16085, 14547, 14962, 15626, 15712 }, { 16086, 14548, 14963, 15627, 15713 }, { 16087, 14549, 14964, 15628, 15714 }, { 16084, 14546, 14961, 15625, 15711 } },  -- Ares
    { { 16089, 14551, 14966, 15630, 15716 }, { 16090, 14552, 14967, 15631, 15717 }, { 16091, 14553, 14968, 15632, 15718 }, { 16088, 14550, 14965, 15629, 15715 } },  -- Skadi
    { { 16093, 14555, 14970, 15634, 15720 }, { 16094, 14556, 14971, 15635, 15721 }, { 16095, 14557, 14972, 15636, 15722 }, { 16092, 14554, 14969, 15633, 15719 } },  -- Usukane
    { { 16097, 14559, 14974, 15638, 15724 }, { 16098, 14560, 14975, 15639, 15725 }, { 16099, 14561, 14976, 15640, 15726 }, { 16096, 14558, 14973, 15637, 15723 } },  -- Marduk
    { { 16101, 14563, 14978, 15642, 15728 }, { 16102, 14564, 14979, 15643, 15729 }, { 16103, 14565, 14980, 15644, 15730 }, { 16100, 14562, 14977, 15641, 15727 } },  -- Morrigan
}
local LATER = {}   -- item id -> ids of the later tiers and the finished piece
for _, chain in ipairs(VNM_CHAINS) do
    for slot = 1, 5 do
        for t = 1, 3 do
            local later = {}
            for u = t + 1, 4 do later[#later + 1] = chain[u][slot] end
            LATER[chain[t][slot]] = later
        end
    end
end


local SKY2 = {
    { god = 'Byakko', portal = 7,  ki = "Byakko's Pride" },
    { god = 'Genbu',  portal = 10, ki = "Genbu's Honor" },
    { god = 'Seiryu', portal = 13, ki = "Seiryu's Nobility" },
    { god = 'Suzaku', portal = 4,  ki = "Suzaku's Benefaction" },
    { god = 'Kirin',  portal = 15 },
}


local counts, owned_ids, owned_names, scanned_at = {}, {}, {}, -100
local function scan()
    if L.t - scanned_at < 2 then return end
    scanned_at = L.t
    local wanted = {}
    for _, god in ipairs(GODS) do
        for _, item in ipairs(god.items) do
            wanted[item.id] = 0
            if item.needs then wanted[item.needs.id] = 0 end
        end
    end
    local ids, names = {}, {}
    for bag = 0, 16 do
        local ok, c = pcall(vana.game.container, bag)
        if ok and c then
            for slot = 1, 80 do
                local it = c[slot]
                if it and it.id and it.id ~= 0 and it.id ~= 65535 then
                    if wanted[it.id] then wanted[it.id] = wanted[it.id] + (it.count or 1) end
                    ids[it.id] = true
                    local okr, row = pcall(function () return vana.gamedata.items[it.id] end)
                    if okr and row then
                        if row.name then names[row.name:lower()] = true end
                        local full = row.log_name_singular or row.log_name
                        if full and full ~= '' then names[full:lower()] = true end
                    end
                end
            end
        end
    end
    counts, owned_ids, owned_names = wanted, ids, names
end

local function marks()
    if not cfg_ref then return {} end
    cfg_ref.sky_marks = cfg_ref.sky_marks or {}
    return cfg_ref.sky_marks
end
local function owns(d)
    local key = d.name:lower()
    if (d.id and owned_ids[d.id]) or owned_names[key] then return true, nil end
    for _, later in ipairs(d.id and LATER[d.id] or {}) do if owned_ids[later] then return true, 'upgraded' end end
    for n in pairs(owned_names) do if n:sub(1, #key + 2) == key .. ' +' then return true, 'upgraded' end end
    if marks()[key] == true then return true, 'marked' end
    return false, nil
end

local function C(hex) return L.rgba(hex) end
local function draw_item(item, indent, is_sub)
    local have = counts[item.id] or 0
    local x = (imgui.GetCursorPosX() or 0) + S(indent)
    imgui.SetCursorPosX(x)
    imgui.TextColored(C(have > 0 and P.ok or P.dim), (is_sub and 'needs ' or '') .. item.name)
    imgui.SameLine(S(250))
    imgui.TextColored(C(have > 0 and P.ok or P.dim), ('x%d'):format(have))
    imgui.SameLine(S(295))
    imgui.TextColored(C(P.dim), (item.from:gsub('%%', '%%%%')))
end
local function draw_drops(title, list, w)
    local have = 0
    for _, d in ipairs(list) do if owns(d) then have = have + 1 end end
    imgui.TextColored(C(P.gold2), ('%s  (%d / %d)'):format(title, have, #list))
    local per = 3
    local bw = math.floor((w - S(24) - (per - 1) * S(4)) / per)
    for i, d in ipairs(list) do
        local own, how = owns(d)
        if (i - 1) % per ~= 0 then imgui.SameLine(0, S(4)) end
        imgui.PushStyleColor(21, C(own and '#296B29' or '#732121'))
        imgui.PushStyleColor(22, C(own and '#338533' or '#8C2929'))
        local label = d.name .. ((how == 'upgraded') and '  (up)' or ((how == 'marked') and '  *' or ''))
        imgui.Button(label .. '##ocsky_' .. title .. i, { bw, S(24) })
        imgui.PopStyleColor(2)
        if imgui.IsItemHovered() then
            if how == 'upgraded' then imgui.SetTooltip(d.name .. ' - you have the upgraded version')
            elseif how == 'marked' then imgui.SetTooltip(d.name .. ' - marked as owned (right-click to unmark)')
            else imgui.SetTooltip(d.name .. (own and ' - you have this' or ' - you do not have this\nRight-click if you have it (e.g. upgraded into something else).')) end
            if imgui.IsMouseClicked(1) and (how == 'marked' or not own) then
                local m, key = marks(), d.name:lower()
                m[key] = (m[key] ~= true) and true or nil
                T.dirty = true
            end
        end
    end
end

-- the server's !pops answer: "=== Sky 2.0 ===", then "(bullet) Escha-Suzaku (star)" lines
local ask_method, waiting_since, pops, capture, capture_until, asked_at = 'packet', nil, nil, nil, 0, -1000
local ASK_EVERY = 60
local function clean(text)
    local out, i = {}, 1
    while i <= #text do
        local b, b2 = text:byte(i), text:byte(i + 1)
        if b == 0x1E or b == 0x1F or b == 0x7F then i = i + 2
        elseif b == 0x81 and b2 == 0x9C then out[#out + 1] = 'O' i = i + 2
        elseif b == 0x81 and b2 == 0x7E then out[#out + 1] = 'X' i = i + 2
        elseif b == 0x81 and b2 == 0x9A then out[#out + 1] = '*' i = i + 2
        elseif b == 0xE2 and b2 == 0x97 and text:byte(i + 2) == 0x8F then out[#out + 1] = 'O' i = i + 3
        elseif b == 0xC3 and b2 == 0x97 then out[#out + 1] = 'X' i = i + 2
        elseif b == 0xE2 and b2 == 0x98 and text:byte(i + 2) == 0x85 then out[#out + 1] = '*' i = i + 3
        elseif b >= 0x80 then i = i + 2
        elseif b < 0x20 then i = i + 1
        else out[#out + 1] = string.char(b) i = i + 1 end
    end
    return table.concat(out)
end
local function finish_capture()
    if capture and #capture.sections > 0 then capture.at = os.time() pops = capture waiting_since = nil end
    capture = nil
end
function T.on_text(mode, msg, raw)
    local text = clean(raw or msg or '')
    if capture and L.t > capture_until then finish_capture() end
    local title = text:match('^%s*===%s*(.-)%s*===%s*$')
    if title then
        capture = capture or { sections = {} }
        capture.sections[#capture.sections + 1] = { title = title, notes = {}, entries = {} }
    elseif capture then
        local sec = capture.sections[#capture.sections]
        local mark, name = text:match('^%s*([OX])%s+(.-)%s*$')
        if mark then
            local ki = name:find('%*') ~= nil
            name = name:gsub('%*', ''):gsub('%s+$', '')
            sec.entries[#sec.entries + 1] = { name = name, ready = mark == 'O', ki = ki }
        elseif text:match('^%s*%(') then sec.notes[#sec.notes + 1] = text
        elseif not text:match('^%s*$') then return false end
    else
        return false
    end
    capture_until = L.t + 2
    return (L.t - asked_at) < 10
end
local POPS = string.char(0xB5, 0x08, 0x81, 0x01, 0x00, 0x00, 0x21, 0x70, 0x6F, 0x70, 0x73, 0x00, 0x00, 0x00, 0x00, 0x00)
local function send_pops()
    asked_at, waiting_since = L.t, L.t
    if ask_method == 'packet' then pcall(function (...) return vana.packets.inject(...) end, false, 0xB5, POPS)
    else pcall(vana.chat.run, '/say !pops') end
end
local function ask_if_due()
    if waiting_since and L.t - waiting_since > 6 then
        waiting_since = nil
        if ask_method == 'packet' then ask_method = 'command' send_pops() return end
    end
    if L.t - asked_at < ASK_EVERY then return end
    send_pops()
end
local function pops_section(match)
    if not pops then return nil end
    for _, sec in ipairs(pops.sections) do if sec.title:lower():find(match, 1, true) then return sec end end
    return nil
end
local function pops_age(id)
    if imgui.Button('Refresh (!pops)##ocsky_ref' .. id) then send_pops() end
    imgui.SameLine(0, S(12))
    if waiting_since then imgui.TextColored(C(P.warn), 'Asking the server...')
    elseif not pops then imgui.TextColored(C(P.dim), 'No answer yet - press Refresh.')
    else
        local ago = os.time() - pops.at
        imgui.TextColored(C(P.dim), ('%s  -  updates again in %ds.'):format(ago < 60 and 'Updated just now' or ('Updated %dm ago'):format(math.floor(ago / 60)),
            math.max(0, math.floor(ASK_EVERY - (L.t - asked_at)))))
    end
end

local page = 'sky'
local function tab(id, label)
    imgui.PushStyleColor(21, C(page == id and P.accent or P.glass))
    if imgui.Button(label .. '##ocsky_tab' .. id) then page = id end
    imgui.PopStyleColor(1)
    imgui.SameLine(0, S(6))
end

local function draw_sky(w)
    for _, god in ipairs(GODS) do
        local ready = 0
        for _, item in ipairs(god.items) do if (counts[item.id] or 0) > 0 then ready = ready + 1 end end
        local label = ready == #god.items and (god.name .. '  -  READY to pop') or ('%s  -  %d / %d'):format(god.name, ready, #god.items)
        if imgui.CollapsingHeader(label .. '##ocsky_g' .. god.name) then
            for _, item in ipairs(god.items) do
                draw_item(item, 4, false)
                if item.needs then draw_item(item.needs, 28, true) end
            end
            imgui.TextColored(C(P.dim), god.spawn)
            if DROPS[god.name] then imgui.Spacing() draw_drops(god.name .. ' drops', DROPS[god.name].sky, w) end
        end
    end
    imgui.TextColored(C(P.dim), '(Every bag is counted. Public CatsEyeXI server data - the live server can differ.)')
end
local function draw_sky2(w)
    ask_if_due()
    pops_age('s2')
    imgui.PushTextWrapPos(0)
    imgui.TextColored(C(P.dim), "Trade 25 of the god's Scraps to Dremi (Escha - Ru'Aun H-11), then use its Beacon on the island. Beating a god gives its key item; all four open Kirin.")
    imgui.PopTextWrapPos()
    local sec = pops_section('sky 2.0')
    local have_ki = {}
    if sec then
        for _, g in ipairs(SKY2) do
            for _, en in ipairs(sec.entries) do if g.ki and en.ki and en.name:lower():find(g.god:lower(), 1, true) then have_ki[g.god] = true end end
        end
    end
    local function ki_line(name, have)
        if not sec then imgui.TextColored(C(P.dim), '?  ' .. name)
        else imgui.TextColored(C(have and P.ok or P.danger), (have and 'Have  ' or 'Need  ') .. name) end
    end
    for _, g in ipairs(SKY2) do
        local entry = nil
        if sec then for _, en in ipairs(sec.entries) do if en.name:lower():find(g.god:lower(), 1, true) then entry = en end end end
        local state = not entry and '' or (entry.ready and '  -  can pop' or '  -  cannot pop yet')
        if imgui.CollapsingHeader(('%s (Portal #%d)%s%s##ocsky2_%s'):format(g.god, g.portal, state, (entry and entry.ki) and '  *' or '', g.god)) then
            if not entry then imgui.TextColored(C(P.dim), 'Pop status: waiting for !pops')
            else imgui.TextColored(C(entry.ready and P.ok or P.danger), entry.ready and 'You can pop it now.' or 'You cannot pop it yet.') end
            if g.ki then
                imgui.TextColored(C(P.dim), 'Beating it gives:')
                ki_line(g.ki, have_ki[g.god])
            else
                local got = 0
                for _, k in ipairs(SKY2) do if k.ki and have_ki[k.god] then got = got + 1 end end
                imgui.TextColored(C(P.dim), ('Needs all four key items  (%d / 4)'):format(got))
                for _, k in ipairs(SKY2) do if k.ki then ki_line(k.ki, have_ki[k.god]) end end
            end
            if DROPS[g.god] and DROPS[g.god].sky2 then imgui.Spacing() draw_drops(g.god .. ' (Sky 2.0) drops', DROPS[g.god].sky2, w) end
        end
    end
end
local function draw_pops()
    ask_if_due()
    pops_age('p')
    if not pops then return end
    for _, sec in ipairs(pops.sections) do
        local ready = 0
        for _, en in ipairs(sec.entries) do if en.ready then ready = ready + 1 end end
        if imgui.CollapsingHeader(('%s  (%d / %d can pop)##ocpops_%s'):format(sec.title, ready, #sec.entries, sec.title)) then
            for _, note in ipairs(sec.notes) do
                imgui.PushTextWrapPos(0)
                imgui.TextColored(C(P.dim), (note:gsub('%%', '%%%%')))
                imgui.PopTextWrapPos()
            end
            for _, en in ipairs(sec.entries) do
                imgui.TextColored(C(en.ready and P.ok or P.danger), (en.ready and 'O  ' or 'X  ') .. en.name:gsub('%%', '%%%%'))
                if en.ki then imgui.SameLine(0, S(8)) imgui.TextColored(C(P.gold2), '* key item') end
            end
        end
    end
end

function T.widgets(cfg, w, h, sub)
    cfg_ref = cfg
    scan()
    if sub == 'Sky 2.0' then page = 'sky2' elseif sub == 'Pops' then page = 'pops' elseif sub == 'Sky' then page = 'sky'
    else
        tab('sky', 'Sky gods')
        tab('sky2', 'Sky 2.0')
        tab('pops', 'Pops (!pops)')
        imgui.NewLine()
        imgui.Separator()
    end
    if page == 'sky' then draw_sky(w) elseif page == 'sky2' then draw_sky2(w) else draw_pops() end
end
function T.tick(cfg) cfg_ref = cfg end

return T
