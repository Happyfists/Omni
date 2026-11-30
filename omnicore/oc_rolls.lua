-------------------------------------------------------------------------------
-- Omni Core tool: Roll Tracker (ported from omni's omni_rolls.lua)
--   Everyone types /random; each roll is read from the game's own "Dice roll!" line and the list sorts itself, highest
--   first. Only a person's FIRST roll counts (re-rolls shown, ignored); ties flagged (first to roll goes first).
--   "Next" moves the arrow after each pop. Saved to rollorder.txt (survives a reload); the first time, omni's list
--   is taken over. Commands: /oc rolls new | next | post | lock | cor on|off | title <text>  (/oc rolls: whose turn).
--   Corsair rolls: each roll / Double-Up you do is said in party chat with its lucky / unlucky numbers. Lucky /
--   unlucky numbers from the RollTracker addon by Daniel_H (Ashita v4 port by sippius / Lumaro).
-------------------------------------------------------------------------------

local L = require('oc_look')
local A = require('oc_action')
local imgui = vana.imgui
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local T = { id = 'rolls', name = 'Roll Tracker', icon = 'chart-line' }
local W -- the Tools host (for party lines), set by T.attach
function T.attach(w) W = w end

local st = { locked = false, turn = 1, rolls = {}, title = '', corp = true, nextp = true }
T.st = st

local function dir() return (addon and addon.path or '.') end
local function path() return dir() .. '\\rollorder.txt' end

local function save()
    pcall(function ()
        local f = io.open(path(), 'w')
        if f == nil then return end
        f:write('turn ', st.turn, '\n', 'locked ', st.locked and 1 or 0, '\n', 'title ', st.title, '\n')
        f:write('corp ', st.corp and 1 or 0, '\n', 'nextp ', (st.nextp ~= false) and 1 or 0, '\n')
        for _, r in ipairs(st.rolls) do
            f:write(string.format('roll %s %d %d %d %d\n', r.name, r.value, r.t, r.order, r.rerolls or 0))
        end
        f:close()
    end)
end
local function read(file)
    local ok = false
    pcall(function ()
        local f = io.open(file, 'r')
        if f == nil then return end
        st.rolls = {}
        for line in f:lines() do
            local v = line:match('^turn (%d+)$') if v then st.turn = tonumber(v) end
            v = line:match('^locked (%d)$') if v then st.locked = (v == '1') end
            v = line:match('^title (.*)$') if v then st.title = v end
            v = line:match('^corp (%d)$') if v then st.corp = (v == '1') end
            v = line:match('^nextp (%d)$') if v then st.nextp = (v == '1') end
            local n, val, t, o, rr = line:match('^roll (%S+) (%d+) (%d+) (%d+) (%d+)$')
            if n then st.rolls[#st.rolls + 1] = { name = n, value = tonumber(val), t = tonumber(t), order = tonumber(o), rerolls = tonumber(rr) } end
        end
        f:close()
        ok = true
    end)
    return ok
end
function T.seed()
    if not read(path()) then
        -- the first time: omni's list (config\addons\omni\rollorder.txt, three folders up from addons\vanacore\omnicore)
        if read(dir() .. '\\..\\..\\..\\config\\addons\\omni\\rollorder.txt') then save() end
    end
end

local function sorted()
    local list = {}
    for _, r in ipairs(st.rolls) do list[#list + 1] = r end
    table.sort(list, function (a, b)
        if a.value ~= b.value then return a.value > b.value end
        return a.order < b.order
    end)
    return list
end
local function tied(list, i)
    local v = list[i].value
    return (list[i - 1] and list[i - 1].value == v) or (list[i + 1] and list[i + 1].value == v)
end
local function msg(t) if W then W.note('Roll Tracker: ' .. t) end end
local function say(line) if W then W.party(line) end end
local function head() return st.title ~= '' and (st.title .. ': ') or '' end

local function new_round() st.rolls, st.turn, st.locked = {}, 1, false save() msg('new round - waiting for /random.') end
local function say_turn()
    local list = sorted()
    if #list == 0 then msg('no rolls yet.')
    elseif list[st.turn] then msg(string.format('up now: %s (%d)', list[st.turn].name, list[st.turn].value))
    else msg('everyone has had a turn.') end
end
local function up_line(list)
    local cur = list[st.turn]
    if cur == nil then return head() .. 'Everyone has had their turn.' end
    local after = {}
    for i = st.turn + 1, math.min(#list, st.turn + 3) do after[#after + 1] = list[i].name end
    return string.format('%sUp now: %s (%d of %d)%s', head(), cur.name, st.turn, #list,
        (#after > 0) and (' - then ' .. table.concat(after, ', ')) or ' - last one')
end
local function next_turn()
    if #st.rolls == 0 then return end
    st.turn = math.min(st.turn + 1, #st.rolls + 1)
    save()
    say_turn()
    if st.nextp ~= false then say(up_line(sorted())) end
end
local function post()
    local list = sorted()
    if #list == 0 then msg('no rolls yet.') return end
    if list[st.turn] == nil then say(head() .. 'Everyone has had their turn.') return end
    local lines = { string.format('%sPop order - UP NOW: %s (%d)', head(), list[st.turn].name, list[st.turn].value) }
    local cur = 'Then:'
    for i = st.turn + 1, #list do
        local piece = string.format(' %d.%s', i, list[i].name)
        if #cur + #piece > 90 then lines[#lines + 1] = cur cur = 'Then:' .. piece else cur = cur .. piece end
    end
    if cur ~= 'Then:' then lines[#lines + 1] = cur end
    for _, l in ipairs(lines) do say(l) end
end

-- only the game's own /random line ("Dice roll! Name rolls 532!")
function T.on_text(mode, text)
    if st.locked then return end
    local m = text:gsub('^%s*%[%d+:%d+:?%d*%]%s*', '')
    local name, value = m:match('Dice roll!%s*(%a+) rolls (%d+)')
    if name == nil then name, value = m:match('^%s*(%a+) rolls (%d+)[!.]?%s*$') end
    if name == nil then return end
    value = tonumber(value)
    if value == nil or value < 0 or value > 999 then return end
    for _, r in ipairs(st.rolls) do
        if r.name:lower() == name:lower() then r.rerolls = (r.rerolls or 0) + 1 save() return end
    end
    st.rolls[#st.rolls + 1] = { name = name, value = value, t = os.time(), order = #st.rolls + 1, rerolls = 0 }
    save()
end

-------------------------------------------------------------------------------
-- Corsair rolls
-------------------------------------------------------------------------------
local COR = {
    [98] = { "Fighter's Roll", 5, 9, 'Double Attack' }, [99] = { "Monk's Roll", 3, 7, 'Subtle Blow' },
    [100] = { "Healer's Roll", 3, 7, 'Cure Potency' }, [101] = { "Wizard's Roll", 5, 9, 'Magic Attack Bonus' },
    [102] = { "Warlock's Roll", 4, 8, 'Magic Accuracy' }, [103] = { "Rogue's Roll", 5, 9, 'Critical Hit Rate' },
    [104] = { "Gallant's Roll", 3, 7, 'Defense' }, [105] = { 'Chaos Roll', 4, 8, 'Attack' },
    [106] = { 'Beast Roll', 4, 8, 'Pet: Attack / Ranged Attack' }, [107] = { 'Choral Roll', 2, 6, 'Spell Interruption Rate down' },
    [108] = { "Hunter's Roll", 4, 8, 'Accuracy' }, [109] = { 'Samurai Roll', 2, 6, 'Store TP' },
    [110] = { 'Ninja Roll', 4, 8, 'Evasion' }, [111] = { 'Drachen Roll', 4, 8, 'Pet: Accuracy / Ranged Accuracy' },
    [112] = { "Evoker's Roll", 5, 9, 'Refresh' }, [113] = { "Magus's Roll", 2, 6, 'Magic Defense Bonus' },
    [114] = { "Corsair's Roll", 5, 9, 'Experience / Capacity Points' }, [115] = { 'Puppet Roll', 3, 7, 'Pet: Magic Accuracy / Magic Attack Bonus' },
    [116] = { "Dancer's Roll", 3, 7, 'Regen' }, [117] = { "Scholar's Roll", 2, 6, 'Conserve MP' },
    [118] = { "Bolter's Roll", 3, 9, 'Movement Speed' }, [119] = { "Caster's Roll", 2, 7, 'Fast Cast' },
    [120] = { "Courser's Roll", 3, 9, 'Snapshot' }, [121] = { "Blitzer's Roll", 4, 9, 'Haste' },
    [122] = { "Tactician's Roll", 5, 8, 'Regain' }, [302] = { "Allies' Roll", 3, 10, 'Skillchain Damage / Accuracy' },
    [303] = { "Miser's Roll", 5, 7, 'Save TP' }, [304] = { "Companion's Roll", 2, 10, 'Pet: Regain / Regen' },
    [305] = { "Avenger's Roll", 4, 8, 'Counter Rate' }, [390] = { "Naturalist's Roll", 3, 7, 'Enhancing Magic Duration' },
    [391] = { "Runeist's Roll", 4, 8, 'Magic Evasion' },
}
local COR_BY_NAME = {}
for id, r in pairs(COR) do COR_BY_NAME[r[1]:lower()] = id end
local function cor_roll(id)
    if COR[id] then return COR[id] end
    -- (the game's own ability name, in case the server numbers a roll differently)
    for _, rid in ipairs({ id, id + 0x200 }) do
        local ok, row = pcall(function () return vana.gamedata.abilities[rid] end)
        local n = ok and type(row) == 'table' and (row.name or row.en)
        if n and COR_BY_NAME[n:lower()] then return COR[COR_BY_NAME[n:lower()]] end
    end
end

local cor = { last = '', last_t = 0, total = {}, dbl_at = -100, zoning = false }
local DOUBLE_UP = 123
local function tag(n, r)
    if n > 11 then return 'BUST' end
    if n == 11 then return '11!' end
    if n == r[2] then return n .. ' LUCKY!' end
    if n == r[3] then return n .. ' (unlucky)' end
    return tostring(n)
end
local function cor_post(id, n)
    local r = cor_roll(id)
    if r == nil or n == nil then return end
    local key = id .. ':' .. tostring(n)
    local now = L.t
    if key == cor.last and now - cor.last_t < 2 then return end
    cor.last, cor.last_t = key, now
    local prev = cor.total[id]
    local dbl = (now - cor.dbl_at < 6) and prev ~= nil and (now - prev[2] < 60) and n > prev[1]
    local line
    if n > 11 then
        line = string.format('%s%s: BUST - Lucky %d / Unlucky %d (%s)', r[1], dbl and ' Double-Up' or '', r[2], r[3], r[4])
    elseif dbl then
        line = string.format('%s Double-Up: rolled %d, total %s - Lucky %d / Unlucky %d (%s)', r[1], n - prev[1], tag(n, r), r[2], r[3], r[4])
    else
        line = string.format('%s: rolled %s - Lucky %d / Unlucky %d (%s)', r[1], tag(n, r), r[2], r[3], r[4])
    end
    cor.total[id] = { n, now }
    cor.dbl_at = -100
    say(line)
end

-- your own Double-Up going out (0x01A: category at 0x0A, ability at 0x0C)
function T.on_packet_out(id, data)
    if id ~= 0x01A or not st.corp or #data < 0x0E then return end
    local cat = data:byte(0x0B) + data:byte(0x0C) * 256
    local param = data:byte(0x0D) + data:byte(0x0E) * 256
    if cat == 9 and param == DOUBLE_UP then cor.dbl_at = L.t end
end
function T.on_packet(id, data)
    if id == 0x00B then cor.zoning = true return end
    if id == 0x00A then cor.zoning = false return end
    if id ~= 0x028 or cor.zoning or not st.corp then return end
    local act = A.parse(data)
    if act.category ~= 6 then return end -- (a job ability; a Double-Up comes as the roll it adds to)
    local r = A.party(L.t)
    if act.actor_id ~= r.me then return end
    local t1 = act.targets[1]
    local a1 = t1 and t1.actions[1]
    if a1 then cor_post(act.param, a1.param) end
end

T.commands = { rolls = function (rest)
    local c, more = (rest or ''):match('^(%S*)%s*(.-)$')
    c = (c or ''):lower()
    if c == 'new' or c == 'clear' then new_round()
    elseif c == 'next' then next_turn()
    elseif c == 'post' then post()
    elseif c == 'lock' then st.locked = not st.locked save() msg(st.locked and 'locked.' or 'taking rolls.')
    elseif c == 'title' then st.title = more or '' save() msg('title: ' .. (st.title ~= '' and st.title or '(none)'))
    elseif c == 'cor' then
        local v = (more or ''):lower()
        if v == 'on' then st.corp = true elseif v == 'off' then st.corp = false else st.corp = not st.corp end
        save()
        msg('Corsair rolls in party chat: ' .. (st.corp and 'ON' or 'OFF') .. '.')
    elseif c == '' then say_turn()
    else msg('/oc rolls  |  new  |  next  |  post  |  lock  |  title <text>  |  cor on|off') end
end }

-------------------------------------------------------------------------------
-- The page
-------------------------------------------------------------------------------
function T.draw(dl, x, y, w, h, cfg)
    local list = sorted()
    -- the top line: what it's for, the count, whose turn
    local cur = list[st.turn]
    L.text_mid(dl, x, y + S(10), (st.title ~= '' and st.title or 'Pop order'), P.text, F.semi, 14)
    local info = #list == 0 and (st.locked and 'Locked - not taking rolls.' or 'Waiting for /random...')
        or (cur and ('Up now: ' .. cur.name) or 'Everyone has had a turn.')
    L.text_mid(dl, x + w - L.measure(info, F.semi, 13), y + S(10), info, cur and P.gold2 or P.dim, F.semi, 13)
    if st.locked and #list > 0 then L.text_mid(dl, x + w - L.measure(info, F.semi, 13) - S(64), y + S(10), '(locked)', P.danger, F.text, 12) end
    dl:AddRectFilled({ x, y + S(24) }, { x + w, y + S(25) }, u32(P.line, 1))

    -- the rows
    local rh = S(24)
    local yy = y + S(30)
    local maxy = y + h - S(104)
    for i, r in ipairs(list) do
        if yy + rh > maxy then
            L.text_mid(dl, x, yy + rh / 2, '... ' .. (#list - i + 1) .. ' more', P.dim, F.text, 12)
            break
        end
        local done, now = i < st.turn, i == st.turn
        local col = done and P.faint or (now and P.gold2 or P.text)
        if now then
            dl:AddRectFilled({ x, yy }, { x + w, yy + rh }, u32(P.gold, 0.10 + 0.05 * math.sin(L.t * 3)), S(5))
            dl:AddRectFilled({ x, yy + S(4) }, { x + S(3), yy + rh - S(4) }, u32(P.gold, 1), S(1))
        end
        L.text_mid(dl, x + S(10), yy + rh / 2, (done and '+' or (now and '>' or ' ')) .. string.format(' %2d.', i), col, F.semi, 13)
        L.text_mid(dl, x + S(54), yy + rh / 2, r.name, col, F.semi, 13)
        L.text_mid(dl, x + S(200), yy + rh / 2, string.format('%3d', r.value), col, F.semi, 13)
        local notes = {}
        if tied(list, i) then notes[#notes + 1] = 'tie' end
        if (r.rerolls or 0) > 0 then notes[#notes + 1] = 're-rolled' end
        if #notes > 0 then L.text_mid(dl, x + S(240), yy + rh / 2, table.concat(notes, ', '), P.danger, F.text, 11) end
        -- this row's own buttons: make it their turn, take them off
        local b = S(20)
        local p1, h1, hv1 = L.hit('##oc_rt_turn' .. i, x + w - b * 2 - S(6), yy + S(2), b, b)
        L.icon(dl, x + w - b * 1.5 - S(6), yy + rh / 2, 'check', L.mix(P.dim, P.accent, hv1), 11)
        if h1 then L.tooltip('Make it ' .. r.name .. "'s turn") end
        if p1 then st.turn = i save() end
        local p2, h2, hv2 = L.hit('##oc_rt_del' .. i, x + w - b, yy + S(2), b, b)
        L.icon(dl, x + w - b / 2, yy + rh / 2, 'xmark', L.mix(P.dim, P.danger, hv2), 11)
        if h2 then L.tooltip('Take ' .. r.name .. ' off the list') end
        if p2 then
            for j, q in ipairs(st.rolls) do if q == r then table.remove(st.rolls, j) break end end
            if st.turn > i then st.turn = st.turn - 1 end
            save()
        end
        yy = yy + rh
    end

    -- the buttons
    local by = y + h - S(96)
    local bw = (w - S(18)) / 4
    if L.button(dl, '##oc_rt_next', x, by, bw, S(26), 'Next', P.gold) then next_turn() end
    if L.button(dl, '##oc_rt_post', x + bw + S(6), by, bw, S(26), 'Post /p', P.accent) then post() end
    if L.button(dl, '##oc_rt_lock', x + (bw + S(6)) * 2, by, bw, S(26), st.locked and 'Unlock' or 'Lock', P.accent) then
        st.locked = not st.locked save()
    end
    if L.button(dl, '##oc_rt_new', x + (bw + S(6)) * 3, by, bw, S(26), 'New', P.danger) then new_round() end
    local v1, c1 = L.switch_row(dl, '##oc_rt_nextp', x, by + S(34), w, 'Next also says who is up in party', st.nextp ~= false)
    if c1 then st.nextp = v1 save() end
    local v2, c2 = L.switch_row(dl, '##oc_rt_cor', x, by + S(62), w, 'Say my Corsair rolls in party (lucky / unlucky)', st.corp)
    if c2 then st.corp = v2 save() end
end

return T
