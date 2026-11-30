-------------------------------------------------------------------------------
-- Omni Core tool: Trusts (Omni Core's own code, MIT - see LICENSE).
--   the author (28 Nov): "a summon trusts page where we can pick and choose which trusts to summon and it saves it so we can
--   summon them with 1 click". Five saved sets per character (name them, pick the trusts, put them in order); one
--   click casts the set one after another (/ma "Name" <me>), skipping any already out and any you don't know.
--   Every trust you know is listed (from the game's own known-spell bits), with its job in a role colour.
--   Saved to trusts_<character>.txt in Omni Core's folder. /oc trusts 1..5 summons a set; /oc trusts release lets
--   them all go (/refa all).
-------------------------------------------------------------------------------

local L = require('oc_look')
local imgui = vana.imgui
local P, F, S = L.P, L.F, L.S

local T = { id = 'trusts', name = 'Trusts', icon = 'users', group = 'Tools', order = 5, widgets = true }
local W
function T.attach(w) W = w end

local SETS, CAST_GAP = 5, 6.5   -- (a trust takes about 5 s to call; 6.5 s apart leaves room)
local JOBS = { 'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG',
    'SMN', 'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN' }
local ROLE = { [7] = '#4F8CFF', [13] = '#4F8CFF', [22] = '#4F8CFF', [3] = '#3FCB6B', [20] = '#3FCB6B',
    [5] = '#B07CFF', [10] = '#B07CFF', [17] = '#B07CFF', [21] = '#B07CFF' }

local st = { who = nil, sets = {}, cur = 1, search = { '' }, rename = { '' }, renaming = false, queue = nil,
    status = nil, status_col = nil, known = nil, known_at = -100 }

local function C(hex, a) local c = L.rgba(hex) if a then c[4] = a end return c end
local function key(t) return (tostring(t or ''):lower():gsub('[^%a%d]', '')) end
local JOBDATA
local function job_of(name)
    if JOBDATA == nil then
        local ok, d = pcall(require, 'oc_trust_data')
        JOBDATA = (ok and type(d) == 'table') and d or {}
    end
    local j = JOBDATA[key(name)]
    return j and j[1] or nil
end

-- your name: vana.game.player() has job/gil/exp but no name, so read it from the party list (you are member 1)
local function me()
    local n = nil
    pcall(function () n = vana.game.party().members[1].name end)
    if n == nil or n == '' then pcall(function () local p = vana.game.player() n = p and p.name end) end
    if n == nil or n == '' then return nil end
    return n
end
local function path(who) return (addon and addon.path or '.') .. '\\trusts_' .. (who or 'any') .. '.txt' end

local function blank_sets()
    local s = {}
    for i = 1, SETS do s[i] = { name = 'Set ' .. i, list = {} } end
    return s
end
local function save()
    if not st.who then return end
    pcall(function ()
        local f = io.open(path(st.who), 'w')
        if not f then return end
        for i = 1, SETS do
            local set = st.sets[i]
            f:write(i, '|', (set.name:gsub('|', '/')), '|', table.concat(set.list, ','), '\n')
        end
        f:close()
    end)
end
local function load(who)
    st.who, st.sets, st.cur = who, blank_sets(), 1
    local f = io.open(path(who), 'r')
    if not f then return end
    for raw in f:lines() do
        local i, name, list = raw:gsub('\r$', ''):match('^(%d+)|([^|]*)|(.*)$')
        i = tonumber(i)
        if i and st.sets[i] then
            st.sets[i].name = (name ~= '' and name) or ('Set ' .. i)
            for n in list:gmatch('[^,]+') do st.sets[i].list[#st.sets[i].list + 1] = n end
        end
    end
    f:close()
end

-- every trust you know: { id, name }, read every 5 s
local function known()
    if st.known and L.t - st.known_at < 5 then return st.known end
    st.known_at = L.t
    local out = {}
    -- known-spell check: the Ashita player object (HasSpell), as the SCH bar uses; names from the resource manager
    local okp, pl = pcall(function () return AshitaCore:GetMemoryManager():GetPlayer() end)
    local okr, res = pcall(function () return AshitaCore:GetResourceManager() end)
    if okp and pl and okr and res then
        for id = 896, 1023 do
            local okh, has = pcall(function () return pl:HasSpell(id) end)
            if okh and has then
                local name = nil
                pcall(function () local sp = res:GetSpellById(id) name = sp and sp.Name and sp.Name[1] end)
                if name and name ~= '' then out[#out + 1] = { id = id, name = name } end
            end
        end
    end
    table.sort(out, function (a, b) return a.name < b.name end)
    st.known = out
    return out
end
local function knows(name)
    for _, t in ipairs(known()) do if t.name == name then return true end end
    return false
end
-- who's in the party now (trusts show there under their own names)
local function in_party(name)
    local ok, pt = pcall(vana.game.party)
    if not ok or not pt or not pt.members then return false end
    local k = key(name)
    for _, m in pairs(pt.members) do
        if m and m.name and key(m.name) == k then return true end
    end
    return false
end

local function say(text, col)
    st.status, st.status_col = text, col or P.gold2
end

local function summon(i)
    local set = st.sets[i]
    if not set or #set.list == 0 then say('That set is empty - pick some trusts for it first.', P.danger) return end
    local q = {}
    for _, n in ipairs(set.list) do q[#q + 1] = n end
    st.queue = { list = q, pos = 0, next_at = L.t, called = 0, set = set.name }
    say('Calling ' .. set.name .. '...', P.warn)
end
T.summon = summon

function T.tick(cfg)
    local who = me()
    if who and who ~= st.who then load(who) end
    local q = st.queue
    if not q or L.t < q.next_at then return end
    while q.pos < #q.list do
        q.pos = q.pos + 1
        local name = q.list[q.pos]
        if in_party(name) then
            -- already out: next one straight away
        elseif not knows(name) then
            say(name .. ": you don't know this trust - skipped.", P.danger)
        else
            pcall(vana.chat.run, ('/ma "%s" <me>'):format(name))
            q.called = q.called + 1
            say(('Calling %s (%d of %d)...'):format(name, q.pos, #q.list), P.warn)
            q.next_at = L.t + CAST_GAP
            return
        end
    end
    st.queue = nil
    say(('%s: done - %d called.'):format(q.set, q.called), P.ok)
end

T.commands = { trusts = function (rest)
    -- /oc trusts 1..5 | release | stop
    local a = tostring(rest or ''):lower():gsub('^%s+', ''):gsub('%s+$', '')
    local n = tonumber(a)
    if n and st.sets[n] then summon(n)
    elseif a == 'release' then pcall(vana.chat.run, '/refa all')
    elseif a == 'stop' then st.queue = nil say('Stopped.', P.dim)
    elseif W then W.note('/oc trusts 1-5 calls that set, /oc trusts release lets them all go, /oc trusts stop.') end
end }

local function cpos()
    local x, y = imgui.GetCursorScreenPos()
    if type(x) == 'table' then x, y = x[1] or x.x, x[2] or x.y end
    return x or 0, y or 0
end
local function chip(name, x, y)
    local j = job_of(name)
    local dl = imgui.GetWindowDrawList()
    local w, h = S(30), S(15)
    if j and JOBS[j] then
        dl:AddRectFilled({ x, y }, { x + w, y + h }, L.u32(ROLE[j] or '#E8594F', 0.9), S(7))
        L.text_center(dl, x, y + h / 2, w, JOBS[j], '#FFFFFF', F.semi, 10)
    end
end

function T.widgets(cfg, w, h)
    local who = me()
    if who and who ~= st.who then load(who) end
    if not st.who then imgui.TextColored(C(P.dim), 'Log in to see your trusts.') return end

    -- the five sets
    for i = 1, SETS do
        local on = st.cur == i
        imgui.PushStyleColor(ImGuiCol_Button or 21, on and C(P.accent, 0.55) or C(P.glass2))
        if imgui.Button(('%s (%d)##oct_set%d'):format(st.sets[i].name, #st.sets[i].list, i)) then st.cur = i st.renaming = false end
        imgui.PopStyleColor(1)
        if i < SETS then imgui.SameLine(0, 4) end
    end
    local set = st.sets[st.cur]
    imgui.Spacing()

    -- this set: its name, the summon button, its trusts in order
    imgui.PushStyleColor(ImGuiCol_Button or 21, C('#2E8B57'))
    imgui.PushStyleColor(ImGuiCol_ButtonHovered or 22, C('#38A86A'))
    if imgui.Button(('Summon %s##oct_go'):format(set.name), { S(200), S(30) }) then summon(st.cur) end
    imgui.PopStyleColor(2)
    imgui.SameLine(0, 6)
    if imgui.Button('Release all##oct_rel', { 0, S(30) }) then pcall(vana.chat.run, '/refa all') end
    if imgui.IsItemHovered() then imgui.SetTooltip('Let every trust go (/refa all)') end
    if st.queue then
        imgui.SameLine(0, 6)
        if imgui.Button('Stop##oct_stop', { 0, S(30) }) then st.queue = nil say('Stopped.', P.dim) end
    end
    imgui.SameLine(0, 12)
    if st.renaming then
        imgui.PushItemWidth(S(140))
        if imgui.InputText('##oct_name', st.rename, 24, 32) or imgui.IsItemDeactivated() then
            if st.rename[1] ~= '' then set.name = st.rename[1] save() end
            st.renaming = false
        end
        imgui.PopItemWidth()
    elseif imgui.SmallButton('Rename##oct_ren') then
        st.renaming, st.rename[1] = true, set.name
    end
    if st.status then imgui.TextColored(C(st.status_col or P.gold2), st.status) end
    imgui.Spacing()

    imgui.TextColored(C(P.accent), ('IN THIS SET (%d) - called in this order'):format(#set.list))
    if #set.list == 0 then imgui.TextColored(C(P.dim), 'None yet - click trusts below to add them.') end
    local move, drop = nil, nil
    for i, n in ipairs(set.list) do
        imgui.Text(('%d. %s'):format(i, n))
        if in_party(n) then imgui.SameLine(0, 6) imgui.TextColored(C(P.ok), 'out') end
        imgui.SameLine(math.max(S(260), w - S(90)))
        if i > 1 and imgui.SmallButton('^##oct_up' .. i) then move = { i, i - 1 } end
        if i > 1 then imgui.SameLine(0, 2) end
        if i < #set.list and imgui.SmallButton('v##oct_dn' .. i) then move = { i, i + 1 } end
        if i < #set.list then imgui.SameLine(0, 2) end
        if imgui.SmallButton('x##oct_rm' .. i) then drop = i end
    end
    if move then set.list[move[1]], set.list[move[2]] = set.list[move[2]], set.list[move[1]] save() end
    if drop then table.remove(set.list, drop) save() end
    imgui.Spacing()
    imgui.Separator()

    -- every trust you know: click to add / take off this set
    local all = known()
    imgui.TextColored(C(P.accent), ('YOUR TRUSTS (%d)'):format(#all))
    imgui.SameLine(0, 10)
    imgui.PushItemWidth(S(180))
    imgui.InputTextWithHint('##oct_find', 'search', st.search, 48)
    imgui.PopItemWidth()
    if #all == 0 then imgui.TextColored(C(P.dim), 'No trusts found yet (the game sends your spells a moment after you log in).') return end
    local q = key(st.search[1])
    local inset = {}
    for _, n in ipairs(set.list) do inset[n] = true end
    local cols = math.max(1, math.floor(w / S(200)))
    local cw = (w - S(8) * (cols - 1)) / cols
    local c = 0
    local x0 = imgui.GetCursorPosX()
    for _, t in ipairs(all) do
        if q == '' or key(t.name):find(q, 1, true) then
            c = c + 1
            local col = (c - 1) % cols
            if col > 0 then imgui.SameLine(x0 + col * (cw + S(8))) else imgui.SetCursorPosX(x0) end
            local on = { inset[t.name] == true }
            if imgui.Checkbox(t.name .. '##oct_t' .. t.id, on) then
                if on[1] then
                    set.list[#set.list + 1] = t.name
                else
                    for i, n in ipairs(set.list) do if n == t.name then table.remove(set.list, i) break end end
                end
                save()
            end
        end
    end
end

return T
