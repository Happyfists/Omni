-------------------------------------------------------------------------------
-- Omni Core: the row under the main bar (omni's): your buffs with the time left under each (left), and the target bar
-- (right): the target's name in its colour (party cyan, NPC green, monster yellow / red claimed by your group / purple
-- someone else's), its HP on a pill, Treasure Hunter level and distance. Under the middle of the bar, so the middle
-- is two rows deep. /oc strip turns it off / on.
--   Buff times worked out the way the statustimers addon does (the game's clock, each buff's end time).
-------------------------------------------------------------------------------

local L = require('oc_look')
local imgui = vana.imgui
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local R = { st = {} }
local st = R.st
local U, TH, MI, TD = nil, nil, nil, nil
function R.attach(buffs, th, mobinfo, tdebuff) U, TH, MI, TD = buffs, th, mobinfo, tdebuff end

-- the game's clock (for the buffs' end times)
local INFINITE = 0x7FFFFFFF
local clock_ptr = nil
local function game_clock()
    if clock_ptr == nil then
        local ok, a = pcall(function (...) return vana.memory.find(...) end, 'FFXiMain.dll', 0, '8B 0D ?? ?? ?? ?? 8B 41 0C 8B 49 10 8D 04 80 8D 04 80 8D 04 80 8D 04 C1 C3', 2, 0)
        clock_ptr = (ok and a) or 0
    end
    if clock_ptr == 0 then return nil end
    local p = vana.memory.read_uint32(clock_ptr)
    if not p or p == 0 then return nil end
    p = vana.memory.read_uint32(p)
    if not p or p == 0 then return nil end
    return vana.memory.read_uint32(p + 0x0C)
end
local function seconds_left(raw, now)
    if raw == nil or raw == INFINITE or now == nil or raw == 0 then return -1 end
    local left = raw - (now - 0x3C307D70) * 60
    while left < -2147483648 do left = left + 0xFFFFFFFF end
    if left < 1 then return 0 end
    return math.ceil(left / 60)
end
local function fmt(sec)
    if sec == nil or sec < 0 then return '' end
    if sec > 3600 then return string.format('%dh', math.floor(sec / 3600)) end
    if sec >= 60 then return string.format('%dm', math.floor(sec / 60)) end
    return tostring(sec)
end

local buffs_at, buffs = -9, {}
local function my_buffs()
    if L.t - buffs_at < 0.5 then return buffs end
    buffs_at = L.t
    local out = {}
    local ok, p = pcall(vana.game.player)
    if ok and p and type(p.status_icons) == 'table' then
        local okc, now = pcall(game_clock)
        if not okc then now = nil end
        local first = p.status_icons[0] ~= nil and 0 or 1
        for j = first, first + 31 do
            local id = p.status_icons[j]
            if type(id) == 'number' and id ~= 255 and id > 0 then
                local tm = type(p.status_timers) == 'table' and p.status_timers[j] or nil
                out[#out + 1] = { id = id, sec = seconds_left(tm, now) }
            end
        end
    end
    buffs = out
    return out
end

R.buffs = my_buffs
R.fmt = fmt

local party_ids, party_at = {}, -9
local function party()
    if L.t - party_at < 1 then return party_ids end
    party_at = L.t
    party_ids = {}
    local ok, pt = pcall(vana.game.party)
    if ok and pt and pt.members then
        for _, m in pairs(pt.members) do if m and m.id and m.id ~= 0 then party_ids[m.id] = true end end
    end
    return party_ids
end
-- 1.2.36 (the author: "when i look at another player i can see what job they have ... add the job"): players' jobs.
-- Party / alliance members from the party list; anyone else from the /check answer (0x0C9 mode 1: jobs at 0x22,
-- levels at 0x24 - LandSandBoat's GP_SERV_COMMAND_EQUIP_INSPECT GENERAL), kept by their id for this session.
local JOBS = { 'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG',
    'SMN', 'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN' }
local seen_jobs = {}
R.jobs = seen_jobs
function R.on_packet(id, d)
    if id ~= 0x0C9 or #d < 0x26 then return end
    if d:byte(0x0A + 1) ~= 0x01 then return end
    local pid = d:byte(5) + d:byte(6) * 256 + d:byte(7) * 65536 + d:byte(8) * 16777216
    local mj, sj, ml, sl = d:byte(0x22 + 1), d:byte(0x23 + 1), d:byte(0x24 + 1), d:byte(0x25 + 1)
    if mj and mj > 0 and JOBS[mj] then
        seen_jobs[pid] = { m = mj, s = sj, ml = ml, sl = sl }
    end
end
local pjobs, pjobs_at = {}, -9
local function job_text(e)
    if not e or not e.is_pc then return nil end
    if L.t - pjobs_at > 1 then
        pjobs_at = L.t
        pjobs = {}
        local ok, pt = pcall(vana.game.party)
        if ok and pt and pt.members then
            for _, m in pairs(pt.members) do
                if m and m.id and m.id ~= 0 then
                    local mj = m.main_job or m.job or m.mjob
                    local sj = m.sub_job or m.sjob
                    local ml = m.main_job_level or m.main_level or m.level or m.mlvl
                    local sl = m.sub_job_level or m.sub_level or m.slvl
                    if type(mj) == 'number' and mj > 0 then pjobs[m.id] = { m = mj, s = sj, ml = ml, sl = sl } end
                end
            end
        end
    end
    local j = pjobs[e.id] or seen_jobs[e.id]
    if not j or not JOBS[j.m] then return nil end
    local t = JOBS[j.m] .. ((j.ml and j.ml > 0) and (' ' .. j.ml) or '')
    if j.s and JOBS[j.s] then t = t .. ' / ' .. JOBS[j.s] .. ((j.sl and j.sl > 0) and (' ' .. j.sl) or '') end
    return t
end

local function target_colour(e)
    if e.is_pc then return party()[e.id] and '#00FFFF' or '#FFFFFF' end
    if e.is_npc then return '#66FF66' end
    local claim = e.claim_id or 0
    if claim == 0 then return '#FFFF66' end
    if party()[claim] then return '#FF8080' end
    return '#FF66FF'
end

function R.draw(cfg, mid)
    st.bottom = nil
    if cfg.show_strip == false or not mid then return end
    local x0, x1, ytop = mid[1], mid[2], mid[3]
    local list = my_buffs()
    local okt, tg = pcall(vana.game.target)
    local e = nil
    if okt and tg and tg.index and tg.index ~= 0 then
        local oke, en = pcall(vana.game.entity, tg.index)
        if oke and en and en.name then e = en end
    end
    if #list == 0 and not e then return end
    local w = x1 - x0
    -- (what's on the target, worked out first: a row of them under its HP bar makes the strip a little taller)
    local tons = {}
    if e and TD and cfg.target_debuffs ~= false then
        local okd, r = pcall(TD.on, e, U)
        if okd and type(r) == 'table' then tons = r end
    end
    local h = (#tons > 0) and S(43) or S(36)
    -- mobdb's facts for a monster target: a thin line under the target bar
    local mi, mi_id, mi_lines = nil, nil, nil
    if e and MI and MI.info and cfg.mobinfo ~= false then
        local okm, a1, a2, a3 = pcall(MI.info, e, tg.index)
        if okm then mi, mi_id, mi_lines = a1, a2, a3 end
    end
    local mh = mi and S(20) or 0
    st.bottom = ytop + S(3) + h + mh + S(4)
    local x, y = x0, ytop + S(3)
    -- (0.19.40: moved somewhere of its own: there, and no longer pushing the drop-down panel down)
    local moved_ = (cfg.strip_x or -1) >= 0
    if moved_ then x, y = S(cfg.strip_x), S(cfg.strip_y or 0) st.bottom = nil end
    imgui.SetNextWindowPos({ x, y }, 1)
    imgui.SetNextWindowSize({ w, h + mh + S(8) }, 1)
    if imgui.Begin('##omnicore_strip', nil, 1 + 2 + 8 + 16 + 32 + 128 + 256 + 4096 + 65536) then
        local dl = imgui.GetWindowDrawList()
        local ok, err = pcall(function ()
            -- (no box behind the buffs - they sit straight on the screen under the bar; only the target bar has one)
            local split = e and (x + w * 0.5) or (x + w)
            if e then
                L.shadow(dl, split, y, x + w - split, h, S(8), 0.8)
                L.panel(dl, split, y, x + w - split, h, S(8), 0.8 + 0.2 * math.sin(L.t * 1.4))
            end
            -- your buffs: icon, its time under it
            local size, gap = S(18), S(3)
            local bx = x + S(8)
            local mx, my = imgui.GetMousePos()
            local tip = nil
            for _, b in ipairs(list) do
                local t = fmt(b.sec)
                local tw = t ~= '' and L.measure(t, F.semi, 10) or 0
                local cell = math.max(size, tw)
                if bx + cell > split - S(8) then break end
                local ix, iy = bx + (cell - size) / 2, y + S(3)
                local tex = U and U.icon and U.icon(b.id)
                if tex then U.draw_icon(dl, tex, ix, iy, ix + size, iy + size, u32('#FFFFFF', 1))
                else
                    -- (no picture for it yet: a round badge with its first letters instead of a black square; the id is
                    -- written to VanaCore's log once, so a missing picture can be traced)
                    local nm = (U and U.buff_name and U.buff_name(b.id)) or '?'
                    local ab = (nm:gsub('[^%w ]', ''):gsub('(%w)%w*%s*', '%1')):sub(1, 2):upper()
                    dl:AddCircleFilled({ ix + size / 2, iy + size / 2 }, size / 2, u32(P.accent, 0.85), 20)
                    L.text_center(dl, ix, iy + size / 2, size, ab, '#FFFFFF', F.semi, 9)
                    st.noicon = st.noicon or {}
                    if not st.noicon[b.id] then st.noicon[b.id] = true vana.log('omnicore: no picture yet for status ' .. b.id .. ' (' .. nm .. ')') end
                end
                if t ~= '' then
                    local col = (b.sec >= 0 and b.sec <= 30) and P.warn or P.text
                    L.text_center(dl, bx + 1, iy + size + S(7) + 1, cell, t, '#000000', F.semi, 10, 1)
                    L.text_center(dl, bx - 1, iy + size + S(7) + 1, cell, t, '#000000', F.semi, 10, 0.6)
                    L.text_center(dl, bx, iy + size + S(7), cell, t, col, F.semi, 10)
                end
                if mx >= ix and mx <= ix + size and my >= iy and my <= iy + size then
                    tip = (U and U.buff_name and U.buff_name(b.id) or ('Status ' .. b.id)) .. (t ~= '' and ('  -  ' .. t .. (b.sec < 60 and 's' or '') .. ' left') or '')
                    -- 0.19.26: what it does, and right-click to cancel it (as the game's own Cancel)
                    local fx = U and U.effect_text and U.effect_text(b.id)
                    if fx then tip = tip .. '\n' .. fx end
                    local can = U and U.can_cancel and U.can_cancel(b.id)
                    if can then tip = tip .. '\nRight-click to cancel' end
                    if can and imgui.IsMouseClicked(1) and U.cancel then U.cancel(b.id) end
                end
                bx = bx + cell + gap
            end
            if tip then L.tooltip(tip) end
            -- the target bar
            if e then
                L.divider(dl, split, y + S(6), h - S(12))
                -- 0.19.34: the HP bar fills the whole target section, with the name, %, TH and distance inside it; the
                -- buffs / debuffs in a row under it
                local tx, right = split + S(10), x + w - S(10)
                local dist = e.distance_yalms or (e.distance and math.sqrt(e.distance)) or nil
                local dtxt = dist and string.format('%.1f', dist) or ''
                local th = TH and TH.label_for and e.id and TH.label_for(e.id) or nil
                local ons = tons or {}
                local isz = S(14)
                local ph = (#ons > 0) and S(18) or S(22)
                local by0 = (#ons > 0) and (y + S(4)) or (y + (h - ph) / 2)
                local cy = by0 + ph / 2
                local hpp = (e.hpp or 0) / 100
                st.hp = L.lerp(st.hp or hpp, hpp, math.min(1, L.dt * 8))
                if st.idx ~= tg.index then st.hp, st.idx = hpp, tg.index end
                L.track(dl, tx, by0, right - tx, ph, st.hp, hpp < 0.25 and '#FF2A3A' or '#C8283A',
                    hpp < 0.25 and '#FF7A5A' or '#FF5A5A', '#3A0E14', '#6A1E28')
                -- right end: TH, distance, %
                local rx = right - S(10)
                local function rput(str, col, size)
                    local tw_ = L.measure(str, F.semi, size)
                    L.text_mid(dl, rx - tw_ + 1, cy + 1, str, '#000000', F.semi, size, 0.85)
                    L.text_mid(dl, rx - tw_, cy, str, col, F.semi, size)
                    rx = rx - tw_ - S(10)
                end
                if dtxt ~= '' then rput(dtxt, '#E8EEF4', 12) end
                if th then rput(th, P.ok, 12) end
                rput((e.hpp or 0) .. '%', '#FFFFFF', 13)
                -- left end: the name
                local name = e.name
                local room = rx - (tx + S(10))
                while #name > 3 and L.measure(name, F.semi, 13) > room do name = name:sub(1, -2) end
                L.text_mid(dl, tx + S(10) + 1, cy + 1, name, '#000000', F.semi, 13, 0.9)
                L.text_mid(dl, tx + S(10), cy, name, target_colour(e), F.semi, 13)
                -- 1.2.36: a player's job beside their name
                do
                    local jt = job_text(e)
                    if jt then
                        local lx = tx + S(10) + L.measure(name, F.semi, 13) + S(8)
                        if lx + L.measure(jt, F.semi, 11) < rx - S(4) then
                            L.text_mid(dl, lx + 1, cy + 1, jt, '#000000', F.semi, 11, 0.85)
                            L.text_mid(dl, lx, cy, jt, P.gold2, F.semi, 11)
                        end
                    end
                end
                -- 1.2.1: once it's been /checked, its level in the check's colour (easy prey blue ... incredibly tough red)
                do
                    local Cc = package.loaded['oc_chat']
                    local con = Cc and Cc.cons and e.is_monster and Cc.cons[(e.name or ''):lower()]
                    if con and os.time() - con.at < 1800 and con.lv then
                        local lx = tx + S(10) + L.measure(name, F.semi, 13) + S(6)
                        local lt = 'Lv' .. con.lv
                        if lx + L.measure(lt, F.semi, 11) < rx - S(4) then
                            L.text_mid(dl, lx + 1, cy + 1, lt, '#000000', F.semi, 11, 0.85)
                            L.text_mid(dl, lx, cy, lt, con.col, F.semi, 11)
                        end
                    end
                end
                -- the buffs / debuffs under the bar
                if #ons > 0 then
                    local ixx = tx + S(2)
                    local iy0 = by0 + ph + S(2) -- (0.19.37: lifted, clear of the box's bottom)
                    for _, b in ipairs(ons) do
                        if ixx + isz > right then break end
                        local tex = U and U.icon and U.icon(b.id)
                        if tex then
                            (U.draw_icon or function () end)(dl, tex, ixx, iy0, ixx + isz, iy0 + isz, u32('#FFFFFF', 1))
                        else
                            dl:AddCircleFilled({ ixx + isz / 2, iy0 + isz / 2 }, isz / 2 - S(1), u32(P.danger, 0.9), 18)
                        end
                        if b.left and b.left <= 10 then
                            dl:AddRect({ ixx, iy0 }, { ixx + isz, iy0 + isz }, u32(P.warn, 0.6 + 0.4 * math.sin(L.t * 8)), S(4), 0, S(1.5))
                        end
                        if mx >= ixx and mx <= ixx + isz and my >= iy0 and my <= iy0 + isz then
                            local nm = (U and U.buff_name and U.buff_name(b.id)) or ('Status ' .. b.id)
                            local fx = U and U.effect_text and U.effect_text(b.id)
                            L.tooltip(nm .. (b.left and ('  -  about ' .. fmt(b.left) .. (b.left < 60 and 's' or '') .. ' left') or '') .. (fx and ('\n' .. fx) or ''))
                        end
                        ixx = ixx + isz + S(3)
                    end
                end
                -- the mobdb line: Lv, job, NM, aggro, links, weak / resists, immune... and the id at the right
                if mi then
                    local my0 = y + h + S(2)
                    local mx0, mx1 = split, x + w
                    L.panel(dl, mx0, my0, mx1 - mx0, mh, S(6), 0.6)
                    local mcy = my0 + mh / 2
                    local idw = mi_id and L.measure(mi_id, F.text, 11) or 0
                    local px, limit = mx0 + S(10), mx1 - S(10) - (idw > 0 and idw + S(10) or 0)
                    for _, pc in ipairs(mi) do
                        local pw = L.measure(pc[1], F.semi, 11)
                        if px + pw > limit then break end
                        L.text_mid(dl, px, mcy, pc[1], pc[2], F.semi, 11)
                        px = px + pw + S(7)
                    end
                    if mi_id then L.text_mid(dl, mx1 - S(10) - idw, mcy, mi_id, P.dim, F.text, 11) end
                    local mx_, my_ = imgui.GetMousePos()
                    if mi_lines and mx_ >= mx0 and mx_ <= mx1 and my_ >= my0 and my_ <= my0 + mh then L.tooltip(table.concat(mi_lines, '\n')) end
                end
            end
        end)
        if not ok then
            st.err = st.err or -100
            if L.t - st.err > 10 then st.err = L.t vana.log('omnicore strip: ' .. tostring(err)) end
        end
        if L.mover(dl, 'strip', x, y, w, h + mh, cfg, 'strip_x', 'strip_y', 'strip_locked') then R.moved = true end
    end
    imgui.End()
end

return R
