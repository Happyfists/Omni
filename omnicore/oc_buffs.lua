-------------------------------------------------------------------------------
-- Omni Core: buffs and debuffs beside the party list
--   Each member's row of the game's party list ('partywin') gets their buffs and debuffs to its LEFT, newest nearest
--   the name; debuffs edged red. Yours come from vana.game.player().buffs, the others' from the server's party-buff
--   packet (0x076, the last one VanaCore kept). Icons are the game's own (the resource manager's status icons).
--   Written for Omni Core (no other addon's code).
-------------------------------------------------------------------------------

local L = require('oc_look')
local imgui = vana.imgui
local ffi = require('ffi')
local OC_RELEASE_T = require('ffi').typeof('unsigned long (__stdcall *)(void*)')   -- (made once: see oc_chat)
local OC_GETICON_T = require('ffi').typeof('void* (__thiscall *)(void*, uint16_t)')
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local U = {}
local st = { at = -9, rows = {}, party = {}, pk_at = nil }
U.st = st

-- debuffs (edged red): status ids
local DEBUFF = {}
for _, r in ipairs({ { 1, 23 }, { 28, 31 }, { 128, 149 }, { 155, 156 }, { 167, 177 }, { 186, 194 }, { 223, 223 },
                     { 259, 264 }, { 298, 299 }, { 391, 400 }, { 404, 404 }, { 448, 452 }, { 540, 567 }, { 572, 572 } }) do
    for id = r[1], r[2] do DEBUFF[id] = true end
end

-------------------------------------------------------------------------------
-- Icons: the game's status icons (resource manager, its 13th method: GetStatusIconByIndex) made into textures once
-------------------------------------------------------------------------------

pcall(ffi.cdef, 'long __stdcall D3DXCreateTextureFromFileInMemory(void* device, const void* data, uint32_t size, void** texture);')
pcall(ffi.cdef, [[
    typedef struct {
        uint16_t Index; uint16_t Id; uint8_t CanCancel; uint8_t HideTimer; const char* Description[3];
        uint32_t ImageSize; uint8_t ImageType; uint8_t ImageName[0x10]; uint8_t Bitmap[0x156A];
    } oc_StatusIcon;
]])
local icons = { tex = {}, holders = {}, failed = {}, device = nil, res = nil }

local function icon(id)
    local t = icons.tex[id]
    if t ~= nil then return t end
    -- (a try that failed - the game busy loading after a zone, say - is tried again a few seconds later)
    local f = icons.failed[id]
    if f and L.t - f < 3 then return nil end
    icons.failed[id] = L.t
    local ok = pcall(function ()
        -- the device and the resource manager asked for each time (a pointer kept from before a zone can go stale)
        icons.device = vana.ashita.object('device')
        icons.res = vana.ashita.object('resources')
        if icons.device == nil or icons.res == nil then return end
        local res = ffi.cast('void*', icons.res)
        local vt = ffi.cast('void***', res)[0]
        local get = ffi.cast(OC_GETICON_T, vt[12])
        local p = get(res, id)
        if p == nil then return end
        local si = ffi.cast('oc_StatusIcon*', p)
        local n = math.min(tonumber(si.ImageSize) or 0, ffi.sizeof(si.Bitmap))
        if n <= 0 then return end
        local holder = ffi.new('void*[1]')
        if ffi.C.D3DXCreateTextureFromFileInMemory(ffi.cast('void*', icons.device), si.Bitmap, n, holder) == 0 and holder[0] ~= nil then
            icons.holders[id], icons.tex[id], icons.failed[id] = holder, holder[0], nil
        end
    end)
    return icons.tex[id]
end

U.icon = icon

-- 0.19.23: a status icon without the game's black frame: the picture's edge (2 of its 32 pixels each side) left out and
-- its corners rounded, so it sits straight on the screen
local CUT = 3.5 / 32 -- (0.19.31: 3.5 of the 32 pixels; 2 still left a dark edge)
function U.draw_icon(dl, tex, x0, y0, x1, y1, col, round)
    local uv0, uv1 = { CUT, CUT }, { 1 - CUT, 1 - CUT }
    if not pcall(function () dl:AddImageRounded(tex, { x0, y0 }, { x1, y1 }, uv0, uv1, col, round or ((x1 - x0) * 0.3)) end) then
        dl:AddImage(tex, { x0, y0 }, { x1, y1 }, uv0, uv1, col)
    end
end

function U.release()
    for _, holder in pairs(icons.holders) do
        if holder[0] ~= nil then
            pcall(function ()
                local vtable = ffi.cast('void***', holder[0])[0]
                ffi.cast(OC_RELEASE_T, vtable[2])(holder[0])
            end)
            holder[0] = nil
        end
    end
    icons.tex, icons.holders, icons.failed = {}, {}, {}
end

local function buff_name(id)
    local ok, row = pcall(function () return vana.gamedata.status_effects[id] end)
    if ok and type(row) == 'table' then return row.name or row.en or row.english or ('Status ' .. id) end
    return 'Status ' .. id
end
U.buff_name = buff_name

-------------------------------------------------------------------------------
-- 0.19.26: what an effect does (hover), and cancelling your own (right-click), as the game's Cancel does
-------------------------------------------------------------------------------
-- by the effect's name (lower case; the first that its name starts with): what it does, the numbers at level 75
local EFFECTS = {
    { 'refresh', 'Restores MP every 3 s (Refresh +3 per tick, Refresh II +6)' },
    { 'regen', 'Restores HP every 3 s (Regen +5 per tick, II +12, III +20)' },
    { 'protect', 'Defense up' }, { 'shell', 'Magic damage taken down' },
    { 'haste', 'Attack speed and recast times faster (Haste about 15 percent)' },
    { 'flurry', 'Ranged attack delay shorter' },
    { 'ballad', 'Restores MP every 3 s (Mage\'s Ballad +1 per tick, II +2, more with instruments)' },
    { 'paeon', 'Restores HP every 3 s (+1 to +4 per tick by the song\'s tier)' },
    { 'minuet', 'Attack up' }, { 'march', 'Attack speed up (Advancing March about 10 percent, Victory March about 16 percent)' },
    { 'madrigal', 'Accuracy up' }, { 'minne', 'Defense up' }, { 'mambo', 'Evasion up' }, { 'prelude', 'Ranged accuracy up' },
    { 'etude', 'A stat up (STR, DEX, VIT, AGI, INT, MND or CHR by the song)' },
    { 'carol', 'Resistance to one element up' }, { 'hymnus', 'Raises you when you are KO\'d' },
    { 'mazurka', 'Movement speed up' }, { 'scherzo', 'Lessens damage from a very heavy hit' },
    { 'threnody', 'Resistance to one element down' }, { 'elegy', 'Attack speed down' },
    { 'requiem', 'Loses HP every 3 s' }, { 'lullaby', 'Asleep - any damage wakes it' },
    { 'signet', 'Defense and evasion up; crystals from monsters (Conquest Signet)' },
    { 'sanction', 'Bonuses in the Near East (Sanction: regen, refresh or food duration by choice)' },
    { 'sigil', 'Bonuses in the past (Sigil: regen, refresh, food duration by choice)' },
    { 'ionis', 'Bonuses in Adoulin (Ionis)' },
    { 'reraise', 'Raises you when you are KO\'d' }, { 'stoneskin', 'Absorbs damage until it is used up' },
    { 'blink', 'Shadows that take attacks for you' }, { 'copy image', 'Utsusemi shadows: each takes one attack for you' },
    { 'phalanx', 'Physical damage taken down by a fixed amount each hit' },
    { 'aquaveil', 'Spells less likely to be interrupted' }, { 'sneak', 'Monsters can\'t hear you' },
    { 'invisible', 'Monsters can\'t see you' }, { 'deodorize', 'Monsters can\'t smell you' },
    { 'food', 'A meal\'s stats' }, { 'dedication', 'Experience points up' }, { 'commitment', 'Capacity points up' },
    { 'enfire', 'Fire damage added to your hits' }, { 'enblizzard', 'Ice damage added to your hits' },
    { 'enaero', 'Wind damage added to your hits' }, { 'enstone', 'Earth damage added to your hits' },
    { 'enthunder', 'Lightning damage added to your hits' }, { 'enwater', 'Water damage added to your hits' },
    { 'barfire', 'Fire resistance up' }, { 'barblizzard', 'Ice resistance up' }, { 'baraero', 'Wind resistance up' },
    { 'barstone', 'Earth resistance up' }, { 'barthunder', 'Lightning resistance up' }, { 'barwater', 'Water resistance up' },
    { 'auspice', 'Subtle Blow up; adds light damage to hits' }, { 'afflatus solace', 'Cures give Stoneskin' },
    { 'afflatus misery', 'Banish and Auspice stronger when hurt' }, { 'sublimation', 'Stores MP from your HP' },
    { 'composure', 'Enhancing spells on yourself last much longer' }, { 'convert', 'HP and MP swapped' },
    { 'berserk', 'Attack up, defense down' }, { 'defender', 'Defense up, attack down' }, { 'aggressor', 'Accuracy up, evasion down' },
    { 'warcry', 'Attack up (party)' }, { 'focus', 'Accuracy up' }, { 'dodge', 'Evasion up' }, { 'counterstance', 'Counter rate up, defense down' },
    { 'boost', 'Next attack stronger' }, { 'sneak attack', 'Next hit from behind is critical' },
    { 'trick attack', 'Next hit\'s enmity goes to the party member in front' },
    { 'hasso', 'STR, accuracy and attack speed up (two-handed)' }, { 'seigan', 'Counter with Third Eye; defense up (two-handed)' },
    { 'third eye', 'Avoids one attack' }, { 'last resort', 'Attack up, defense down' }, { 'souleater', 'Uses HP for more damage' },
    { 'sentinel', 'Physical damage taken down, enmity up' }, { 'rampart', 'Magic damage taken down (party)' },
    { 'cover', 'Takes attacks for the member behind you' }, { 'divine seal', 'Next cure doubled' },
    { 'elemental seal', 'Next spell lands more often' }, { 'saboteur', 'Next enfeeble stronger' },
    { 'chainspell', 'Casts with no wait' }, { 'manafont', 'Spells cost no MP' }, { 'hundred fists', 'Attacks very fast' },
    { 'mighty strikes', 'Every hit critical' }, { 'perfect dodge', 'Avoids all physical attacks' },
    { 'invincible', 'Physical damage taken nullified' }, { 'blood weapon', 'Hits drain HP' },
    { 'paralysis', 'Sometimes unable to act' }, { 'paralyze', 'Sometimes unable to act' },
    { 'slow', 'Attack speed down' }, { 'blindness', 'Accuracy down' }, { 'silence', 'Unable to cast spells' },
    { 'poison', 'Loses HP every 3 s' }, { 'bind', 'Unable to move' }, { 'gravity', 'Moves slower, evasion down' },
    { 'weight', 'Moves slower, evasion down' }, { 'sleep', 'Asleep - any damage wakes it' },
    { 'dia', 'Defense down; loses HP every 3 s' }, { 'bio', 'Attack down; loses HP every 3 s' },
    { 'burn', 'Loses HP every 3 s; INT down' }, { 'frost', 'Loses HP every 3 s; AGI down' },
    { 'choke', 'Loses HP every 3 s; VIT down' }, { 'rasp', 'Loses HP every 3 s; DEX down' },
    { 'shock', 'Loses HP every 3 s; MND down' }, { 'drown', 'Loses HP every 3 s; STR down' },
    { 'doom', 'KO\'d when the count reaches 0 (Holy Water / Cursna)' }, { 'curse', 'Max HP and MP down, slower' },
    { 'plague', 'Loses MP and TP over time' }, { 'disease', 'HP and MP can\'t be restored by magic or rest' },
    { 'petrification', 'Turned to stone - unable to act' }, { 'amnesia', 'Unable to use abilities or weapon skills' },
    { 'addle', 'Casting slower, spells cost more' }, { 'terror', 'Unable to act' }, { 'charm', 'Fighting for the enemy' },
    { 'stun', 'Unable to act' }, { 'flash', 'Accuracy greatly down' }, { 'max hp down', 'Max HP down' },
    { 'max mp down', 'Max MP down' }, { 'weakness', 'All stats down after being raised' },
    { 'level restriction', 'Your level is capped' }, { 'battlefield', 'In a battlefield' },
    { 'evasion down', 'Evasion down' }, { 'defense down', 'Defense down' }, { 'attack down', 'Attack down' },
    { 'accuracy down', 'Accuracy down' }, { 'magic def. down', 'Magic defense down' }, { 'magic acc. down', 'Magic accuracy down' },
    { 'magic atk. down', 'Magic attack down' }, { 'magic evasion down', 'Magic evasion down' },
    { 'str down', 'STR down' }, { 'dex down', 'DEX down' }, { 'vit down', 'VIT down' }, { 'agi down', 'AGI down' },
    { 'int down', 'INT down' }, { 'mnd down', 'MND down' }, { 'chr down', 'CHR down' },
    { 'kaustra', 'Loses HP every 3 s' }, { 'helix', 'Loses HP every 3 s' },
}
local function game_description(id)
    local out = nil
    pcall(function ()
        icons.res = icons.res or vana.ashita.object('resources')
        if icons.res == nil then return end
        local res = ffi.cast('void*', icons.res)
        local vt = ffi.cast('void***', res)[0]
        local p = ffi.cast(OC_GETICON_T, vt[12])(res, id)
        if p == nil then return end
        local si = ffi.cast('oc_StatusIcon*', p)
        for _, k in ipairs({ 1, 0, 2 }) do
            local d = si.Description[k]
            if d ~= nil then
                local t = ffi.string(d)
                if t:match('%a') and not t:find('[\128-\255]') then out = t break end
            end
        end
    end)
    return out
end
local effect_cache = {}
function U.effect_text(id)
    if effect_cache[id] ~= nil then return effect_cache[id] or nil end
    local nm = (buff_name(id) or ''):lower()
    local t = nil
    for _, e in ipairs(EFFECTS) do if nm:sub(1, #e[1]) == e[1] then t = e[2] break end end
    t = t or game_description(id)
    effect_cache[id] = t or false
    return t
end
function U.can_cancel(id)
    local ok, row = pcall(function () return vana.gamedata.status_effects[id] end)
    if ok and type(row) == 'table' and type(row.flag_names) == 'table' then
        for _, f in ipairs(row.flag_names) do if f == 'no_cancel' then return false end end
    end
    return true
end
-- the game's own "cancel this effect" (0x0F1: the status id)
function U.cancel(id)
    local lo, hi = id % 256, math.floor(id / 256) % 256
    return pcall(function (...) return vana.packets.inject(...) end, false, 0x0F1, string.char(0xF1, 0x04, 0, 0, lo, hi, 0, 0))
end

-------------------------------------------------------------------------------
-- Who has what
-------------------------------------------------------------------------------

local function u32le(s, i)
    local a, b, c, d = s:byte(i, i + 3)
    return (a or 0) + (b or 0) * 256 + (c or 0) * 65536 + (d or 0) * 16777216
end

-- the server's party buffs: up to 5 members (not you), 0x30 bytes each from 0x04: id, index, the high bits (2 per
-- buff, 4 to a byte, low first) and the 32 buffs' low bytes
local function read_packet()
    local ok, data, at = pcall(function (...) return vana.packets.last(...) end, true, 0x076)
    if not ok or type(data) ~= 'string' or #data < 0x04 + 0x30 then return end
    if at ~= nil and at == st.pk_at then return end
    st.pk_at = at
    local t = {}
    for i = 0, 4 do
        local off = 0x04 + 0x30 * i + 1
        if off + 0x2F > #data then break end
        local id = u32le(data, off)
        if id ~= 0 then
            local list = {}
            for j = 0, 31 do
                local low = data:byte(off + 0x10 + j) or 255
                local hb = data:byte(off + 0x08 + math.floor(j / 4)) or 0
                local high = math.floor(hb / (4 ^ (j % 4))) % 4
                local b = low + 256 * high
                if not (low == 255 and high == 0) and b ~= 0 then list[#list + 1] = b end
            end
            t[id] = list
        end
    end
    st.party = t
end

-- a party member's buffs (server id), from the last 0x076 (0.19.24: for the target bar)
function U.party_of(id)
    pcall(read_packet)
    return st.party and st.party[id] or nil
end

local function my_buffs()
    local list = {}
    local ok, p = pcall(vana.game.player)
    if ok and p and type(p.buffs) == 'table' then
        for i = 0, 32 do
            local b = p.buffs[i]
            if type(b) == 'number' and b > 0 and b ~= 255 and b < 1024 then list[#list + 1] = b end
        end
    end
    return list
end

-- the party list's rows on the screen: { y, h, name } from its lines (names as the window draws them, maybe cut short)
local function rows_of(win, members)
    local out = {}
    local lines = type(win.lines) == 'table' and win.lines or {}
    for i, m in ipairs(members) do
        local name = m.name
        local best
        for _, ln in ipairs(lines) do
            local t = type(ln) == 'table' and tostring(ln.text or ''):gsub('%W+$', '') or ''
            if #t >= 3 and name:sub(1, #t) == t and (ln.y or 0) > 0 then best = ln break end
        end
        if best then out[#out + 1] = { y = best.y, h = best.h or S(16), m = m } end
    end
    -- each member's block: from its name down to the next member's (the last one as tall as the one above it)
    table.sort(out, function (a, b) return a.y < b.y end)
    for i, r in ipairs(out) do
        local nxt = out[i + 1]
        r.pitch = nxt and (nxt.y - r.y) or (out[i - 1] and out[i - 1].pitch) or (r.h * 2)
    end
    return out
end

-------------------------------------------------------------------------------
-- Drawing
-------------------------------------------------------------------------------

function U.draw(cfg)
    if cfg.party_buffs == false then return end
    -- Omni Core's own party list (oc_party) when it's up: its cards' rows; else the game's party list
    local win
    if U.ext and #U.ext > 0 then
        win = { x = U.ext[1].x }
        if L.t - st.at > 0.25 then
            st.at = L.t
            pcall(read_packet)
            st.mine = my_buffs()
        end
        st.rows = U.ext
    else
    local okw
    okw, win = pcall(vana.gameui.window, 'partywin')
    if not okw or type(win) ~= 'table' or win.hidden or not win.x then return end
    if L.t - st.at > 0.25 then
        st.at = L.t
        pcall(read_packet)
        local okp, party = pcall(vana.game.party)
        local members = {}
        if okp and party and party.members then
            for i = 1, 6 do
                local m = party.members[i]
                if m and m.active and m.name and m.name ~= '' then members[#members + 1] = { name = m.name, id = m.id, me = i == 1 } end
            end
        end
        st.rows = rows_of(win, members)
        -- (rows not found among its lines: spread over the window, one per member)
        if #st.rows == 0 and #members > 0 and (win.h or 0) > 0 then
            local rh = win.h / #members
            for i, m in ipairs(members) do st.rows[i] = { y = win.y + (i - 1) * rh, h = rh, pitch = rh, m = m } end
        end
        st.mine = my_buffs()
    end
    end
    if #st.rows == 0 then return end

    -- the icons: one line per member, never taller than the member's own block (a little under its height)
    local pitch = st.rows[1].pitch or S(20)
    for _, r in ipairs(st.rows) do pitch = math.min(pitch, r.pitch or pitch) end
    -- two rows of icons a member when there are many: each row a little under half the card's height
    local gap = S(1)
    -- one row: as tall as the member's row allows (at least 15 px); two rows only when a member has more than a row's worth
    local most = 0
    for _, r in ipairs(st.rows) do
        local l = r.m.me and st.mine or (r.m.id and st.party[r.m.id]) or {}
        most = math.max(most, #l)
    end
    local cap = S(cfg.party_buff_size or 20)
    local size
    if most <= (cfg.party_buff_row or 10) then
        size = math.floor(math.max(S(15), math.min(cap, pitch * 0.92)))
    else
        size = math.floor(math.max(S(11), math.min(cap, (pitch * 0.96 - gap) / 2)))
    end
    local perrow = cfg.party_buff_row or 10
    local maxn = math.min(cfg.party_buff_max or 20, perrow * 2)
    local right = win.x - S(6)
    local sw, sh = vana.ui.screen()
    local top = st.rows[1].y - size
    local last = st.rows[#st.rows]
    local bottom = last.y + (last.pitch or last.h) + size
    local width = (size + gap) * perrow + S(8)
    -- (a few px past the last icon on each side: its edge line isn't cut off)
    imgui.SetNextWindowPos({ math.max(0, right - width), math.max(0, top) }, 1)
    imgui.SetNextWindowSize({ width + S(4), bottom - top }, 1)
    if imgui.Begin('##omnicore_buffs', nil, 1 + 2 + 8 + 16 + 32 + 128 + 256 + 512 + 4096 + 65536) then
        local dl = imgui.GetWindowDrawList()
        local mx, my = imgui.GetMousePos()
        local tip = nil
        pcall(function ()
            for _, row in ipairs(st.rows) do
                local list = row.m.me and st.mine or (row.m.id and st.party[row.m.id]) or {}
                local cy = row.y + (row.pitch or row.h) / 2 -- (the middle of the member's block: name and bars)
                local shown = math.min(#list, maxn)
                local two = shown > perrow
                local n = 0
                -- newest nearest the name: the list's end first
                for k = #list, 1, -1 do
                    if n >= maxn then break end
                    local id = list[k]
                    -- first row right to left, then the second under it; one row sits in the middle
                    local r_, c_ = math.floor(n / perrow), n % perrow
                    local x = right - c_ * (size + gap)
                    local y0 = two and (cy - size - gap / 2 + r_ * (size + gap)) or (cy - size / 2)
                    local x0 = x - size
                    local bad = DEBUFF[id]
                    dl:AddRectFilled({ x0, y0 }, { x, y0 + size }, u32(P.well, 0.75), S(2))
                    local tex = icon(id)
                    if tex then
                        U.draw_icon(dl, tex, x0, y0, x, y0 + size, u32('#FFFFFF', 1))
                    else
                        L.text_center(dl, x0, cy, size, tostring(id), P.dim, F.text, 9)
                    end
                    dl:AddRect({ x0, y0 }, { x, y0 + size }, u32(bad and '#FF4D4D' or '#4DE37A', 1), S(2), 240, S(1.5)) -- (green: a buff, red: a debuff)
                    if mx >= x0 and mx <= x and my >= y0 and my <= y0 + size then tip = buff_name(id) .. (bad and '  (debuff)' or '') end
                    n = n + 1
                end
            end
        end)
        if tip then L.tooltip(tip) end
    end
    imgui.End()
end

return U
