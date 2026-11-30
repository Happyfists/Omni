-------------------------------------------------------------------------------
-- Omni Core: Adeptus trials tracker (Omni Core's own code, MIT - see LICENSE).
--   A small box listing your CatsEyeXI Adeptus trials and what's still to do:
--       ADEPTUS TRIALS                      2 left
--       Orcish Trooper     Batallia Downs [S]    3/10
--       Animated Shield    Dynamis-Xarcabard      1/1  (done)
--   (1.2.3: only Adeptus's own count finishes a trial; counted kills show ~ and a ? at the end.)
--   Read from Adeptus's reminder ("Here's a reminder of your current trials:" then "0/10 (Orcish Trooper in
--   Batallia Downs [S])"). Between reminders a kill by you or your party, in the trial's zone, adds one (shown
--   with a ~ until the next reminder puts the real count back). Any chat line with "n/m" and a trial's monster
--   name sets that trial's count too.
--   Also a page: Dailies > Adeptus trials (every trial, + / - to fix a count, the box on or off, clear).
--   /oc adeptus [on | off | reset | add <monster> | sub <monster>]
-------------------------------------------------------------------------------

local L = require('oc_look')
local P, F, S, u32 = L.P, L.F, L.S, L.u32
local imgui = vana.imgui

local T = { id = 'adeptus', name = 'Adeptus trials', icon = 'check' }
local W
function T.attach(w) W = w end

local st = { list = {}, reading = false, read_at = 0, fresh = nil }
local look = { a = 1 }

local function squash(s) return ((s or ''):lower():gsub('[^%a]', '')) end
local function same(a, b)
    a, b = squash(a), squash(b)
    if a == '' or b == '' then return false end
    return a == b or a:sub(1, #b) == b or b:sub(1, #a) == a
end

local function path() return (addon and addon.path or '.') .. '\\adeptus.txt' end
local function save()
    pcall(function ()
        local f = io.open(path(), 'w')
        if not f then return end
        for _, v in ipairs(st.list) do
            f:write(('%s|%s|%d|%d|%d\n'):format(v.mob, v.zone, v.count, v.total, v.guess or 0))
        end
        f:close()
    end)
end
local function load()
    local f = io.open(path(), 'r')
    if not f then return end
    st.list = {}
    for raw in f:lines() do
        local m, z, c, t, g = raw:gsub('\r$', ''):match('^(.-)|(.-)|(%d+)|(%d+)|?(%d*)$')
        if m then st.list[#st.list + 1] = { mob = m, zone = z, count = tonumber(c), total = tonumber(t), guess = tonumber(g) or 0 } end
    end
    f:close()
end
pcall(load)

local function me_name()
    local ok, p = pcall(vana.game.party)
    local m = ok and p and p.members and p.members[1]
    return m and m.name or nil
end
-- (1.2.3: real players in your own party only - not trusts or the alliance; a trust's kill may not count for you)
local function in_party(name)
    local ok, p = pcall(vana.game.party)
    if not ok or not p or not p.members then return false end
    for i, m in pairs(p.members) do
        if type(i) == 'number' and i <= 6 and m and m.name and m.name:lower() == name:lower() then
            return not (m.id and m.id >= 0x01000000)
        end
    end
    return false
end
local function zone_now()
    local ok, _, z = pcall(vana.game.self)
    local id = (ok and tonumber(z)) or 0
    local okn, row = pcall(function () return vana.gamedata.zones[id] end)
    return okn and row and (row.name or row.en) or ''
end
-- (1.2.3: a trial is only done when Adeptus says so: counted kills (~) never finish one - on 20 Nov the kills
-- counted said done, and the server had two of them short)
local function is_done(v) return v.count >= v.total and (v.guess or 0) == 0 end
local function maybe(v) return v.count >= v.total and (v.guess or 0) > 0 end
local function left()
    local n = 0
    for _, v in ipairs(st.list) do if not is_done(v) then n = n + 1 end end
    return n
end
-- (1.2.3: lines from the server about a trial kept in adeptus_lines.txt, to learn its own progress message)
local function keep_line(mode, line)
    pcall(function ()
        local p = (addon and addon.path or '.') .. '\\adeptus_lines.txt'
        local f = io.open(p, 'rb')
        local size = 0
        if f then size = f:seek('end') or 0 f:close() end
        if size > 60000 then return end
        local o = io.open(p, 'ab')
        if o then o:write(os.date('[%Y-%m-%d %H:%M:%S] ') .. 'mode ' .. tostring(mode) .. ': ' .. line .. '\r\n') o:close() end
    end)
end
local function find(mob)
    for _, v in ipairs(st.list) do if same(v.mob, mob) then return v end end
end

-- each chat line
function T.on_text(mode, text)
    for raw in (text or ''):gmatch('[^\r\n\7]+') do
        local line = raw:gsub('^%s*%[?%d%d?:%d%d:?%d?%d?%]?%s*', ''):gsub('^%s+', ''):gsub('%s+$', '')
        local low = line:lower()
        if low:find("reminder of your current trials", 1, true) or low:find("your current trials", 1, true) then
            st.reading, st.read_at, st.fresh = true, os.clock(), {}
        else
            local c, t, mob, zone = line:match('^(%d+)/(%d+)%s*%((.-) in (.-)%)%s*$')
            if not c then c, t, mob = line:match('^(%d+)/(%d+)%s*%((.-)%)%s*$') zone = '' end
            -- 1.2.24: the trials as Adeptus hands them out ("Your first task is to defeat the following:" then
            -- "10 Orcish Trooper in Batallia Downs [S]"...): a fresh list, every count at 0
            local n_, mob_, zone_ = nil, nil, nil
            if not c then n_, mob_, zone_ = line:match('^(%d+)%s+(%a.-) in (.-)%s*$') end
            if low:find('defeat the following', 1, true) then
                st.giving, st.give_at, st.gfresh = true, os.clock(), {}
            elseif n_ and st.giving and os.clock() - st.give_at < 5 then
                st.gfresh[#st.gfresh + 1] = { mob = mob_, zone = zone_, count = 0, total = tonumber(n_), guess = 0 }
                st.list, st.give_at = st.gfresh, os.clock()
                save()
            elseif c and mob and not find(mob) and st.last_row and os.clock() - st.last_row < 10 then
                -- (1.2.24, the author: one trial missing - "Proconsul XII" - after asking twice: a reminder line for a
                -- trial not in the list, right after the others, is added instead of dropped)
                st.list[#st.list + 1] = { mob = mob, zone = zone or '', count = tonumber(c), total = tonumber(t), guess = 0 }
                st.last_row = os.clock()
                save()
            elseif c and st.reading and os.clock() - st.read_at < 5 then
                -- the reminder's list: the whole list is replaced by what it says
                st.fresh[#st.fresh + 1] = { mob = mob, zone = zone or '', count = tonumber(c), total = tonumber(t), guess = 0 }
                st.list = st.fresh
                st.read_at = os.clock()
                st.last_row = os.clock()
                save()
            elseif #st.list > 0 then
                st.reading = false
                -- (a line that names a trial's monster or says "trial", other than the fighting itself: kept to learn from)
                if low:find('trial', 1, true) or low:find('adeptus', 1, true) then keep_line(mode, line)
                else
                    for _, v in ipairs(st.list) do
                        if low:find(v.mob:lower(), 1, true) and not low:find(' hits', 1, true) and not low:find(' miss', 1, true)
                            and not low:find('damage', 1, true) and not low:find(' uses ', 1, true) and not low:find(' readies ', 1, true)
                            and not low:find(' casts ', 1, true) and not low:find('effect', 1, true) and not low:find('resists', 1, true)
                            and not low:find('paralyzed', 1, true) and not low:find('unable to', 1, true) and not low:find('out of range', 1, true) then
                            keep_line(mode, line)
                            break
                        end
                    end
                end
                -- "n/m" anywhere with a trial's monster in it: that trial's count
                local c2, t2 = line:match('(%d+)%s*/%s*(%d+)')
                if c2 then
                    for _, v in ipairs(st.list) do
                        if low:find(v.mob:lower(), 1, true) and tonumber(t2) == v.total then
                            v.count, v.guess = math.min(tonumber(c2), v.total), 0
                            v.srv_at = os.clock()
                            if line:match('^%d+/%d+%s*%(') then st.last_row = os.clock() end
                            save()
                        end
                    end
                end
                -- a kill: "<Name> defeats the <monster>." by you or someone in your party, in the trial's zone
                local who, mob2 = line:match("^([%a][%a'%-]*) defeats? the (.-)%.?$")
                if not who then who, mob2 = line:match("^([%a][%a'%-]*) defeats? (.-)%.?$") end
                if who and mob2 then
                    local v = find(mob2)
                    local mine = (who:lower() == 'you') or (me_name() and who:lower() == me_name():lower()) or in_party(who)
                    -- (1.2.35, the author: one kill counted as two. The server's "Adept Trial [PLD] 2/10 (...)" line can come
                    -- BEFORE the "defeats" line, so the kill was added on top of the real count; and the same defeat
                    -- line can reach us twice. A kill within 8 s of the server's count, or a repeat line, isn't added.)
                    local dup = st.last_kill == line and os.clock() - (st.last_kill_at or -100) < 3
                    st.last_kill, st.last_kill_at = line, os.clock()
                    local told = v and v.srv_at and os.clock() - v.srv_at < 8
                    if v and mine and not dup and not told and v.count < v.total and (v.zone == '' or same(zone_now(), v.zone)) then
                        v.count, v.guess = v.count + 1, (v.guess or 0) + 1
                        save()
                    end
                end
            end
        end
    end
end

T.commands = { adeptus = function (rest)
    rest = rest or ''
    local cmd, arg = rest:match('^(%S*)%s*(.-)$')
    cmd = (cmd or ''):lower()
    local cfg = T.cfg
    if cmd == 'reset' then st.list = {} save() if W then W.note('Adeptus trials: cleared. Talk to Adeptus to read them again.') end
    elseif cmd == 'off' and cfg then cfg.adeptus_shown = false T.dirty = true if W then W.note('Adeptus trials: hidden.') end
    elseif (cmd == 'on' or cmd == '') and cfg then cfg.adeptus_shown = true T.dirty = true if W then W.note('Adeptus trials: shown.') end
    elseif (cmd == 'add' or cmd == 'sub') and arg ~= '' then
        local v = find(arg)
        if v then
            v.count = math.max(0, math.min(v.total, v.count + (cmd == 'add' and 1 or -1)))
            save()
            if W then W.note(('Adeptus: %s %d/%d'):format(v.mob, v.count, v.total)) end
        elseif W then W.note('Adeptus: no trial for "' .. arg .. '".') end
    end
end }

function T.tick(cfg) T.cfg = cfg end

-- the box on the screen (drawn each frame by omnicore.lua)
function T.box(cfg)
    T.cfg = cfg
    if cfg.adeptus_shown == false or #st.list == 0 then return end
    -- (1.2.6: gone once Adeptus says they're all done - back with the next set; still shown while it's being moved)
    if left() == 0 and cfg.adeptus_locked ~= false then return end
    local rh, fs = S(16), 10
    local w = S(250)
    local head = S(18)
    local h = head + #st.list * rh + S(4)
    local x = S((cfg.adeptus_x or -1) >= 0 and cfg.adeptus_x or 16)
    local y = S((cfg.adeptus_y or -1) >= 0 and cfg.adeptus_y or 140)
    local mx, my = imgui.GetMousePos()
    local over = (mx and my and mx >= x and mx <= x + w and my >= y and my <= y + h) or not cfg.adeptus_locked
    local want = over and 1 or (cfg.adeptus_idle_alpha or 0.55)
    look.a = look.a + (want - look.a) * math.min(1, (L.dt or 0.016) * (over and 10 or 4))
    imgui.SetNextWindowPos({ x, y }, 1)
    imgui.SetNextWindowSize({ w, h }, 1)
    local saved = L.alpha
    L.alpha = (saved or 1) * look.a
    if imgui.Begin('##omnicore_adeptus', nil, 1 + 2 + 8 + 16 + 32 + 128 + 256 + 65536) then
        local dl = imgui.GetWindowDrawList()
        pcall(function ()
            L.panel(dl, x, y, w, h, S(7), 0.5 * look.a)
            local n = left()
            L.text_mid(dl, x + S(8), y + head / 2 + S(1), 'ADEPTUS TRIALS', P.gold, F.semi, 10)
            local tag = n == 0 and 'all done!' or (n .. ' left')
            L.text_mid(dl, x + w - S(8) - L.measure(tag, F.semi, 10), y + head / 2 + S(1), tag, n == 0 and P.ok or P.dim, F.semi, 10)
            for i, v in ipairs(st.list) do
                local ry = y + head + (i - 1) * rh
                local cy = ry + rh / 2
                dl:AddLine({ x + S(6), ry }, { x + w - S(6), ry }, u32(P.line, 0.5), 1)
                local done, mb = is_done(v), maybe(v)
                -- the count (right), the zone (dim), the monster (what room is left)
                local cs = ((v.guess or 0) > 0 and '~' or '') .. ('%d/%d'):format(v.count, v.total) .. (mb and '?' or '')
                local rx = x + w - S(8) - L.measure(cs, F.semi, fs)
                L.text_mid(dl, rx, cy, cs, done and P.ok or ((v.count > 0) and P.warn or P.text), F.semi, fs)
                if done then rx = rx - S(12) L.icon(dl, rx + S(5), cy, 'check', P.ok, 8) end
                local zn = (v.zone or ''):gsub('^Dynamis%-', 'Dyn-')
                local zw = math.min(L.measure(zn, F.text, 9), S(105))
                while #zn > 3 and L.measure(zn, F.text, 9) > zw do zn = zn:sub(1, -3) .. '.' end
                rx = rx - S(8) - zw
                L.text_mid(dl, rx, cy, zn, P.dim, F.text, 9)
                local nm, room = v.mob, rx - S(6) - (x + S(8))
                if L.measure(nm, F.semi, fs) > room then
                    while #nm > 3 and L.measure(nm .. '.', F.semi, fs) > room do nm = nm:sub(1, -2) end
                    nm = nm .. '.'
                end
                L.text_mid(dl, x + S(8), cy, nm, done and P.dim or P.gold2, F.semi, fs)
                if mx >= x and mx <= x + w and my >= ry and my <= ry + rh then
                    L.tooltip(('%s in %s\n%d of %d%s%s\n(/oc adeptus add | sub %s to fix the count)'):format(v.mob, v.zone ~= '' and v.zone or '?',
                        v.count, v.total, done and ' - done' or (mb and ' - probably done: talk to Adeptus to be sure' or (' - ' .. (v.total - v.count) .. ' to go')),
                        (v.guess or 0) > 0 and ('\n~ = ' .. v.guess .. ' counted from kills here; talk to Adeptus for the real count') or '',
                        v.mob:lower()))
                end
            end
        end)
        if L.mover(dl, 'adeptus', x, y, w, h, cfg, 'adeptus_x', 'adeptus_y', 'adeptus_locked') then T.moved = true end
    end
    imgui.End()
    L.alpha = saved
end

-- the page under Dailies
function T.draw(dl, x, y, w, h, cfg)
    T.cfg = cfg
    local yy = y + S(4)
    L.text(dl, x, yy, 'ADEPTUS TRIALS', P.gold, F.semi, 15)
    local n = left()
    if #st.list > 0 then
        local tag = n == 0 and 'all done!' or (n .. ' of ' .. #st.list .. ' still to do')
        L.text(dl, x + L.measure('ADEPTUS TRIALS', F.semi, 15) + S(12), yy + S(2), tag, n == 0 and P.ok or P.dim, F.text, 13)
    end
    -- the box on the screen: on / off; clear
    local bw, bh = S(150), S(22)
    local shown = cfg.adeptus_shown ~= false
    if L.button(dl, '##ad_box', x + w - bw * 2 - S(8), yy - S(2), bw, bh, shown and 'Box on screen: on' or 'Box on screen: off', shown and P.ok or P.dim) then
        cfg.adeptus_shown = not shown T.dirty = true
    end
    if L.button(dl, '##ad_clear', x + w - bw, yy - S(2), bw, bh, 'Clear the list', P.danger) then st.list = {} save() end
    yy = yy + S(30)
    if #st.list == 0 then
        L.text(dl, x, yy, 'No trials read yet.', P.text, F.semi, 14)
        L.text(dl, x, yy + S(22), "Talk to Adeptus: when he says \"Here's a reminder of your current trials\" they're read from the chat", P.dim, F.text, 13)
        L.text(dl, x, yy + S(40), 'and listed here, with what is still to do. Kills by you or your party in a trial\'s zone are', P.dim, F.text, 13)
        L.text(dl, x, yy + S(58), 'counted in between (shown with ~ until the next reminder).', P.dim, F.text, 13)
        return
    end
    -- header
    -- (1.2.16: laid out from the right so nothing touches - the - / + buttons, the count in a column of its own, the bar)
    local sb, gap = S(22), S(4)
    local btn_l = x + w - S(6) - sb * 2 - gap
    local cnt_r = btn_l - S(12)
    local cnt_l = cnt_r - S(54)
    local bar_r = cnt_l - S(10)
    local barw = S(90)
    local cx_zone, cx_count = x + w * 0.40, bar_r - barw
    L.text(dl, x + S(4), yy, 'MONSTER', P.dim, F.semi, 11)
    L.text(dl, cx_zone, yy, 'ZONE', P.dim, F.semi, 11)
    L.text(dl, cx_count, yy, 'DONE', P.dim, F.semi, 11)
    yy = yy + S(18)
    local rh = S(28)
    local mx, my = vana.imgui.GetMousePos()
    for i, v in ipairs(st.list) do
        local ry, cy = yy + (i - 1) * rh, yy + (i - 1) * rh + rh / 2
        local done, mb = is_done(v), maybe(v)
        dl:AddRectFilled({ x, ry + S(2) }, { x + w, ry + rh - S(2) }, u32(done and P.ok or P.glass2, done and 0.10 or 0.55), S(5))
        L.text_mid(dl, x + S(10), cy, v.mob, done and P.dim or P.gold2, F.semi, 14)
        L.text_mid(dl, cx_zone, cy, v.zone ~= '' and v.zone or '?', P.dim, F.text, 13)
        -- a bar and the count
        local f = v.total > 0 and math.min(1, v.count / v.total) or 0
        dl:AddRectFilled({ cx_count, cy - S(3) }, { cx_count + barw, cy + S(3) }, u32(P.well, 1), S(3))
        if f > 0 then dl:AddRectFilled({ cx_count, cy - S(3) }, { cx_count + barw * f, cy + S(3) }, u32(done and P.ok or P.warn, 0.9), S(3)) end
        local cs = ((v.guess or 0) > 0 and '~' or '') .. ('%d/%d'):format(v.count, v.total) .. (mb and '?' or '')
        L.text_mid(dl, cnt_r - L.measure(cs, F.semi, 13), cy, cs, done and P.ok or (mb and P.warn or P.text), F.semi, 13)
        -- - / + (drawn as small rounded keys with the sign centred)
        local mxb, px = btn_l, btn_l + sb + gap
        local bh = S(20)
        if L.button(dl, '##ad_m' .. i, mxb, cy - bh / 2, sb, bh, '', P.dim) then v.count = math.max(0, v.count - 1) v.guess = math.max(0, (v.guess or 0) - 1) save() end
        dl:AddLine({ mxb + sb / 2 - S(4), cy }, { mxb + sb / 2 + S(4), cy }, u32(P.text, 0.9), S(2))
        if L.button(dl, '##ad_p' .. i, px, cy - bh / 2, sb, bh, '', P.ok) then v.count = math.min(v.total, v.count + 1) save() end
        dl:AddLine({ px + sb / 2 - S(4), cy }, { px + sb / 2 + S(4), cy }, u32(P.ok, 1), S(2))
        dl:AddLine({ px + sb / 2, cy - S(4) }, { px + sb / 2, cy + S(4) }, u32(P.ok, 1), S(2))
        if my >= ry and my <= ry + rh and mx >= x and mx < mxb - S(4) and (v.guess or 0) > 0 then
            L.tooltip(('~ : %d of these counted from kills seen since the last reminder - a guess (a kill out of range, or by\nsomeone the server doesn\'t count, isn\'t known). Only Adeptus\'s reminder marks a trial done.'):format(v.guess))
        end
    end
end

return T
