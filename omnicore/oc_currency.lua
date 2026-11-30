-------------------------------------------------------------------------------
-- Omni Core tool: Currencies (ported from omni's omni_currency.lua)
--   The balances from the game's own Status > Currencies menu. The server sends them in one packet (0x113) when
--   asked (0x10F, the same request the game makes when you open the menu). Field positions follow the packet layout
--   documented by the Windower project (fields.lua, "Currency Info").
-------------------------------------------------------------------------------

local L = require('oc_look')
local imgui = vana.imgui
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local T = { id = 'currency', name = 'Currency', icon = 'coins' }

-- { group, label, offset in the packet, size in bytes }
local FIELDS = {
    { 'Conquest', "Conquest Points (San d'Oria)", 0x04, 4 }, { 'Conquest', 'Conquest Points (Bastok)', 0x08, 4 },
    { 'Conquest', 'Conquest Points (Windurst)', 0x0C, 4 },
    { 'Seals & Crests', "Beastmen's Seals", 0x10, 2 }, { 'Seals & Crests', "Kindred's Seals", 0x12, 2 },
    { 'Seals & Crests', "Kindred's Crests", 0x14, 2 }, { 'Seals & Crests', "High Kindred's Crests", 0x16, 2 },
    { 'Seals & Crests', "Sacred Kindred's Crests", 0x18, 2 },
    { 'Battle', 'Ancient Beastcoins', 0x1A, 2 }, { 'Battle', 'Valor Points', 0x1C, 2 }, { 'Battle', 'Scylds', 0x1E, 2 },
    { 'Battle', 'Ballista Points', 0x50, 4 }, { 'Battle', 'Legion Points', 0x70, 4 },
    { 'Guild Points', 'Fishing', 0x20, 4 }, { 'Guild Points', 'Woodworking', 0x24, 4 }, { 'Guild Points', 'Smithing', 0x28, 4 },
    { 'Guild Points', 'Goldsmithing', 0x2C, 4 }, { 'Guild Points', 'Weaving', 0x30, 4 }, { 'Guild Points', 'Leathercraft', 0x34, 4 },
    { 'Guild Points', 'Bonecraft', 0x38, 4 }, { 'Guild Points', 'Alchemy', 0x3C, 4 }, { 'Guild Points', 'Cooking', 0x40, 4 },
    { 'Aht Urhgan', 'Imperial Standing', 0x7C, 4 }, { 'Aht Urhgan', 'Assault Pts (Leujaoam)', 0x80, 4 },
    { 'Aht Urhgan', 'Assault Pts (Mamool Ja)', 0x84, 4 }, { 'Aht Urhgan', 'Assault Pts (Lebros)', 0x88, 4 },
    { 'Aht Urhgan', 'Assault Pts (Periqia)', 0x8C, 4 }, { 'Aht Urhgan', 'Assault Pts (Ilrusi)', 0x90, 4 },
    { 'Aht Urhgan', 'Nyzul Isle Tokens', 0x94, 4 }, { 'Aht Urhgan', 'Zeni', 0x98, 4 }, { 'Aht Urhgan', 'Jettons', 0x9C, 4 },
    { 'Aht Urhgan', 'Therion Ichor', 0xA0, 4 },
    { 'Other', 'Allied Notes', 0xA4, 4 }, { 'Other', 'Cinders', 0x44, 4 }, { 'Other', 'Fellow Points', 0x54, 4 },
    { 'Other', "Chocobucks (San d'Oria)", 0x58, 2 }, { 'Other', 'Chocobucks (Bastok)', 0x5A, 2 },
    { 'Other', 'Chocobucks (Windurst)', 0x5C, 2 }, { 'Other', 'Research Marks', 0x60, 4 }, { 'Other', 'Moblin Marbles', 0x68, 4 },
    { 'Other', 'Infamy', 0x6C, 2 }, { 'Other', 'Prestige', 0x6E, 2 }, { 'Other', 'Shining Stars', 0x78, 4 },
    { 'Other', 'Login Points', 0xAA, 2 }, { 'Other', 'Cruor', 0xAC, 4 }, { 'Other', 'Resistance Credits', 0xB0, 4 },
    { 'Other', 'Dominion Notes', 0xB4, 4 }, { 'Other', 'Traverser Stones', 0xC0, 4 }, { 'Other', 'Voidstones', 0xC4, 4 },
    { 'Other', "Kupofried's Corundums", 0xC8, 4 },
}

local st = { values = {}, received = false, at = nil, asked = -1000, scroll = 0, show_zero = false }
T.st = st

local function read(data, offset, size)
    local v = 0
    for i = size - 1, 0, -1 do v = v * 256 + (data:byte(offset + 1 + i) or 0) end
    if size == 4 and v >= 0x80000000 then v = 0 end
    return v
end

function T.on_packet(id, data)
    if id ~= 0x113 or type(data) ~= 'string' then return end
    for i, f in ipairs(FIELDS) do st.values[i] = read(data, f[3], f[4]) end
    st.received, st.at = true, os.time()
end

-- the last one the server sent (before Omni Core was loaded), then ask for fresh numbers
function T.seed()
    local ok, data = pcall(function (...) return vana.packets.last(...) end, true, 0x113)
    if ok and type(data) == 'string' and #data > 0x20 then T.on_packet(0x113, data) end
end

function T.request(force)
    if not force and L.t - st.asked < 30 then return end
    st.asked = L.t
    pcall(function (...) return vana.packets.inject(...) end, false, 0x10F, string.char(0, 0, 0, 0))
end

function T.get(label)
    for i, f in ipairs(FIELDS) do if f[2] == label then return st.values[i] or 0 end end
    return 0
end

local function commas(n)
    local s = tostring(math.floor(n))
    while true do
        local k
        s, k = s:gsub('^(-?%d+)(%d%d%d)', '%1,%2')
        if k == 0 then break end
    end
    return s
end

-- the tool's page (x, y, w, h: its area in the Tools window)
function T.draw(dl, x, y, w, h, cfg)
    T.request(false) -- (every 30 s while it's showing)
    -- the top line: when, refresh, show zeros
    local when = st.at and ('Updated ' .. os.date('%H:%M', st.at)) or 'Asking the server...'
    L.text_mid(dl, x, y + S(11), when, P.dim, F.text, 12)
    local bw = S(76)
    if L.button(dl, '##oc_cur_refresh', x + w - bw, y, bw, S(22), 'Refresh', P.accent) then T.request(true) end
    local zw = S(96)
    local zp, _, zhv = L.hit('##oc_cur_zero', x + w - bw - zw - S(8), y, zw, S(22))
    L.text_mid(dl, x + w - bw - zw - S(4), y + S(11), (st.show_zero and '[x] ' or '[ ] ') .. 'Show zeros', L.mix(P.dim, P.text, zhv), F.text, 12)
    if zp then st.show_zero = not st.show_zero end

    -- the rows, grouped, in two columns, scrolled with the wheel
    local top = y + S(32)
    local area_h = h - S(32)
    dl:PushClipRect({ x, top }, { x + w, top + area_h }, true)
    local io = imgui.GetIO()
    local mx, my = imgui.GetMousePos()
    if io and io.MouseWheel and io.MouseWheel ~= 0 and mx >= x and mx <= x + w and my >= top and my <= top + area_h then
        st.scroll = math.max(0, st.scroll - io.MouseWheel * S(40))
    end
    local colw = (w - S(16)) / 2
    local rowh = S(22)
    local yy = top - st.scroll
    local col, cy0 = 0, yy
    local cols_y = { yy, yy }
    local group = nil
    local items = {}
    for i, f in ipairs(FIELDS) do
        local v = st.values[i] or 0
        if v > 0 or st.show_zero then items[#items + 1] = { g = f[1], l = f[2], v = v } end
    end
    if #items == 0 then
        L.text_mid(dl, x, top + S(14), st.received and 'No currencies above zero.' or 'Waiting for the server...', P.dim, F.text, 13)
    end
    -- groups flow down the shorter column
    local groups, order = {}, {}
    for _, it in ipairs(items) do
        if not groups[it.g] then groups[it.g] = {} order[#order + 1] = it.g end
        table.insert(groups[it.g], it)
    end
    for _, g in ipairs(order) do
        local c = cols_y[1] <= cols_y[2] and 1 or 2
        local cx = x + (c - 1) * (colw + S(16))
        local gy = cols_y[c]
        L.text(dl, cx, gy + S(4), g:upper(), P.accent, F.semi, 11)
        dl:AddRectFilled({ cx, gy + S(20) }, { cx + colw, gy + S(21) }, u32(P.line, 1))
        gy = gy + S(24)
        for k, it in ipairs(groups[g]) do
            if k % 2 == 0 then dl:AddRectFilled({ cx, gy }, { cx + colw, gy + rowh }, u32(P.glass2, 0.35), S(3)) end
            L.text_mid(dl, cx + S(6), gy + rowh / 2, it.l, P.text2, F.text, 13)
            local vs = commas(it.v)
            L.text_mid(dl, cx + colw - S(6) - L.measure(vs, F.semi, 13), gy + rowh / 2, vs, it.v > 0 and P.gold2 or P.faint, F.semi, 13)
            gy = gy + rowh
        end
        cols_y[c] = gy + S(10)
    end
    local content = math.max(cols_y[1], cols_y[2]) - (top - st.scroll)
    st.scroll = math.max(0, math.min(st.scroll, content - area_h))
    dl:PopClipRect()
end

return T
