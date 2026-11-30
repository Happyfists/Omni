-------------------------------------------------------------------------------
-- Omni Core: recast timers in the top left corner (our own take on the recast addon's list)
--   Each ability (JA, gold) and spell (MA, blue) you're waiting on, soonest first: its name and the time until you
--   can use it again (h:mm:ss), in a small glass panel just under the bar; green in its last 5 seconds; a thin bar
--   under each row fills as it comes back. From vana.game.recasts(). /oc timers turns it off / on.
-------------------------------------------------------------------------------

local L = require('oc_look')
local imgui = vana.imgui
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local Bt = { st = { longest = {} } }
local st = Bt.st
local R, U = nil, nil
function Bt.attach(strip, buffs) R, U = strip, buffs end

local function hms(sec)
    return string.format('%d:%02d:%02d', math.floor(sec / 3600), math.floor(sec / 60) % 60, sec % 60)
end

-- recast timer id -> abilities using it (from the game's ability table), built once; shown as the one your main /
-- support job has (timer 0 is every job's two-hour)
local ab_by_rid = nil
local function ability_name(rid)
    if ab_by_rid == nil then
        ab_by_rid = {}
        pcall(function ()
            local t = vana.gamedata.abilities
            for id = 0, 2047 do
                local ok, r = pcall(function () return t[id] end)
                if ok and r and r.recast_id and r.name and r.name ~= '' and r.name ~= '.' then
                    ab_by_rid[r.recast_id] = ab_by_rid[r.recast_id] or {}
                    table.insert(ab_by_rid[r.recast_id], r)
                end
            end
        end)
    end
    local list = ab_by_rid[rid]
    if not list then return nil end
    local okp, p = pcall(vana.game.player)
    local mj, sj = okp and p and p.main_job, okp and p and p.sub_job
    for _, r in ipairs(list) do if r.job == mj then return r.name end end
    for _, r in ipairs(list) do if r.job == sj then return r.name end end
    return list[1].name
end
local spell_names = {}
local function spell_name(id)
    if spell_names[id] == nil then
        local ok, r = pcall(function () return vana.gamedata.spells[id] end)
        spell_names[id] = (ok and r and (r.name or r.en)) or ('Spell ' .. id)
    end
    return spell_names[id]
end

-- what's on recast now: { key, name, sec, kind = 'ja' | 'ma' }
local rc_at, rc_list = -9, {}
local function recasts()
    if L.t - rc_at < 0.2 then return rc_list end
    rc_at = L.t
    local out = {}
    local ok, r = pcall(vana.game.recasts)
    if ok and type(r) == 'table' then
        for id, v in pairs(r.abilities or {}) do
            if type(v) == 'number' and v > 0 then
                out[#out + 1] = { key = 'ja' .. id, name = ability_name(id) or ('Ability ' .. id), sec = math.ceil(v / 60), kind = 'ja' }
            end
        end
        for id, v in pairs(r.spells or {}) do
            if type(v) == 'number' and v > 0 then
                out[#out + 1] = { key = 'ma' .. id, name = spell_name(id), sec = math.ceil(v / 60), kind = 'ma' }
            end
        end
    end
    table.sort(out, function (a, b) if a.sec ~= b.sec then return a.sec < b.sec end return a.name < b.name end)
    rc_list = out
    return out
end

function Bt.draw(cfg, bar_rect)
    if cfg.show_timers == false then return end
    local list = recasts()
    -- (unlocked to move it: shown even with nothing counting down, so it can be dragged)
    local placeholder = (#list == 0) and cfg.timers_locked == false
    if #list == 0 and not placeholder then return end
    -- (at most a dozen rows)
    local shown = {}
    for i = 1, math.min(#list, cfg.timers_max or 12) do shown[i] = list[i] end
    list = shown
    local sw = vana.ui.screen()
    local rowh, w = S(22), S(cfg.timers_w or 230)
    local h = S(8) + math.max(1, #list) * rowh
    -- top left, under the bar (cfg.timers_side = 'right' for the top right)
    local x = (cfg.timers_side == 'right') and (sw - w - S(12)) or S(12)
    local y = (bar_rect and (bar_rect[2] + bar_rect[4]) or 0) + S(10)
    if (cfg.timers_x or -1) >= 0 then x, y = S(cfg.timers_x), S(cfg.timers_y or 0) -- (0.19.40: moved)
    else
        -- (1.1.7: the game's own boxes at the top left - your HP / MP / TP in a battlefield, its time left... - can't be
        -- moved, so the timers go under them; checked 5 times a second, gliding to the new place)
        local now = os.clock()
        if now >= (st.under_at or 0) then
            st.under_at = now + 0.2
            local want = y
            local okw, names = pcall(vana.gameui.windows)
            if okw and type(names) == 'table' then
                for _, n in ipairs(names) do
                    local okn, wi = pcall(vana.gameui.window, n)
                    if okn and wi and wi.x and wi.y and wi.w and wi.h and wi.drawn ~= false and not wi.hidden and not wi.closing
                        and wi.x < x + w and wi.x + wi.w > x and wi.y < y + S(160) and wi.y + wi.h > y - S(4) and wi.w < sw * 0.4 then
                        want = math.max(want, wi.y + wi.h + S(6))
                    end
                end
            end
            st.under_want = want
        end
        st.under = (st.under or y) + ((st.under_want or y) - (st.under or y)) * math.min(1, (L.dt or 0.016) * 12)
        y = math.floor(st.under)
    end
    imgui.SetNextWindowPos({ x, y }, 1)
    imgui.SetNextWindowSize({ w, h + S(4) }, 1)
    if imgui.Begin('##omnicore_bufftimes', nil, 1 + 2 + 8 + 16 + 32 + 128 + 256 + 4096 + 65536) then
        local dl = imgui.GetWindowDrawList()
        local ok, err = pcall(function ()
            L.shadow(dl, x, y, w, h, S(8), 0.8)
            L.panel(dl, x, y, w, h, S(8), 0.8 + 0.2 * math.sin(L.t * 1.4))
            for i, b in ipairs(list) do
                local ry = y + S(4) + (i - 1) * rowh
                local cy = ry + rowh / 2 - S(1)
                -- abilities gold, spells blue; nearly ready (5 s) green
                local base = b.kind == 'ja' and P.gold2 or P.mp2
                local col = b.sec <= 5 and P.ok or base
                local tag = b.kind == 'ja' and 'JA' or 'MA'
                L.text_mid(dl, x + S(9), cy, tag, L.mix(base, P.dim, 0.35), F.semi, 10)
                local t = hms(b.sec)
                local tw = L.measure(t, F.semi, 13)
                local nx = x + S(32)
                local room = w - S(32) - tw - S(18)
                local name = b.name
                while #name > 3 and L.measure(name, F.text, 13) > room do name = name:sub(1, -2) end
                L.text_mid(dl, nx, cy, name, b.sec <= 5 and P.ok or P.text, F.text, 13)
                L.text_mid(dl, x + w - S(10) - tw, cy, t, col, F.semi, 13)
                -- the bar fills as it comes back (against the longest time seen for it)
                if not st.longest[b.key] or b.sec > st.longest[b.key] then st.longest[b.key] = b.sec end
                local f = st.longest[b.key] > 0 and (1 - b.sec / st.longest[b.key]) or 1
                dl:AddRectFilled({ nx, ry + rowh - S(4) }, { x + w - S(10), ry + rowh - S(2) }, u32(P.well, 0.9))
                dl:AddRectFilled({ nx, ry + rowh - S(4) }, { nx + (x + w - S(10) - nx) * f, ry + rowh - S(2) }, u32(col, 0.85))
            end
            -- forget the longest time of buffs no longer on you (a recast starts fresh)
            local on = {}
            for _, b in ipairs(rc_list) do on[b.key] = true end
            for k in pairs(st.longest) do if not on[k] then st.longest[k] = nil end end
        end)
        if not ok then
            st.err = st.err or -100
            if L.t - st.err > 10 then st.err = L.t vana.log('omnicore timers: ' .. tostring(err)) end
        end
        if placeholder then L.text_mid(dl, x + S(12), y + S(4) + rowh / 2, 'Recast timers', P.dim, F.semi, 12) end
        if L.mover(dl, 'timers', x, y, w, h, cfg, 'timers_x', 'timers_y', 'timers_locked') then Bt.moved = true end
    end
    imgui.End()
end

return Bt
