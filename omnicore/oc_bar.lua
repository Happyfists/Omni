--[[
Omni Core - oc_bar.lua: the main bar. A slim glass bar (bottom centre to begin with) that everything else in Omni
Core will hang off. 0.1 shows:

  [OMNI]  MNK 75 / WAR 37  [====== XP / LP ======]  bag 54/80  gil  (day) Firesday 14:32  (earth) 15:49  [gear]

  - The OMNI plate is the grip: click it for the settings, hold and drag it to move the bar (unless locked).
  - The XP track shows EXP to the next level, or limit points and merits once the merit bar is up.
  - Bag turns amber at 75% and red when full. The day dot is the day's element colour.
--]]

local L = require('oc_look')
local imgui = vana.imgui
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local B = {}

B.FLAGS = 1 + 2 + 8 + 16 + 32 + 128 + 256 + 4096 + 65536 -- no title/resize/scroll/collapse/background/saved, no focus, no nav

local st = {
    pos = nil,       -- a position to put the window at next frame
    drag = nil,      -- { mx, my, x, y, moved } while the grip is held
    rect = nil,      -- { x, y, w, h } as drawn last
    data = {},       -- what the bar shows, read twice a second (B.refresh)
    next_read = 0,
    xp_shown = 0,    -- the XP fill as drawn (eased toward the real value)
}
B.st = st

-- the EXP chain: "EXP chain #3!" in the game's lines; shown for a minute after the last one
local chain = { n = nil, at = -999 }
function B.chain_text(msg)
    local n = msg:match('[Cc]hain #(%d+)')
    if n then chain.n, chain.at = tonumber(n), L.t
    elseif msg:find('gains? %d+ experience points') or msg:find('gains? %d+ limit points') then
        if L.t - chain.at > 2 then chain.n = nil end
    end
end
function B.chain()
    if chain.n and L.t - chain.at < 60 then return chain.n end
    return nil
end

function B.short(n)
    if n >= 1000000 then return string.format('%.1fm', n / 1000000) elseif n >= 1000 then return string.format('%.1fk', n / 1000) end
    return tostring(n)
end

local function commas(n)
    local s = tostring(math.floor(n or 0))
    local out = s:reverse():gsub('(%d%d%d)', '%1,'):reverse()
    if out:sub(1, 1) == ',' then out = out:sub(2) end
    return out
end

-------------------------------------------------------------------------------
-- Time: Vana'diel's from Earth's (25 Vana'diel seconds to one Earth second; Vana'diel 0898/02/01 00:00 at
-- 2002/01/01 00:00 JST), the day of the week counted from Firesday
-------------------------------------------------------------------------------

local VANA_EPOCH = 1009810800
local VANA_BASE = (898 * 360 + 30) * 86400

-- 0.19.15: the game's own clock first (the server's Vana'diel, as the Abyssea page reads it): CatsEyeXI's isn't the
-- one worked out from Earth time (it was 2 days and some minutes apart - Iceday on the bar, Lightsday in Abyssea)
local clock_ptr = nil
local function game_raw()
    if clock_ptr == nil then
        local ok, a = pcall(function () return vana.memory.find('FFXiMain.dll', 0, '8B 0D ?? ?? ?? ?? 8B 41 0C 8B 49 10 8D 04 80 8D 04 80 8D 04 80 8D 04 C1 C3', 2, 0) end)
        clock_ptr = (ok and a) or 0
    end
    if clock_ptr == 0 then return nil end
    local ok, raw = pcall(function ()
        local p = vana.memory.read_uint32(clock_ptr)
        if not p or p == 0 then return nil end
        p = vana.memory.read_uint32(p)
        if not p or p == 0 then return nil end
        return vana.memory.read_uint32(p + 0x0C)
    end)
    return ok and raw or nil
end
function B.vana_time(now)
    if now == nil then
        local raw = game_raw()
        if raw and raw > 0 then
            local ts = (raw + 92514960) * 25
            return math.floor(ts / 3600) % 24, math.floor(ts / 60) % 60, math.floor(ts / 86400) % 8
        end
    end
    local v = VANA_BASE + ((now or os.time()) - VANA_EPOCH) * 25
    local hour = math.floor(v / 3600) % 24
    local minute = math.floor(v / 60) % 60
    local weekday = math.floor(v / 86400) % 8
    return hour, minute, weekday
end

-- The moon: an 84-day cycle (the server's: 100% at the turn, down to 0 over 42 days, back up over 42)
function B.moon(now)
    local v = VANA_BASE + ((now or os.time()) - VANA_EPOCH) * 25
    local d = (math.floor(v / 86400) + 44) % 84
    local pct, waxing
    if d >= 42 then pct, waxing = math.floor(100 * (d - 42) / 42 + 0.5), true
    else pct, waxing = math.floor(100 * (1 - d / 42) + 0.5), false end
    local name
    if pct <= 10 then name = 'New Moon'
    elseif pct >= 90 then name = 'Full Moon'
    elseif pct <= 38 then name = waxing and 'Waxing Crescent' or 'Waning Crescent'
    elseif pct <= 57 then name = waxing and 'First Quarter' or 'Last Quarter'
    else name = waxing and 'Waxing Gibbous' or 'Waning Gibbous' end
    return pct, name, waxing
end

-- The weather (vana.game.world().weather, the 0x057 id): name, icon, element colour, double?
local WEATHER = {
    [0] = { 'Clear', 'sun', '#EEF2F7' }, [1] = { 'Sunshine', 'sun', '#FFE08A' }, [2] = { 'Clouds', 'cloud', '#C9D6E8' },
    [3] = { 'Fog', 'smog', '#B8C2CE' }, [4] = { 'Hot Spell', 'fire', '#FF7A59' }, [5] = { 'Heat Wave', 'fire', '#FF7A59', true },
    [6] = { 'Rain', 'cloud-rain', '#6FB6FF' }, [7] = { 'Squall', 'cloud-rain', '#6FB6FF', true },
    [8] = { 'Dust Storm', 'smog', '#E0B66B' }, [9] = { 'Sand Storm', 'smog', '#E0B66B', true },
    [10] = { 'Wind', 'wind', '#7FE3A0' }, [11] = { 'Gales', 'wind', '#7FE3A0', true },
    [12] = { 'Snow', 'snowflake', '#9EE7FF' }, [13] = { 'Blizzards', 'snowflake', '#9EE7FF', true },
    [14] = { 'Thunder', 'bolt', '#C59BFF' }, [15] = { 'Thunderstorms', 'bolt', '#C59BFF', true },
    [16] = { 'Auroras', 'star', '#FFF6D6' }, [17] = { 'Stellar Glare', 'star', '#FFF6D6', true },
    [18] = { 'Gloom', 'eye', '#9C7BD6' }, [19] = { 'Darkness', 'eye', '#9C7BD6', true },
}
local wx = { at = -9, id = nil }
function B.weather()
    if L.t - wx.at >= 1 then
        wx.at = L.t
        local ok, w = pcall(vana.game.world)
        if ok and type(w) == 'table' then wx.id = tonumber(w.weather) end
    end
    return wx.id, wx.id and WEATHER[wx.id]
end

local function earth_clock(h24)
    local t = os.date('*t')
    if h24 then return string.format('%02d:%02d', t.hour, t.min) end
    local h = t.hour % 12
    if h == 0 then h = 12 end
    return string.format('%d:%02d %s', h, t.min, t.hour < 12 and 'am' or 'pm')
end

-------------------------------------------------------------------------------
-- Reading the game (twice a second, not every frame)
-------------------------------------------------------------------------------

local function bag_count()
    local ok, c = pcall(vana.game.container, 0)
    if not ok or c == nil or c.capacity == nil then return nil end
    local used = 0
    for i = 1, c.capacity - 1 do
        local slot = c[i]
        if slot ~= nil and slot.id ~= nil and slot.id ~= 0 and slot.id ~= 65535 then used = used + 1 end
    end
    return used, c.capacity - 1
end

function B.refresh()
    local d = {}
    local ok, p = pcall(vana.game.player)
    if ok and p then
        d.job = L.JOBS[p.main_job or 0]
        d.lvl = p.main_job_level
        d.sub = L.JOBS[p.sub_job or 0]
        d.sublvl = p.sub_job_level
        d.gil = p.gil
        d.exp, d.exp_needed = p.exp, p.exp_needed
        d.lp, d.merits, d.merits_max = p.limit_points, p.merit_points, p.merit_points_max
        d.limit_mode = p.limit_mode == true or (type(p.limit_mode) == 'number' and p.limit_mode ~= 0)
    end
    d.bag_used, d.bag_max = bag_count()
    -- EXP / LP an hour: what came in over the last hour (a level-up counts the rest of the old level)
    local g = st.gain or { list = {}, exp = nil, need = nil, lp = nil, lvl = nil }
    st.gain = g
    local now = os.time()
    -- (only believable steps: nothing from a first reading, a zone's blank one, or a jump bigger than a level)
    local cap = math.max(d.exp_needed or 0, 10000)
    if d.exp and g.exp and g.exp > 0 and d.lvl == g.lvl and d.exp > g.exp and d.exp - g.exp <= cap then g.list[#g.list + 1] = { now, d.exp - g.exp }
    elseif d.exp and g.exp and g.exp > 0 and g.lvl and d.lvl and d.lvl == g.lvl + 1 then g.list[#g.list + 1] = { now, math.max(0, (g.need or 0) - g.exp) + d.exp } end
    if d.limit_mode and d.lp and g.lp and g.lp > 0 and d.lp > g.lp and d.lp - g.lp <= 10000 then g.list[#g.list + 1] = { now, d.lp - g.lp } end
    g.exp, g.need, g.lp, g.lvl = d.exp, d.exp_needed, d.lp, d.lvl
    while g.list[1] and now - g.list[1][1] > 3600 do table.remove(g.list, 1) end
    local sum = 0
    for _, e in ipairs(g.list) do sum = sum + e[2] end
    g.first = g.first or now
    local span = math.max(300, math.min(3600, now - g.first))
    d.per_hour = (#g.list > 0) and math.floor(sum * 3600 / span) or nil
    st.data = d
end

-------------------------------------------------------------------------------
-- Drawing
-------------------------------------------------------------------------------

-- cfg: the settings (bar_x, bar_y = -1 for the default place; bar_width; locked; clock24; show_*)
-- on_settings: called when the OMNI plate is clicked; returns true if the bar wants saving (it was moved)
-- frames per second, smoothed over half a second
local fr = { n = 0, t0 = nil, fps = 0 }
function B.fps()
    local t = L.t
    fr.t0 = fr.t0 or t
    fr.n = fr.n + 1
    if t - fr.t0 >= 0.5 then
        fr.fps = fr.n / (t - fr.t0)
        fr.n, fr.t0 = 0, t
    end
    return fr.fps
end

-- the game's Network box ('netstat': "100%", "S 291", "R 330"), read every half second
local net = { at = -9, pct = nil, s = nil, r = nil, seen = nil }
-- The network numbers, worked out by Omni Core itself (the game's Network box stays switched off - hiding it by name
-- left an empty grey box over the bar): S and R = bytes a second the game sent and received (packets counted as they
-- go by), % = how steady the server's updates are (of the last 10 seconds, the share that had any).
local traffic = { sec = nil, s = 0, r = 0, hist = {} }
function B.packet(out, size)
    local now = math.floor(os.time())
    if traffic.sec ~= now then
        if traffic.sec then
            table.insert(traffic.hist, { traffic.sec, traffic.s, traffic.r })
            while #traffic.hist > 12 do table.remove(traffic.hist, 1) end
        end
        traffic.sec, traffic.s, traffic.r = now, 0, 0
    end
    if out then traffic.s = traffic.s + size else traffic.r = traffic.r + size end
end
function B.net()
    if L.t - net.at < 0.5 then return net end
    net.at = L.t
    local now = math.floor(os.time())
    local h = traffic.hist
    local last = h[#h]
    if last and now - last[1] <= 2 then
        net.s, net.r = tostring(last[2]), tostring(last[3])
        local got, n = 0, 0
        for i = math.max(1, #h - 9), #h do
            n = n + 1
            if h[i][3] > 0 then got = got + 1 end
        end
        net.pct = n > 0 and math.floor(got * 100 / n + 0.5) or nil
        net.seen = L.t
    end
    return net
end
B.net_state = net

function B.draw(cfg, on_settings, on_tools)
    local now = L.t
    if now >= st.next_read then
        st.next_read = now + 0.5
        B.refresh()
    end
    local d = st.data

    local sw, sh = vana.ui.screen()
    if not sw or sw <= 0 then sw, sh = 1920, 1080 end
    local full = cfg.bar_full
    local h = S(36)
    local w = full and sw or math.min(sw - S(8), S(cfg.bar_width))
    local moved = false
    -- the game's menu windows (Status, the main menu...) open at the top left, where the bar is, and the game gives no
    -- way to move them: while one is up there the bar starts to its right instead, so the window sits clear of it
    local cut = 0
    if full then
        if now >= (st.cut_at or 0) then
            st.cut_at = now + 0.2
            local want = 0
            local okw, names = pcall(vana.gameui.windows)
            if okw and type(names) == 'table' then
                for _, n in ipairs(names) do
                    local okn, wi = pcall(vana.gameui.window, n)
                    if okn and wi and wi.x and wi.y and wi.w and wi.drawn ~= false and not wi.hidden and not wi.closing
                        and wi.y < h + S(4) and wi.x < sw * 0.45 and wi.w < sw * 0.5 then
                        want = math.max(want, wi.x + wi.w + S(6))
                    end
                end
            end
            st.cut_want = want
        end
        st.cut = (st.cut or 0) + ((st.cut_want or 0) - (st.cut or 0)) * math.min(1, (L.dt or 0.016) * 14)
        if math.abs(st.cut - (st.cut_want or 0)) < 1 then st.cut = st.cut_want or 0 end
        cut = math.floor(st.cut)
        w = sw - cut
    end

    if full then
        imgui.SetNextWindowPos({ cut, 0 }, 1)
        st.pos = nil
    elseif st.pos then
        imgui.SetNextWindowPos(st.pos, 1)
        st.pos = nil
    else
        local x = cfg.bar_x >= 0 and cfg.bar_x or (sw - w) / 2
        local y = cfg.bar_y >= 0 and cfg.bar_y or (sh - h - S(10))
        imgui.SetNextWindowPos({ math.max(0, math.min(sw - w, x)), math.max(0, math.min(sh - h, y)) }, 1)
    end
    imgui.SetNextWindowSize({ w, h }, 1)
    -- (1.2.32: where the bar's bottom is when it sits at the top of the screen, for the Items list to go under it)
    if full then st.top_h = h
    elseif cfg.bar_y and cfg.bar_y >= 0 and cfg.bar_y < sh * 0.2 then st.top_h = cfg.bar_y + h
    else st.top_h = nil end

    if imgui.Begin('##omnicore_bar', nil, B.FLAGS) then
        local dl = imgui.GetWindowDrawList()
        local x, y = imgui.GetWindowPos()
        st.rect = { x, y, w, h }
        local m = S(16)
        dl:PushClipRect({ x - m, y - m }, { x + w + m, y + h + m }, false)
        local ok, err = pcall(function ()
            local r = full and 0 or S(9)
            local cy = y + h / 2
            if full then
                -- edge to edge along the top: the glass, a soft shadow under it and the crystal line on its bottom edge
                for i = 1, 6 do
                    dl:AddRectFilled({ x, y + h + S(i - 1) }, { x + w, y + h + S(i) }, u32('#000000', 0.10 * (1 - i / 7)))
                end
                dl:AddRectFilled({ x, y }, { x + w, y + h }, u32(P.glass, 0.92))
                dl:AddRectFilledMultiColor({ x, y }, { x + w, y + h / 2 }, u32('#FFFFFF', 0.035), u32('#FFFFFF', 0.035), u32('#FFFFFF', 0), u32('#FFFFFF', 0))
                local breath = 0.8 + 0.2 * math.sin(now * 1.4)
                local mid = x + w / 2
                dl:AddRectFilled({ x, y + h - 1 }, { x + w, y + h }, u32(P.edge, 1))
                dl:AddRectFilledMultiColor({ x, y + h - S(1.5) }, { mid, y + h }, u32(P.accent, 0.1), u32(P.accent, 0.9 * breath), u32(P.accent, 0.9 * breath), u32(P.accent, 0.1))
                dl:AddRectFilledMultiColor({ mid, y + h - S(1.5) }, { x + w, y + h }, u32(P.accent, 0.9 * breath), u32(P.accent2, 0.1), u32(P.accent2, 0.1), u32(P.accent, 0.9 * breath))
                dl:AddRectFilledMultiColor({ x, y + h }, { x + w, y + h + S(5) }, u32(P.accent, 0.10 * breath), u32(P.accent, 0.10 * breath), u32(P.accent, 0), u32(P.accent, 0))
            else
                L.shadow(dl, x, y, w, h, r, 1)
                L.panel(dl, x, y, w, h, r, 0.8 + 0.2 * math.sin(now * 1.4))
            end

            ------------------------------------------------------------------
            -- left: the OMNI plate (grip + settings)
            ------------------------------------------------------------------
            local gx, gw = x + S(6), S(64)
            local gy, gh = y + S(5), h - S(10)
            imgui.SetCursorScreenPos({ gx, gy })
            imgui.InvisibleButton('##oc_grip', { gw, gh })
            local ghov, gact = imgui.IsItemHovered(), imgui.IsItemActive()
            local mx, my = imgui.GetMousePos()
            if gact then
                if st.drag == nil then st.drag = { mx = mx, my = my, x = x, y = y, moved = false } end
                local dr = st.drag
                if not cfg.locked and not full and not dr.moved and math.abs(mx - dr.mx) + math.abs(my - dr.my) > S(4) then dr.moved = true end
                if dr.moved then
                    st.pos = { math.max(0, math.min(sw - w, dr.x + mx - dr.mx)), math.max(0, math.min(sh - h, dr.y + my - dr.my)) }
                end
            end
            if imgui.IsItemDeactivated() and st.drag then
                if st.drag.moved then
                    local nx, ny = st.drag.x + mx - st.drag.mx, st.drag.y + my - st.drag.my
                    cfg.bar_x = math.floor(math.max(0, math.min(sw - w, nx)))
                    cfg.bar_y = math.floor(math.max(0, math.min(sh - h, ny)))
                    moved = true
                else
                    on_settings()
                end
                st.drag = nil
            end
            local gv = L.lerp(L.hover['##oc_grip'] or 0, (ghov or gact) and 1 or 0, math.min(1, L.dt * 14))
            L.hover['##oc_grip'] = gv
            dl:AddRectFilledMultiColor({ gx, gy }, { gx + gw, gy + gh }, u32(P.accent, 0.16 + 0.12 * gv), u32(P.accent2, 0.10 + 0.10 * gv), u32(P.accent2, 0.04), u32(P.accent, 0.08))
            dl:AddRect({ gx, gy }, { gx + gw, gy + gh }, u32(P.accent, 0.45 + 0.4 * gv), S(6), 240, 1)
            L.text_center(dl, gx, cy, gw, 'OMNI', L.mix(P.accent, '#FFFFFF', 0.25 + 0.5 * gv), F.semi, 15)
            if ghov and not gact then
                L.tooltip((cfg.locked or full) and 'Omni Core - click for settings' or 'Omni Core - click for settings, drag to move')
            end
            local cx = gx + gw + S(10)
            ------------------------------------------------------------------
            -- left, after the plate: Vana'diel day and time, the weather, the moon
            ------------------------------------------------------------------
            local function left_cell(cw, key, tip)
                local lx = cx
                cx = cx + cw
                L.divider(dl, cx, y + S(8), h - S(16))
                if tip then
                    imgui.SetCursorScreenPos({ lx, y })
                    imgui.InvisibleButton(key, { cw, h })
                    if imgui.IsItemHovered() then L.tooltip(tip()) end
                end
                return lx
            end
            if cfg.show_vana then
                local vh, vm, wd = B.vana_time()
                local day = L.DAYS[wd + 1]
                local str = string.format('%02d:%02d', vh, vm)
                local tw = L.measure(str, F.semi, 15)
                local dw = cfg.show_dayname and (L.measure(day[1], F.text, 14) + S(8)) or 0
                local cw = S(22) + dw + tw + S(12)
                local px = left_cell(cw, '##oc_vana', function () return "Vana'diel: " .. day[1] .. ' ' .. str end) + S(11)
                dl:AddCircleFilled({ px, cy }, S(7), u32(day[2], 0.18), 20)
                dl:AddCircleFilled({ px, cy }, S(4), u32(day[2], 1), 16)
                px = px + S(11)
                if cfg.show_dayname then
                    L.text_mid(dl, px, cy, day[1], day[2], F.text, 14)
                    px = px + dw
                end
                L.text_mid(dl, px, cy, str, P.text, F.semi, 15)
            end
            if cfg.show_weather ~= false then
                local id, wd_ = B.weather()
                if wd_ then
                    local dbl = wd_[4]
                    local cw = S(dbl and 42 or 32)
                    local lx = left_cell(cw, '##oc_weather', function () return 'Weather: ' .. wd_[1] end)
                    if dbl then
                        L.icon(dl, lx + S(14), cy, wd_[2], wd_[3], 13)
                        L.icon(dl, lx + S(28), cy, wd_[2], wd_[3], 13)
                    else
                        L.icon(dl, lx + cw / 2, cy, wd_[2], wd_[3], 14)
                    end
                end
            end
            if cfg.show_moon ~= false then
                local pct, name, waxing = B.moon()
                local str = pct .. '%'
                local tw = L.measure(str, F.text, 14)
                local cw = S(28) + tw + S(10)
                local lx = left_cell(cw, '##oc_moon', function () return name .. ' (' .. pct .. '%)' end)
                local mx0, rr = lx + S(14), S(6)
                dl:AddCircleFilled({ mx0, cy }, rr, u32('#2A3340', 1), 20)
                local lit = pct / 100
                if lit > 0.02 then
                    -- the lit part: a disc shifted toward the lit side, clipped to the moon
                    dl:PushClipRect({ mx0 - rr, cy - rr }, { mx0 + rr, cy + rr }, true)
                    local off = (1 - lit) * rr * 2 * (waxing and 1 or -1)
                    dl:AddCircleFilled({ mx0 + off, cy }, rr, u32('#F4EBC8', 1), 20)
                    dl:PopClipRect()
                end
                dl:AddCircle({ mx0, cy }, rr, u32('#F4EBC8', 0.5), 20, 1)
                L.text_mid(dl, mx0 + S(11), cy, str, P.text2, F.text, 14)
            end
            -- Earth time, next to the moon
            if cfg.show_earth then
                local str = earth_clock(cfg.clock24)
                local tw = L.measure(str, F.text, 14)
                local cw = S(30) + tw + S(10)
                local lx = left_cell(cw, '##oc_earth', function () return 'Earth time' end)
                L.icon(dl, lx + S(13), cy, 'clock', P.dim, 13)
                L.text_mid(dl, lx + S(26), cy, str, P.text2, F.text, 14)
            end
            cx = cx + S(12)

            ------------------------------------------------------------------
            -- right side, laid out from the right edge inwards
            ------------------------------------------------------------------
            local re = x + w - S(8)
            local rx = re

            -- settings gear
            local b = S(24)
            rx = rx - b
            local pressed, hov, hv = L.hit('##oc_gear', rx, cy - b / 2, b, b)
            if hv > 0.01 then dl:AddCircleFilled({ rx + b / 2, cy }, b / 2, u32(P.accent, 0.15 * hv), 20) end
            L.icon(dl, rx + b / 2, cy, 'gear', L.mix(P.dim, P.accent, hv), 14)
            if pressed then on_settings() end
            if hov then L.tooltip('Settings  (/oc)') end
            rx = rx - S(8)
            local function cell(str, color, icon, icon_color, tip, key)
                local tw = L.measure(str, F.text, 15)
                local iw = icon and S(18) or 0
                local cw = tw + iw + S(14)
                rx = rx - cw
                L.divider(dl, rx, y + S(8), h - S(16))
                local px = rx + S(8)
                if icon then
                    L.icon(dl, px + S(6), cy, icon, icon_color or P.dim, 13)
                    px = px + iw
                end
                L.text_mid(dl, px, cy, str, color, F.text, 15)
                if tip then
                    imgui.SetCursorScreenPos({ rx, y })
                    imgui.InvisibleButton(key, { cw, h })
                    if imgui.IsItemHovered() then L.tooltip(tip) end
                end
            end

            -- the game's Network box and the frame rate, in the bar (the game's own box hidden: B.net reads it)
            if cfg.show_fps then
                local f = B.fps()
                local col = f >= 55 and P.text2 or (f >= 30 and P.warn or P.danger)
                cell(tostring(math.floor(f + 0.5)), col, 'gauge', P.dim, 'Frames per second', '##oc_fps')
            end
            if cfg.show_net then
                local n = B.net()
                if n.pct and n.seen and L.t - n.seen < 10 then
                    local col = n.pct >= 95 and P.accent2 or (n.pct >= 70 and P.warn or P.danger)
                    local a_str, b_str = tostring(n.s or '-'), tostring(n.r or '-')
                    local pw = L.measure(n.pct .. '%', F.semi, 15)
                    local sw2 = L.measure(a_str, F.text, 13)
                    local rw2 = L.measure(b_str, F.text, 13)
                    local cw = S(20) + pw + S(10) + S(12) + sw2 + S(8) + S(12) + rw2 + S(12)
                    rx = rx - cw
                    L.divider(dl, rx, y + S(8), h - S(16))
                    local px = rx + S(14)
                    L.icon(dl, px, cy, 'wifi', col, 13)
                    px = px + S(12)
                    L.text_mid(dl, px, cy, n.pct .. '%', col, F.semi, 15)
                    px = px + pw + S(10)
                    L.icon(dl, px + S(4), cy, 'arrow-up', P.dim, 10)
                    px = px + S(12)
                    L.text_mid(dl, px, cy, a_str, P.text2, F.text, 13)
                    px = px + sw2 + S(8)
                    L.icon(dl, px + S(4), cy, 'arrow-down', P.dim, 10)
                    px = px + S(12)
                    L.text_mid(dl, px, cy, b_str, P.text2, F.text, 13)
                    imgui.SetCursorScreenPos({ rx, y })
                    imgui.InvisibleButton('##oc_net', { cw, h })
                    if imgui.IsItemHovered() then
                        L.tooltip(('Network: %d%%   sent %s   received %s'):format(n.pct, a_str, b_str))
                    end
                end
            end
            if cfg.show_gil and d.gil and cfg.gil_right then
                cell(commas(d.gil), P.gold2, 'coins', P.gold, 'Gil', '##oc_gil')
            end
            if cfg.show_bag and d.bag_used then
                local full = d.bag_max > 0 and d.bag_used / d.bag_max or 0
                local col = d.bag_used >= d.bag_max and P.danger or (full >= 0.75 and P.warn or P.text2)
                cell(d.bag_used .. '/' .. d.bag_max, col, 'box-open', col, 'Inventory', '##oc_bag')
            end

            ------------------------------------------------------------------
            -- the middle: omni's bar, one framed line, centred:
            --   [job] XP 43,086/44,000  4,477 XP/hr  chain 0 | HP 973 | MP 1112 | TP 0 | 64,117,517 G | v FOLLOW SNK INV
            -- each part's text on top and its thin bar under it (XP / HP / MP / TP), a small diamond at each fill's end.
            -- In Dynamis, Nyzul or on a training regime that takes the XP part's place. The row under it is the same width.
            ------------------------------------------------------------------
            local ty, by_, bh_ = cy - S(4), cy + S(8), S(4)
            local function seg_bar(x0, x1, f, c1, c2)
                f = math.max(0, math.min(1, f or 0))
                dl:AddRectFilled({ x0, by_ }, { x1, by_ + bh_ }, u32(P.well, 1))
                if f > 0 then
                    dl:AddRectFilledMultiColor({ x0, by_ }, { x0 + (x1 - x0) * f, by_ + bh_ }, u32(c1, 1), u32(c2, 1), u32(c2, 1), u32(c1, 1))
                    dl:AddRectFilled({ x0, by_ }, { x0 + (x1 - x0) * f, by_ + S(1.5) }, u32('#FFFFFF', 0.30))
                end
                local dx, dy, r = x0 + (x1 - x0) * f, by_ + bh_ / 2, S(3)
                dl:AddQuadFilled({ dx, dy - r }, { dx + r, dy }, { dx, dy + r }, { dx - r, dy }, u32('#FFFFFF', 0.95))
            end
            -- what goes in it, measured first so the whole line can be centred
            local okself, sv = pcall(function () return { vana.game.self() } end)
            local me = okself and sv or {}
            local hp, mp, tp, hpp, mpp = me[9] or 0, me[10] or 0, me[11] or 0, me[12] or 0, me[13] or 0
            local main = d.job and (d.job .. (d.lvl or '')) or nil
            local sub = d.sub and (d.sub .. (d.sublvl or '')) or nil
            local isz = h - S(10)
            local job_w = main and (isz + S(6) + math.max(L.measure(main, F.semi, 13), sub and L.measure(sub, F.text, 12) or 0) + S(12)) or 0
            -- the XP part
            local frac, lab, value, merits
            if d.limit_mode and d.lp then
                frac, lab, value = d.lp / 10000, 'LP', commas(d.lp) .. '/10,000'
                merits = string.format('merits %d/%d', d.merits or 0, d.merits_max or 0)
            elseif d.exp and d.exp_needed and d.exp_needed > 0 then
                frac, lab, value = d.exp / d.exp_needed, 'XP', commas(d.exp) .. '/' .. commas(d.exp_needed)
                -- (1.2.1: the merit tally shown off limit mode too, once merits are open - limit points and merits)
                if (d.merits_max or 0) > 0 or (d.merits or 0) > 0 then
                    merits = string.format('merits %d/%d', d.merits or 0, d.merits_max or 0)
                    if (d.lp or 0) > 0 then merits = merits .. string.format('  LP %s', commas(d.lp)) end
                end
            end
            local rate = commas(d.per_hour or 0) .. ' ' .. (lab or 'XP') .. '/hr'
            -- (1.2.1: about how long to the next level / the next merit at this rate)
            if (d.per_hour or 0) > 0 then
                local left_ = (lab == 'LP') and (10000 - (d.lp or 0)) or ((d.exp_needed or 0) - (d.exp or 0))
                if left_ > 0 then
                    local mins = math.floor(left_ / d.per_hour * 60 + 0.5)
                    local t = mins >= 60 and string.format('%dh%02d', math.floor(mins / 60), mins % 60) or (mins .. 'm')
                    rate = rate .. '  ~' .. t .. ((lab == 'LP') and ' to a merit' or ' to level')
                end
            end
            local ch = B.chain and B.chain() or nil
            local chain_txt = 'chain ' .. (ch or 0)
            local xp_w = 0
            if frac then
                xp_w = L.measure(lab, F.semi, 13) + S(6) + L.measure(value, F.semi, 13) + S(16) + L.measure(rate, F.semi, 13)
                    + S(16) + L.measure(chain_txt, F.text, 12) + (merits and (S(16) + L.measure(merits, F.text, 12)) or 0)
            end
            local content_w = st.content_w or 0          -- a content bar (Dynamis...) from last frame
            local mid_w = (content_w > 0) and content_w or xp_w
            local stat_w = S(108)
            local gil_txt = d.gil and (commas(d.gil) .. ' G') or nil
            local gil_w = gil_txt and (L.measure(gil_txt, F.semi, 13) + S(16)) or 0
            local btn_w = st.btn_w or S(200)
            local total = S(10) + job_w + mid_w + S(14) + (stat_w + S(10)) * 3 + gil_w + btn_w + S(10)
            local room_l, room_r = cx + S(10), rx - S(10)
            local mx0 = math.floor(math.max(room_l, math.min(room_r - total, x + w / 2 - total / 2)))
            local mx1 = mx0 + total
            local by0, by1 = y + S(3), y + h - S(3)
            dl:AddRectFilled({ mx0, by0 }, { mx1, by1 }, u32(P.well, 0.55), S(6))
            dl:AddRect({ mx0, by0 }, { mx1, by1 }, u32(P.accent, 0.40), S(6), 240, 1)
            cx = mx0 + S(10)
            -- the job box
            if main then
                local Y = package.loaded['oc_party']
                local tex = Y and Y.job_icon and Y.job_icon(d.job)
                if tex then
                    dl:AddImage(tex, { cx, cy - isz / 2 }, { cx + isz, cy + isz / 2 }, { 0, 0 }, { 1, 1 }, u32('#FFFFFF', 1))
                    dl:AddRect({ cx - 1, cy - isz / 2 - 1 }, { cx + isz + 1, cy + isz / 2 + 1 }, u32(P.accent, 0.55), S(4), 240, 1)
                else
                    dl:AddRectFilled({ cx, cy - isz / 2 }, { cx + isz, cy + isz / 2 }, u32(P.glass2, 1), S(4))
                    L.text_center(dl, cx, cy, isz, d.job, P.accent, F.semi, 11)
                end
                local tx = cx + isz + S(6)
                if sub then
                    L.text_mid(dl, tx, cy - S(7), main, P.text, F.semi, 13)
                    L.text_mid(dl, tx, cy + S(7), sub, P.dim, F.text, 12)
                else
                    L.text_mid(dl, tx, cy, main, P.text, F.semi, 13)
                end
                cx = mx0 + S(10) + job_w
            end
            -- what you're doing: a content bar, else the XP counter (XP value, XP/hr, chain; the bar under all of it)
            local used = 0
            if B.extras then
                local okx, wx_ = pcall(B.extras, dl, cx, y, h, cy)
                if okx and type(wx_) == 'number' and wx_ > 0 then used = wx_ end
            end
            st.content_w = used > 0 and (used + S(4)) or 0
            if used > 0 then
                cx = cx + used + S(4)
            elseif frac then
                st.xp_shown = L.lerp(st.xp_shown, frac, math.min(1, L.dt * 6))
                local px = cx
                L.text_mid(dl, px, ty, lab, P.accent, F.semi, 13)
                px = px + L.measure(lab, F.semi, 13) + S(6)
                L.text_mid(dl, px, ty, value, P.text, F.semi, 13)
                px = px + L.measure(value, F.semi, 13) + S(16)
                L.text_mid(dl, px, ty, rate, P.gold2, F.semi, 13)
                px = px + L.measure(rate, F.semi, 13) + S(16)
                L.text_mid(dl, px, ty, chain_txt, ch and P.ok or P.dim, F.text, 12)
                px = px + L.measure(chain_txt, F.text, 12)
                if merits then
                    px = px + S(16)
                    L.text_mid(dl, px, ty, merits, P.text2, F.text, 12)
                end
                seg_bar(cx, cx + xp_w, st.xp_shown, P.accent, P.accent2)
                imgui.SetCursorScreenPos({ cx, y })
                imgui.InvisibleButton('##oc_xp', { math.max(1, xp_w), h })
                if imgui.IsItemHovered() then
                    L.tooltip(string.format('%s %s  -  %d%%   (%s)', lab, value, math.floor(math.max(0, math.min(1, frac)) * 100), rate))
                end
                cx = cx + xp_w
            end
            cx = cx + S(14)
            -- HP, MP, TP: label, number at the right, the bar under
            local function stat(lbl, num, f, lc, c1, c2)
                L.text_mid(dl, cx, ty, lbl, lc, F.semi, 12)
                local ns = tostring(num)
                L.text_mid(dl, cx + stat_w - L.measure(ns, F.semi, 13), ty, ns, P.text, F.semi, 13)
                seg_bar(cx, cx + stat_w, f, c1, c2)
                cx = cx + stat_w + S(10)
            end
            stat('HP', hp, hpp / 100, P.hp2, P.hp1, P.hp2)
            stat('MP', mp, mpp / 100, P.mp2, P.mp1, P.mp2)
            stat('TP', tp, math.min(1, tp / 3000), P.tp2, P.tp1, P.tp2)
            -- gil
            if gil_txt then
                L.text_mid(dl, cx + S(2), cy, gil_txt, P.gold2, F.semi, 13)
                cx = cx + gil_w
            end
            -- omni's buttons: the drop-down, FOLLOW, Sneak / Invisible (laid out leftwards from the line's end)
            local b0 = cx
            local rx_save = rx
            rx = mx1 - S(8)
            if B.extras_right then
                local okr, wr = pcall(B.extras_right, dl, rx, y, h, cy)
                if okr and type(wr) == 'number' and wr > 0 then rx = rx - wr end
            end
            local function text_button(key, label, on, tip, onclick)
                local bw, bh = L.measure(label, F.semi, 12) + S(16), S(24)
                rx = rx - bw
                local pressed, hov, hv = L.hit(key, rx, cy - bh / 2, bw, bh)
                if on then dl:AddRectFilled({ rx - S(2), cy - bh / 2 - S(2) }, { rx + bw + S(2), cy + bh / 2 + S(2) }, u32(P.ok, 0.18 + 0.1 * math.sin(L.t * 3)), S(7)) end
                dl:AddRectFilled({ rx, cy - bh / 2 }, { rx + bw, cy + bh / 2 }, u32(on and L.mix(P.glass2, P.ok, 0.35) or P.glass2, 0.95), S(5))
                dl:AddRect({ rx, cy - bh / 2 }, { rx + bw, cy + bh / 2 }, u32(on and P.ok or L.mix(P.edge, P.accent, hv), 0.9), S(5), 240, 1)
                L.text_center(dl, rx, cy, bw, label, on and '#FFFFFF' or L.mix(P.text2, P.accent2, hv), F.semi, 12)
                if hov then L.tooltip(tip) end
                if pressed then onclick() end
                rx = rx - S(4)
            end
            if B.follow then
                local on = B.follow.on()
                text_button('##oc_follow', 'FOLLOW', on, on and 'Follow Me is ON - click to stop your other character following'
                    or 'Follow Me is off - click to have your other character follow you (Multisend)', B.follow.toggle)
            end
            if on_tools then
                local open = B.tools_open and B.tools_open()
                local bw, bh = S(28), S(24)
                rx = rx - bw
                local tp_, thov, thv = L.hit('##oc_toolsbtn', rx, cy - bh / 2, bw, bh)
                local lit = math.max(thv, open and 1 or 0)
                dl:AddRectFilled({ rx, cy - bh / 2 }, { rx + bw, cy + bh / 2 }, u32(open and L.mix(P.glass2, P.accent, 0.25) or P.glass2, 0.95), S(5))
                dl:AddRect({ rx, cy - bh / 2 }, { rx + bw, cy + bh / 2 }, u32(L.mix(P.edge, P.accent, lit), 0.9), S(5), 240, 1)
                local ccx, d2 = rx + bw / 2, S(5)
                local dir = open and -1 or 1
                local col = u32(L.mix(P.text2, P.accent, lit), 1)
                dl:AddLine({ ccx - d2, cy - dir * d2 / 2 }, { ccx, cy + dir * d2 / 2 }, col, S(2))
                dl:AddLine({ ccx, cy + dir * d2 / 2 }, { ccx + d2, cy - dir * d2 / 2 }, col, S(2))
                if tp_ then on_tools() end
                if thov then L.tooltip(open and 'Close the panel' or "Open the panel: omni's features  (/oc tools)") end
            end
            st.btn_w = (mx1 - S(8)) - rx + S(6)
            rx = rx_save
            st.mid = { mx0, mx1, y + h }
        end)
        dl:PopClipRect()
        if not ok then
            st.err = st.err or 0
            if L.t - st.err > 10 then
                st.err = L.t
                vana.log('omnicore bar: ' .. tostring(err))
                print('[Omni Core] bar error: ' .. tostring(err))
            end
        end
    end
    imgui.End()
    return moved
end

return B
