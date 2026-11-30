-------------------------------------------------------------------------------
-- Omni Core: Training regime on the main bar.
-- Omni Core's own code (MIT, see LICENSE). Rewritten for 1.1.0 (the earlier port used trainmon's plural rules).
--   Fields of Valor / Grounds of Tome kill counts:   Training  Crawlers' Nest  Worker Crawler 1/3  Death Jacket 3/3
--   Shown while you're in the training's zone (/oc training always: everywhere; /oc training off | on | reset).
--   Read from the game's own chat lines (the regime list, "You defeated a designated target. (Progress: 2/3)").
-------------------------------------------------------------------------------

local L = require('oc_look')
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local T = { id = 'training', name = 'Training', icon = 'book', hidden = true }
local W
function T.attach(w) W = w end

-- The regime list names its targets in the plural when it wants more than one ("Worker Crawlers", "Goblins").
-- One name for the bar: a few English endings undone (Omni Core's own short list, enough for monster names), a family
-- ("members of the Bat family") or a type ("Amorph-type creatures") said shortly. Kills are then matched loosely (see
-- same_target), so a name this gets slightly wrong still counts.
local ENDINGS = {          -- plural ending -> singular ending, the first that fits
    { 'ies', 'y' }, { 'ves', 'f' }, { 'men', 'man' }, { 'mice', 'mouse' },
    { 'ches', 'ch' }, { 'shes', 'sh' }, { 'sses', 'ss' }, { 'xes', 'x' }, { 'zes', 'z' },
    { 'ae', 'a' }, { 'ii', 'ius' },
}
local KEEP = { 'ss', 'us', 'is', 'as', 'os' } -- words ending like this aren't plurals
local function one_of(word)
    for _, e in ipairs(ENDINGS) do
        if #word > #e[1] + 1 and word:sub(-#e[1]) == e[1] then return word:sub(1, -#e[1] - 1) .. e[2] end
    end
    for _, k in ipairs(KEEP) do if word:sub(-#k) == k then return word end end
    if word:sub(-1) == 's' then return word:sub(1, -2) end
    return word
end
local function nice_case(s)
    s = s:gsub("(%a)([%w'_]*)", function (a, b) return a:upper() .. b:lower() end)
    for _, small in ipairs({ 'of', 'the', 'in', 'o' }) do
        s = s:gsub('(%s)' .. small:sub(1, 1):upper() .. small:sub(2) .. '(%s)', '%1' .. small .. '%2')
    end
    return (s:gsub('%-Opo', '-opo'))
end
local function plural_to_singular(name, count)
    local s = (name or ''):lower():gsub('^%s+', ''):gsub('%s+$', '')
    if s:find('members? of the') then
        s = s:gsub('members? of the', ''):gsub('^%s+', ''):gsub('%s+$', '')
    elseif s:find('%-type creatures?') then
        s = s:gsub('%-type creatures?', ' Type'):gsub('^%s+', ''):gsub('%s+$', '')
    elseif (count or 0) ~= 1 then
        -- only the last word is plural ("worker crawlers"), unless the name ends "of cups" and the like
        local first, last = s:match('^(.-)(%S+)$')
        if last and not s:find(' of %a+$') then s = first .. one_of(last) end
    end
    return nice_case(s)
end
-- two names for the same target? (the kill line's name against the regime's, either maybe a little off)
local function squash(n) return (n or ''):lower():gsub('[^%a]', '') end
local function same_target(a, b)
    a, b = squash(a), squash(b)
    if a == b then return true end
    local n = math.min(#a, #b)
    return n >= 5 and a:sub(1, n - 2) == b:sub(1, n - 2)
end

local R = {
    line_split = '[^\r\n\7]+',
    options = '^([%d]+) (.+)%.',
    accepted = '^New training regime registered!',
    confirmed = '^([%d]+)/([%d]+) (.+)%.',
    confirmed_zone = '^Training area: (.+)%.',
    confirmed_end = '(End of list.)',
    cancelled = '^Training regime canceled',
    completed = '^You have successfully completed the training regime.',
    repeated = '^Your current training regime will begin anew!',
    progress = '^You defeated a designated target. [(]+Progress: ([%d]+)/([%d]+)[)]+',
    killed_by = '^(.+) defeats the (.+)%.',
    fell = '^[Tt]he (.+) falls to the ground%.',
}

local st = { zone = 0, list = {}, options = {}, confirm = false, kills = {}, zname = nil }
local function path() return (addon and addon.path or '.') .. '\\training.txt' end
local function save()
    pcall(function ()
        local f = io.open(path(), 'w')
        if not f then return end
        f:write('zone=', tostring(st.zone), '\n')
        for _, v in ipairs(st.list) do f:write(('%s|%d|%d\n'):format(v.name, v.count, v.total)) end
        f:close()
    end)
end
function T.seed()
    local f = io.open(path(), 'r')
    if not f then return end
    for raw in f:lines() do
        local line = raw:gsub('\r$', '')
        local z = line:match('^zone=(%d+)')
        if z then st.zone = tonumber(z)
        else
            local n, c, t = line:match('^(.-)|(%d+)|(%d+)$')
            if n then st.list[#st.list + 1] = { name = n, count = tonumber(c), total = tonumber(t), family = n:find(' Family$') ~= nil or n:find(' Type$') ~= nil } end
        end
    end
    f:close()
end

local function zone_now() local ok, _, z = pcall(vana.game.self) return (ok and tonumber(z)) or 0 end
local function zone_name(id)
    local ok, row = pcall(function () return vana.gamedata.zones[id] end)
    return ok and row and (row.name or row.en) or nil
end
local function zone_id(name)
    local low = name:lower()
    for id = 0, 300 do
        local n = zone_name(id)
        if n and n:lower() == low then return id end
    end
    return nil
end
local function reset() st.list, st.options, st.zone, st.kills = {}, {}, 0, {} save() end
local function entry(name, count, total)
    return { name = name, count = count, total = total, family = name:find(' Family$') ~= nil or name:find(' Type$') ~= nil }
end

-- each chat line (one message can carry several lines)
function T.on_text(mode, msg)
    for raw in msg:gmatch(R.line_split) do
        local line = raw:gsub('^%s+', ''):gsub('%s+$', '')
        local sys = (mode == 151 or mode == 150)
        local c, t, n = line:match(R.confirmed)
        if c and sys then
            if not st.confirm then st.options, st.confirm = {}, true end
            st.options[#st.options + 1] = entry(plural_to_singular(n, tonumber(c)), tonumber(c), tonumber(t))
            goto next
        end
        if st.confirm and line:match(R.confirmed_zone) then
            local id = zone_id(line:match(R.confirmed_zone))
            if id then st.zone = id end
            goto next
        end
        if st.confirm and line:find(R.confirmed_end, 1, true) then
            st.confirm = false
            if #st.options > 0 then st.list, st.options = st.options, {} save() end
            goto next
        end
        do
            local tot, name = line:match(R.options)
            if tot and sys and not line:match(R.confirmed) then
                if not st.picking then st.options, st.picking = {}, true end
                st.options[#st.options + 1] = entry(plural_to_singular(name, tonumber(tot)), 0, tonumber(tot))
                goto next
            end
        end
        if line:find(R.accepted) then
            st.picking = false
            if #st.options > 0 then st.list, st.options, st.zone = st.options, {}, zone_now() save() end
            goto next
        end
        if line:find(R.cancelled) then reset() goto next end
        if line:find(R.repeated) then
            for _, v in ipairs(st.list) do v.count = 0 end
            save()
            goto next
        end
        if #st.list > 0 then
            local pc, pt = line:match(R.progress)
            if pc then
                pc, pt = tonumber(pc), tonumber(pt)
                -- which target: the one whose count goes up by one to this, best the monster just killed
                local cands = {}
                for _, v in ipairs(st.list) do if v.total == pt and v.count + 1 == pc then cands[#cands + 1] = v end end
                local pick = nil
                local recent = st.kills[#st.kills]
                if recent and L.t - recent.t < 20 then
                    for _, v in ipairs(cands) do if same_target(v.name, recent.name) then pick = v end end
                    if not pick then for _, v in ipairs(cands) do if v.family then pick = v end end end
                end
                pick = pick or cands[1]
                if pick then pick.count = pc save() end
                st.kills = {}
                goto next
            end
            local _, mob = line:match(R.killed_by)
            mob = mob or line:match(R.fell)
            if mob then
                st.kills[#st.kills + 1] = { name = plural_to_singular(mob, 1), t = L.t }
                if #st.kills > 5 then table.remove(st.kills, 1) end
            end
        end
        ::next::
    end
end

T.commands = { training = function (rest)
    rest = (rest or ''):lower()
    local cfg = T.cfg
    if rest == 'reset' then reset() if W then W.note('Training: cleared (your regime in game is not cancelled).') end
    elseif rest == 'always' and cfg then cfg.train_bar, cfg.train_always = true, true T.dirty = true if W then W.note('Training: shown in every zone.') end
    elseif rest == 'off' and cfg then cfg.train_bar = false T.dirty = true if W then W.note('Training: hidden.') end
    elseif (rest == 'on' or rest == '') and cfg then cfg.train_bar, cfg.train_always = true, false T.dirty = true
        if W then W.note('Training: shown in the training zone.') end
    end
end }

function T.bar(dl, x, y, h, cy, cfg)
    cfg = cfg or T.cfg or {}
    if #st.list == 0 or cfg.train_bar == false then return 0 end
    if not cfg.train_always and st.zone ~= zone_now() then return 0 end
    local px = x
    local function put(str, col, font, size)
        L.text_mid(dl, px, cy, str, col, font or F.text, size or 12)
        px = px + L.measure(str, font or F.text, size or 12) + S(6)
    end
    put('Training', '#8CD9A6', F.semi, 13)
    local zn = zone_name(st.zone)
    if zn and #st.list <= 2 then put(zn, P.dim) end
    local all = true
    for _, v in ipairs(st.list) do
        local done = v.count >= v.total
        if not done then all = false end
        local nm = #v.name > 18 and (v.name:sub(1, 17) .. '.') or v.name
        put(nm, done and P.ok or P.text)
        put(('%d/%d'):format(v.count, v.total), done and P.ok or P.warn, F.semi, 12)
        px = px + S(4)
    end
    local imgui = vana.imgui
    local mx, my = imgui.GetMousePos()
    if mx >= x and mx <= px and my >= y and my <= y + h then
        local lines = { 'Training regime' .. (zn and (' - ' .. zn) or '') }
        for _, v in ipairs(st.list) do lines[#lines + 1] = ('  %s  %d / %d%s'):format(v.name, v.count, v.total, v.count >= v.total and '  done' or '') end
        if all then lines[#lines + 1] = 'All done - the regime finishes with the next kill message.' end
        lines[#lines + 1] = '(/oc training on | off | always | reset)'
        L.tooltip(table.concat(lines, '\n'))
    end
    return px - x - S(6)
end
function T.tick(cfg) T.cfg = cfg end

return T
