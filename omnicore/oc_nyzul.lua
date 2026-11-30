-------------------------------------------------------------------------------
-- Omni Core: Nyzul Isle on the main bar.
-- Omni Core's own code (MIT, see LICENSE); header rewritten for 1.1.0 - the idea of a Nyzul line came from the points
-- addon, the code is Omni Core's and reads only the game's own lines.
--   On Nyzul Isle (zone 77) the bar shows: Nyzul Isle  Floor 23  Eliminate all enemies  27:41
--   Floor from "Welcome to Floor N", objective from "Objective: ...", time from the game's own lines; until it says,
--   the time counts down from 30 minutes. Boss floors (every 20th) in red; hover the objective for a tip.
-------------------------------------------------------------------------------

local L = require('oc_look')
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local T = { id = 'nyzul', name = 'Nyzul Isle', icon = 'compass', hidden = true }
local ZONE = 77
local st = { zone = -1, inside = false, floor = 0, objective = nil, ends = nil, told = false, at = -9 }

local TIPS = {
    { 'enemy leader', "Kill the floor's leader (a named NM). The other enemies don't need killing." },
    { 'specified enemy', 'Kill the one named enemy. Everything else is optional.' },
    { 'specified enemies', 'Kill every enemy of the named kind. Others are optional.' },
    { 'all enemies', 'Kill every enemy on the floor, then use the Rune of Transfer.' },
    { 'lamp', 'Examine each lamp and do what it says: some need a party member on each lamp at the same time,\nsome must be lit in the right order, some need a certification code.' },
    { 'free floor', 'No objective: find the Rune of Transfer and go up.' },
}
local function tip_for(obj)
    if obj == nil then return nil end
    local o, best, blen = obj:lower(), nil, 0
    for _, t in ipairs(TIPS) do if o:find(t[1], 1, true) and #t[1] > blen then best, blen = t[2], #t[1] end end
    return best
end

local function check_zone()
    local ok, _, z = pcall(vana.game.self)
    z = (ok and tonumber(z)) or 0
    if z == st.zone then return end
    st.zone = z
    local was = st.inside
    st.inside = (z == ZONE)
    if st.inside and not was then
        st.floor, st.objective, st.told, st.ends = 0, nil, false, os.time() + 30 * 60
    elseif not st.inside then st.ends = nil end
end

function T.tick()
    if L.t - st.at < 1 then return end
    st.at = L.t
    pcall(check_zone)
end

local function set_time(n, unit)
    n = tonumber(n)
    if n == nil then return end
    st.ends = os.time() + ((unit:sub(1, 6) == 'second') and n or n * 60)
    st.told = true
end
function T.on_text(mode, m)
    if not st.inside then return end
    local f = m:match('Welcome to Floor (%d+)')
    if f then st.floor, st.objective = tonumber(f) or st.floor, nil return end
    local obj = m:match('Objective: (.-)%s*$')
    if obj and obj ~= '' then st.objective = obj:gsub('[%.!]+$', '') return end
    local n, unit = m:match('You have (%d+) (%a+).-to complete')
    if n then set_time(n, unit) return end
    n, unit = m:match('Time remaining: (%d+) (%a+)')
    if n then set_time(n, unit) end
end

function T.bar(dl, x, y, h, cy)
    if not st.inside then return 0 end
    local px = x
    local function put(str, col, font, size)
        L.text_mid(dl, px, cy, str, col, font or F.semi, size or 13)
        px = px + L.measure(str, font or F.semi, size or 13) + S(8)
    end
    put('Nyzul', P.accent, F.semi, 13)
    put('Floor', P.dim, F.text, 12)
    local boss = st.floor > 0 and st.floor % 20 == 0
    put(st.floor > 0 and tostring(st.floor) or '-', boss and P.danger or P.text)
    if boss then put('Boss', P.danger, F.semi, 12) end
    local obj = st.objective or 'Objective: -'
    if #obj > 34 then obj = obj:sub(1, 32) .. '..' end
    local ox = px
    put(obj, st.objective and P.gold2 or P.dim, F.text, 12)
    local secs = st.ends and math.max(0, st.ends - os.time()) or 0
    local tcol = secs <= 60 and P.danger or (secs <= 300 and P.warn or P.ok)
    put(string.format('%d:%02d', math.floor(secs / 60), secs % 60), tcol, F.semi, 14)
    -- the objective's tip on hover
    local imgui = vana.imgui
    local mx, my = imgui.GetMousePos()
    if mx >= ox and mx <= px and my >= y and my <= y + h then
        local tip = tip_for(st.objective)
        L.tooltip((st.objective or 'The objective shows when the floor starts.') .. (tip and ('\n\n' .. tip) or ''))
    end
    return px - x - S(8)
end

return T
