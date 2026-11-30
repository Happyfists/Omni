-------------------------------------------------------------------------------
-- Omni Core: trusts' jobs in the game's Trust list (Omni Core's own code, MIT - see LICENSE).
--   the author (27 Nov): "make the dots for the trusts show their jobs and not the little white dot". While a list of the
--   game's is open with trusts in it (Magic > Trust), a small badge with the trust's job ("NIN", "WHM") is drawn over
--   each row's white dot, in the job's role colour: tanks blue, healers green, damage red, support purple.
--   The rows are read from the game's own window (vana.gameui.window: its rows and the text drawn on them).
--   Jobs: oc_trust_data.lua (LandSandBoat). trust_jobs = false turns it off.
-------------------------------------------------------------------------------

local L = require('oc_look')
local imgui = vana.imgui
local S, F = L.S, L.F

local T = { id = 'trustjobs', name = 'Trust jobs', group = 'Options', hidden = true }
local JOBS = { 'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG',
    'SMN', 'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN' }
-- role colours: tank, healer, support, damage
local TANK, HEAL, SUPP, DMG = '#4F8CFF', '#3FCB6B', '#B07CFF', '#E8594F'
local ROLE = { [7] = TANK, [13] = TANK, [22] = TANK, [3] = HEAL, [20] = HEAL, [5] = SUPP, [10] = SUPP, [17] = SUPP,
    [21] = SUPP, [19] = DMG }

local D
local function data()
    if D == nil then
        local ok, d = pcall(require, 'oc_trust_data')
        D = (ok and type(d) == 'table') and d or {}
    end
    return D
end
local function key(t)
    return (tostring(t or ''):gsub('[%z\1-\31]', ''):gsub('\30.', ''):lower():gsub('[^%a%d]', ''))
end

local st = { at = -1, rows = nil, on_top = nil }
local function clock() local ok, t = pcall(vana.time.clock) return ok and t or os.clock() end

-- the open list with trusts in it: { { x, y, h, job }, ... } (screen pixels)
local function scan()
    local okw, names = pcall(vana.gameui.windows)
    if not okw or type(names) ~= 'table' then return nil end
    local d = data()
    for _, name in ipairs(names) do
        local ok, w = pcall(vana.gameui.window, name)
        if ok and type(w) == 'table' and not w.closing and type(w.lines) == 'table' and #w.lines > 1 then
            local found, hits = {}, 0
            for _, ln in ipairs(w.lines) do
                local j = d[key(ln.text)]
                if j and ln.x and ln.y and ln.h then
                    hits = hits + 1
                    found[#found + 1] = { x = ln.x, y = ln.y, h = ln.h, m = j[1], s = j[2] }
                end
            end
            if hits >= 2 then return found end
        end
    end
    return nil
end

function T.tick(cfg)
    if cfg.trust_jobs ~= true then st.rows = nil return end -- (1.3.24: off unless asked for - FancyTrusts does this)
    local now = clock()
    if now - st.at < 0.1 then return end
    st.at = now
    local ok, rows = pcall(scan)
    st.rows = ok and rows or nil
end

function T.overlay(cfg)
    local rows = st.rows
    -- (the game's windows are drawn over Omni Core's; while the Trust list is open Omni Core's badges go on top,
    -- then the game's windows are back on top as soon as it closes)
    local want_top = rows ~= nil
    if want_top ~= st.on_top then
        st.on_top = want_top
        pcall(function (...) return vana.ui.game_on_top(...) end, not want_top)
    end
    if not rows then return end
    local ok, dl = pcall(imgui.GetForegroundDrawList)
    if not ok or not dl then return end
    for _, r in ipairs(rows) do
        local job = JOBS[r.m]
        if job then
            local cy = r.y + r.h / 2
            local bw, bh = S(26), S(14)
            -- over the dot, which sits just left of the name
            local cx = r.x - r.h * 0.55
            local x0, y0 = cx - bw / 2, cy - bh / 2
            local col = ROLE[r.m] or DMG
            dl:AddRectFilled({ x0, y0 }, { x0 + bw, y0 + bh }, L.u32(col, 0.95), S(4))
            dl:AddRect({ x0, y0 }, { x0 + bw, y0 + bh }, L.u32('#000000', 0.6), S(4), 0, 1)
            L.text_center(dl, x0, cy, bw, job, '#FFFFFF', F.semi, 10)
        end
    end
end

function T.release()
    if st.on_top == true then pcall(function (...) return vana.ui.game_on_top(...) end, true) end
end

return T
