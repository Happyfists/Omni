-------------------------------------------------------------------------------
-- Omni Core: compact combat lines
--   "the author casts Cure IV. Griffin recovers 512 HP."  ->  [the author] 512 HP Cure IV → Griffin
--   "Max hits Neo-Ultima for 56 points of damage."  ->  [Max] 56 → Neo-Ultima
--   later targets of the same spell fold into one line: Ballad → {3}: Yoke, Paofu, and Yoxi (Ballad)
-- Names coloured by who they are (you, your party, other players, monsters), numbers by damage / healing.
-- Written for Omni Core (no other addon's code). Each line comes back as a list of { text, colour } runs.
-------------------------------------------------------------------------------

local M = {}

M.COL = {
    me = '#F2C46D', party = '#7FD6FF', player = '#EEF2F7', foe = '#FF8A8A',
    dmg = '#FFD27A', heal = '#8FF5C8', mp = '#8FB8FF', action = '#D4B8FF', effect = '#9EE6C8',
    arrow = '#7D8A99', dim = '#8D99A8', miss = '#A8B2BE', sc = '#FFB070', base = '#C9D6E8',
}
local C = M.COL
local ARROW = ' \194\187 ' -- » (in the chat font's own letters: an arrow → isn't, it came out as ?)

-- who's who (refreshed every 2 s)
local who = { at = -99, me = nil, party = {} }
local function refresh(now)
    if now - who.at < 2 then return end
    who.at = now
    who.party = {}
    pcall(function ()
        local p = vana.game.party()
        local members = p and (p.members or p) or {}
        for i, m in pairs(members) do
            if type(m) == 'table' and m.name and m.name ~= '' then
                who.party[m.name] = true
                if i == 1 or i == 0 then who.me = m.name end
            end
        end
    end)
    if who.me == nil then
        pcall(function () local pl = vana.game.player() if pl and pl.name then who.me = pl.name end end)
    end
end

local function name_col(n)
    if n == nil then return C.base end
    if n == who.me then return C.me end
    if who.party[n] then return C.party end
    if n:match('^%u%l+$') then return C.player end -- (players' names: one word, letters only)
    return C.foe
end
M.name_col = name_col

local function strip_the(n) return (n:gsub('^[Tt]he ', '')) end

-- runs helpers
local function R() return {} end
local function put(r, t, c) r[#r + 1] = { t, c } return r end
local function actor(r, a) put(r, '[', C.dim) put(r, a, name_col(a)) put(r, '] ', C.dim) return r end

-- one result clause ("X takes 56 points of damage.") -> { target, kind, n, effect }
local function result(s)
    s = s:gsub('^%s+', '')
    local t, n
    t, n = s:match('^(.-) takes? (%d+) points? of damage%.?$')
    if t then return { t = strip_the(t), k = 'dmg', n = n } end
    t, n = s:match('^(.-) recovers? (%d+) HP%.?$')
    if t then return { t = strip_the(t), k = 'heal', n = n } end
    t, n = s:match('^(.-) recovers? (%d+) MP%.?$')
    if t then return { t = strip_the(t), k = 'mp', n = n } end
    local e
    t, e = s:match('^(.-) gains? the effect of (.-)%.?$')
    if t then return { t = strip_the(t), k = 'fx', e = e } end
    t, e = s:match('^(.-) receives? the effect of (.-)%.?$')
    if t then return { t = strip_the(t), k = 'fx', e = e } end
    t, e = s:match('^(.-) is afflicted with (.-)%.?$')
    if t then return { t = strip_the(t), k = 'fx', e = e } end
    t, e = s:match("^(.-)'s (.-) effect disappears!?$")
    if t then return { t = strip_the(t), k = 'off', e = e } end
    t = s:match('^(.-) resists the spell%.?$')
    if t then return { t = strip_the(t), k = 'resist' } end
    t = s:match('^No effect on (.-)%.?$')
    if t then return { t = strip_the(t), k = 'none' } end
    t = s:match('^(.-) completely resists the spell%.?$')
    if t then return { t = strip_the(t), k = 'resist' } end
    return nil
end

-- "512 HP " / "56 " before the action; the "(Effect)" after the target
local function amount(r, res)
    if res.k == 'dmg' then put(r, res.n .. ' ', C.dmg)
    elseif res.k == 'heal' then put(r, res.n .. ' HP ', C.heal)
    elseif res.k == 'mp' then put(r, res.n .. ' MP ', C.mp) end
end
local function after(r, res)
    if res.k == 'fx' then put(r, ' (' .. res.e .. ')', C.effect)
    elseif res.k == 'off' then put(r, ' (' .. res.e .. ' off)', C.dim)
    elseif res.k == 'resist' then put(r, ' (resisted)', C.miss)
    elseif res.k == 'none' then put(r, ' (no effect)', C.miss) end
end

-- the targets of a folded line: "{3}: Yoke, Paofu, and Yoxi"
local function targets(r, list)
    if #list == 1 then put(r, list[1], name_col(list[1])) return end
    put(r, '{' .. #list .. '}: ', C.dim)
    for i, t in ipairs(list) do
        if i > 1 then put(r, (i == #list) and (#list == 2 and ' and ' or ', and ') or ', ', C.dim) end
        put(r, t, name_col(t))
    end
end

-- the last line that can take more targets (a spell's effect on several people)
local fold = nil

local function action_line(a, act, res, mb)
    local r = R()
    if a then actor(r, a) end
    if mb then put(r, 'MB! ', C.sc) end
    if res then amount(r, res) end
    put(r, act, C.action)
    if res then
        put(r, ARROW, C.arrow)
        put(r, res.t, name_col(res.t))
        after(r, res)
    end
    return r
end

-- text (already cleaned, one line) -> runs, or nil to keep it as it is; second value 'folded' = added to the last line
function M.compact(text, now)
    refresh(now)
    local s = text
    -- (the game's line breaks inside one message came through as spaces; tidy doubled ones)
    s = s:gsub('%s+', ' ')

    -- melee
    local a, b, n = s:match('^(.-) hits? (.-) for (%d+) points? of damage%.$')
    if a and not a:find("'s ranged attack") then
        local r = R() actor(r, strip_the(a)) put(r, n .. ' ', C.dmg) put(r, 'Hit', C.dim) put(r, ARROW, C.arrow) put(r, strip_the(b), name_col(strip_the(b)))
        fold = nil return r
    end
    a, b, n = s:match('^(.-) scores? a critical hit! (.-) takes? (%d+) points? of damage%.$')
    if a then
        local r = R() actor(r, strip_the(a)) put(r, n .. ' ', C.dmg) put(r, 'Crit!', C.sc) put(r, ARROW, C.arrow) put(r, strip_the(b), name_col(strip_the(b)))
        fold = nil return r
    end
    a, b, n = s:match("^(.-)'s ranged attack hits (.-) for (%d+) points? of damage%.$")
    if a then
        local r = R() actor(r, strip_the(a)) put(r, n .. ' ', C.dmg) put(r, 'Ranged', C.dim) put(r, ARROW, C.arrow) put(r, strip_the(b), name_col(strip_the(b)))
        fold = nil return r
    end
    a, b = s:match('^(.-) misses (.-)%.$')
    if a then
        local r = R() actor(r, strip_the(a)) put(r, 'Miss', C.miss) put(r, ARROW, C.arrow) put(r, strip_the(b), name_col(strip_the(b)))
        fold = nil return r
    end
    a, b = s:match('^(.-) defeats (.-)%.$')
    if a then
        local r = R() actor(r, strip_the(a)) put(r, 'defeats', C.sc) put(r, ARROW, C.arrow) put(r, strip_the(b), name_col(strip_the(b)))
        fold = nil return r
    end

    -- skillchain
    local sc, rest = s:match('^Skillchain: (.-)%. ?(.*)$')
    if sc then
        local res = rest ~= '' and result(rest) or nil
        local r = R() put(r, '[SC] ', C.sc)
        if res then amount(r, res) end
        put(r, sc, C.sc)
        if res then put(r, ARROW, C.arrow) put(r, res.t, name_col(res.t)) after(r, res) end
        fold = nil return r
    end

    -- casting / using / readying
    local mb = false
    if s:find('^Magic Burst! ') then mb, s = true, s:gsub('^Magic Burst! ', '') end
    local act, tgt
    a, act, tgt = s:match('^(.-) starts casting (.-) on (.-)%.$')
    if a then
        local r = R() actor(r, strip_the(a)) put(r, 'casting ', C.dim) put(r, act, C.action) put(r, ARROW, C.arrow) put(r, strip_the(tgt), name_col(strip_the(tgt)))
        fold = nil return r
    end
    a, act = s:match('^(.-) starts casting (.-)%.$')
    if a then
        local r = R() actor(r, strip_the(a)) put(r, 'casting ', C.dim) put(r, act, C.action)
        fold = nil return r
    end
    a, act = s:match('^(.-) readies (.-)%.$')
    if a then
        local r = R() actor(r, strip_the(a)) put(r, 'readies ', C.dim) put(r, act, C.action)
        fold = nil return r
    end
    for _, verb in ipairs({ 'casts', 'uses' }) do
        a, act, rest = s:match('^(.-) ' .. verb .. ' (.-)%.%s*(.*)$')
        if a and not a:find('%.') then
            a = strip_the(a)
            local res = rest ~= '' and result(rest) or nil
            if rest ~= '' and res == nil then return nil end -- (something we don't know: keep the game's words)
            local r = action_line(a, act, res, mb)
            -- an effect on someone can take more targets (songs, -ga spells)
            fold = (res and res.k == 'fx') and { a = a, act = act, e = res.e, list = { res.t }, at = now, runs = r } or nil
            return r
        end
    end

    -- a result line on its own: the next target of the last action
    local res = result(s)
    if res then
        if res.k == 'fx' and fold and fold.e == res.e and now - fold.at < 3 then
            fold.list[#fold.list + 1] = res.t
            fold.at = now
            local r = fold.runs
            for i = #r, 1, -1 do r[i] = nil end
            actor(r, fold.a) put(r, fold.act, C.action) put(r, ARROW, C.arrow) targets(r, fold.list)
            put(r, ' (' .. fold.e .. ')', C.effect)
            return r, 'folded'
        end
        local r = R()
        amount(r, res)
        if res.k == 'dmg' or res.k == 'heal' or res.k == 'mp' then
            -- "130 HP → Wei" (the number is already there)
            r[#r][1] = r[#r][1]:gsub('%s+$', '')
            put(r, ARROW, C.arrow)
        else
            put(r, '\194\187 ', C.arrow)
        end
        put(r, res.t, name_col(res.t))
        after(r, res)
        return r
    end

    -- "X's Y effect wears off."
    local t, e = s:match("^(.-)'s (.-) effect wears off%.$")
    if t then
        t = strip_the(t)
        local r = R() put(r, t, name_col(t)) put(r, ' ' .. e .. ' wore off', C.dim)
        return r
    end
    return nil
end

function M.plain(runs)
    local t = {}
    for _, r in ipairs(runs) do t[#t + 1] = r[1] end
    return table.concat(t)
end

return M
