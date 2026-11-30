-------------------------------------------------------------------------------
-- Omni Core: Dynamis on the main bar.
-- Omni Core's own code (MIT, see LICENSE). Rewritten for 1.1.0 (the earlier port followed the points addon's tracker).
--   In a Dynamis zone: "Dynamis  Xarcabard  47:12  * * o o o  2/5" - the time left and the five time-extension
--   granules (Crimson, Azure, Amber, Alabaster, Obsidian), filled once got. Time from the game's own lines (counts
--   down from 60 minutes until it says); granules from "Obtained key item" and the status packet (0x055 type 3).
-------------------------------------------------------------------------------

local L = require('oc_look')
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local T = { id = 'dynamis', name = 'Dynamis', icon = 'clock', hidden = true }
-- each Dynamis zone: its short name, and minutes each granule adds (in Crimson, Azure, Amber, Alabaster, Obsidian
-- order) - the original cities and Beaucedine / Xarcabard: 10, 10, 10, 15, 15; the Dreamlands: 10, 10, 10, 10, 20
local CITY, DREAMLAND = { 10, 10, 10, 15, 15 }, { 10, 10, 10, 10, 20 }
local PLACES = {
    [185] = { "San d'Oria", CITY, 'sandoria' }, [186] = { 'Bastok', CITY, 'bastok' }, [187] = { 'Windurst', CITY, 'windurst' },
    [188] = { 'Jeuno', CITY, 'jeuno' }, [134] = { 'Beaucedine', CITY, 'beaucedine' }, [135] = { 'Xarcabard', CITY, 'xarcabard' },
    [39] = { 'Valkurm', DREAMLAND, 'valkurm' }, [40] = { 'Buburimu', DREAMLAND, 'buburimu' },
    [41] = { 'Qufim', DREAMLAND, 'qufim' }, [42] = { 'Tavnazia', DREAMLAND, 'tavnazia' },
}
local function extra_seconds(zone, i) local p = PLACES[zone] return p and p[2][i] * 60 or 600 end
local GRAN = {
    { 'crimson granules of time', 'Crimson', '#E64040' }, { 'azure granules of time', 'Azure', '#4D8CFF' },
    { 'amber granules of time', 'Amber', '#FFB833' }, { 'alabaster granules of time', 'Alabaster', '#F2F2EB' },
    { 'obsidian granules of time', 'Obsidian', '#8C73BF' },
}
local st = { zone = -1, inside = false, ends = nil, told = false, keys = { false, false, false, false, false }, at = -9 }

local function set_keys(list, add)
    for i, v in pairs(list) do
        if v and not st.keys[i] and add and PLACES[st.zone] and st.ends then st.ends = st.ends + extra_seconds(st.zone, i) end
        if v ~= nil then st.keys[i] = v and true or false end
    end
end
function T.tick()
    if L.t - st.at < 1 then return end
    st.at = L.t
    local ok, _, z = pcall(vana.game.self)
    z = (ok and tonumber(z)) or 0
    if z == st.zone then return end
    st.zone, st.inside, st.told = z, PLACES[z] ~= nil, false
    st.keys = { false, false, false, false, false }
    st.ends = st.inside and (os.time() + 3600) or nil
end
function T.on_text(mode, m)
    if not st.inside then return end
    local mins = m:match('(%d+) minutes? %b() ?remaining in Dynamis') or m:match('(%d+) minutes? .-remaining in Dynamis')
    if mins then st.ends, st.told = os.time() + tonumber(mins) * 60, true return end
    local n, unit = m:match('expelled from Dynamis in (%d+) (%a+)')
    if n then
        n = tonumber(n)
        st.ends, st.told = os.time() + ((unit:sub(1, 6) == 'second') and n or n * 60), true
        return
    end
    if m:find('Obtained key item', 1, true) then
        local low = m:lower()
        for i, g in ipairs(GRAN) do
            if low:find(g[1], 1, true) then local l = {} l[i] = true set_keys(l, true) return end
        end
    end
end
function T.on_packet(id, d)
    if id ~= 0x055 or not st.inside or #d < 0x85 then return end
    if d:byte(0x85) ~= 3 then return end
    local b = d:byte(0x06) or 0
    local function on(v) return math.floor(b / v) % 2 == 1 end
    set_keys({ on(2), on(4), on(8), on(16), on(32) }, true)
end

function T.bar(dl, x, y, h, cy)
    if not st.inside then return 0 end
    local px = x
    local function put(str, col, font, size)
        L.text_mid(dl, px, cy, str, col, font or F.semi, size or 13)
        px = px + L.measure(str, font or F.semi, size or 13) + S(8)
    end
    -- the place's picture (omni's images\card_<place>.png)
    local Y = package.loaded['oc_party']
    local name = PLACES[st.zone] and PLACES[st.zone][3]
    if Y and Y.file_tex and name then
        local root = (addon and addon.path or ''):gsub('[\\/]+$', ''):gsub('[\\/]addons[\\/]vanacore[\\/]omnicore$', '')
        local tex = Y.file_tex(root .. '\\addons\\ashita\\omni\\images\\card_' .. name .. '.png')
        if tex then
            local ih = h - S(10)
            local iw = ih * 3.2
            if not pcall(function () dl:AddImageRounded(tex, { px, cy - ih / 2 }, { px + iw, cy + ih / 2 }, { 0, 0 }, { 1, 1 }, u32('#FFFFFF', 1), S(4)) end) then
                dl:AddImage(tex, { px, cy - ih / 2 }, { px + iw, cy + ih / 2 }, { 0, 0 }, { 1, 1 }, u32('#FFFFFF', 1))
            end
            dl:AddRect({ px, cy - ih / 2 }, { px + iw, cy + ih / 2 }, u32('#CC8CFF', 0.6), S(4), 240, 1)
            px = px + iw + S(8)
        end
    end
    put('Dynamis', '#CC8CFF', F.semi, 13)
    if PLACES[st.zone] then put(PLACES[st.zone][1], P.dim, F.text, 12) end
    local secs = st.ends and math.max(0, st.ends - os.time()) or 0
    local tcol = secs <= 300 and P.danger or (secs <= 900 and P.warn or P.ok)
    local hh, mm, ss = math.floor(secs / 3600), math.floor(secs / 60) % 60, secs % 60
    put(hh > 0 and string.format('%d:%02d:%02d', hh, mm, ss) or string.format('%d:%02d', mm, ss), tcol, F.semi, 14)
    local r, got = S(5), 0
    local dx0 = px
    for i, g in ipairs(GRAN) do
        local cx = px + r
        if st.keys[i] then
            dl:AddCircleFilled({ cx, cy }, r + S(2), u32(g[3], 0.25 + 0.1 * math.sin(L.t * 3 + i)), 16)
            dl:AddCircleFilled({ cx, cy }, r, u32(g[3], 1), 16)
            got = got + 1
        else
            dl:AddCircleFilled({ cx, cy }, r, u32('#000000', 0.35), 16)
            dl:AddCircle({ cx, cy }, r - 0.5, u32(g[3], 0.5), 16, 1)
        end
        px = px + r * 2 + S(4)
    end
    px = px + S(4)
    put(got .. '/5', got == 5 and P.gold2 or P.dim, F.semi, 12)
    local imgui = vana.imgui
    local mx, my = imgui.GetMousePos()
    if mx >= dx0 and mx <= px and my >= y and my <= y + h then
        local lines = { ('Time extensions: %d / 5'):format(got) }
        for i, g in ipairs(GRAN) do lines[#lines + 1] = ('  %s %s  (+%d min)'):format(st.keys[i] and '[got]' or '[   ]', g[2], math.floor(extra_seconds(st.zone, i) / 60)) end
        L.tooltip(table.concat(lines, '\n'))
    end
    return px - x - S(8)
end

return T
