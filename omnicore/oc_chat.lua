--[[
Omni Core - oc_chat.lua: the chat (replaces parts 5 + 6 of the author's screen: the game's two chat windows).

Works the way YunaUI's chat does (the author asked for "the same as what YunaUI uses"), written fresh for Omni Core in its
own look:
  - The game's chat log is hidden (VanaCore gameui 'chat_log', which the player allows once - vanacore.json); the
    game's own typing line is kept.
  - CHAT window: every line in its channel's colour, a thin channel-coloured mark at its left, the time small and dim.
    Tabs under it: All, Say, Party, LS, LS2, Shout, Tell, System - a dot on a tab with lines you haven't looked at.
  - COMBAT window: the battle lines, anchored right beside the chat (same height), or folded into the chat (split off).
  - Lines fade a while after they come in; the mouse over a window lights it all up again. Mouse wheel scrolls back;
    a "newest" button jumps back down. Drag a window to move it, drag its corner to resize (unless locked).
  - Optional: every line saved to omnicore\logs\<date>.txt.
--]]

local L = require('oc_look')
local imgui = vana.imgui
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local C = {}

-------------------------------------------------------------------------------
-- Kinds of line, from the game's chat mode (the low byte of e.mode)
-------------------------------------------------------------------------------

local CB = require('oc_combat')
local COL = {
    say = '#F4F6FA', party = '#7FD6FF', ls = '#4FF07A', ls2 = '#C9F25A', shout = '#FF7E7E', yell = '#FFA472', -- (1.2.21: LS a real green, LS2 lime; 1.2.26: shout / yell back - a comment had eaten them)
    tell = '#E39BFF', emote = '#CDB2FF', unity = '#F2DE8C', system = '#F3EAD2', exp = '#FFD27F', error = '#FF6FA8',
    combat = '#C9D6E8', other = '#E4E8EE', loot = '#F2C46D',
    -- 0.19.14: the colourful log - names, NPCs, titles, warnings, numbers... (decorate below)
    npc = '#FFB86B', npc_text = '#FFE7C2', title_name = '#7FD6FF', title = '#D7A6FF', tag = '#8A94A6',
    warn = '#FF7A8A', search = '#5E92FF', -- (1.2.21: search results a real blue)
    level = '#9CFF8A', number = '#FFD27F', item = '#4DFFC3', hq = '#FF4FD8', -- (1.2.39: items that drop / you get in bright aqua-green, not the line's gold; High-Quality hot pink)
    me = '#FFE36E', ki = '#7CF0FF', joined = '#9CFF8A', left = '#FF9F7A',
    quest = '#FFD27F', quest_job = '#7FD6FF', quest_count = '#9CFF8A', quest_where = '#D7A6FF', quest_done = '#59E3D0',
    zone = '#59E3D0', addon = '#8EA4BE', addon_text = '#B9C6D6', summit = '#C9A8FF', buff = '#8FF5C8', lsinfo = '#4FF07A',
}
C.COL = COL
-- 1.1.10: an addon's [tag] in its own colour - the well-known ones picked by hand, any other one always the same
-- colour from a set of 16 (worked out from its name)
local TAG_COL = {
    ['omni core'] = '#FFD27F', ['omnicore'] = '#FFD27F', ['omni'] = '#FFD27F',
    ['happy translate'] = '#6FE3D6', ['happy pops'] = '#FF9F7A', ['happy loot'] = '#F2C46D', ['happy healer'] = '#9CFF8A',
    ['happy talks'] = '#FFB3D9', ['happy fisher'] = '#7FB8FF', ['sidekick'] = '#B48CFF',
    ['yunagearopt'] = '#FF8FC8', ['legacyac'] = '#8FD3FF', ['vanacore'] = '#59E3D0', ['trove'] = '#C9A8FF',
    ['hxui'] = '#7FD6FF', ['rolltracker'] = '#FFE36E', ['autocast'] = '#A8E66F', ['autorange'] = '#E6A86F',
    ['checker'] = '#9FB4FF', ['itemwatch'] = '#F7A6A6', ['bludex'] = '#6FA8FF', ['blumon'] = '#8FC9FF',
    ['pupsets'] = '#E39BFF', ['auctionhouse-vanacore'] = '#FFC46D', ['fancytrusts'] = '#7CF0B0',
}
local TAG_SET = {
    '#FF8FC8', '#7FD6FF', '#9CFF8A', '#FFB86B', '#C9A8FF', '#6FE3D6', '#FFE36E', '#FF7E7E',
    '#8FF5C8', '#E39BFF', '#7FB8FF', '#F2C46D', '#B8F28E', '#FFA472', '#59E3D0', '#D7A6FF',
}
function C.tag_colour(tag)
    local k = (tag or ''):lower():gsub('^%[', ''):gsub('%]$', ''):gsub('^%s+', ''):gsub('%s+$', '')
    if TAG_COL[k] then return TAG_COL[k] end
    local h = 0
    for i = 1, #k do h = (h * 31 + k:byte(i)) % 1000003 end
    return TAG_SET[h % #TAG_SET + 1]
end
-- a speaker's name: the channel's colour, brighter
local NAME = {
    say = '#FFFFFF', party = '#B5E8FF', ls = '#C2FFE3', ls2 = '#DBFFBC', shout = '#FFB3B3', yell = '#FFCCA8',
    tell = '#F2CCFF', emote = '#E6D9FF', unity = '#FFF0B8',
}

local function kind_of(m)
    if m == 1 or m == 9 then return 'say'
    elseif m == 2 or m == 10 then return 'shout'
    elseif m == 3 or m == 11 then return 'yell'
    elseif m == 4 or m == 12 then return 'tell'
    elseif m == 5 or m == 13 then return 'party'
    elseif m == 6 or m == 14 then return 'ls'
    elseif m == 213 or m == 214 then return 'ls2'
    elseif m == 7 or m == 15 then return 'emote'
    elseif m == 211 or m == 212 then return 'unity'
    elseif m == 123 or m == 157 then return 'error'
    elseif m == 131 then return 'exp'
    elseif m == 121 or (m >= 127 and m <= 148) then return 'system'
    elseif (m >= 20 and m <= 122) or (m >= 162 and m <= 191) then return 'combat'
    end
    return 'other'
end
C.kind_of = kind_of

-- the tabs under the chat: name, the kinds it shows (nil = everything that goes to the chat)
local TABS = {
    { 'All', nil },
    { 'Say', { say = true, emote = true } },
    { 'Party', { party = true } },
    { 'LS', { ls = true } },
    { 'LS2', { ls2 = true } },
    { 'Shout', { shout = true, yell = true } },
    { 'Tell', { tell = true } },
    { 'System', { system = true, exp = true, error = true, other = true } },
}
C.TABS = TABS

-------------------------------------------------------------------------------
-- Text: the game's Shift-JIS with its control codes -> clean UTF-8
-------------------------------------------------------------------------------

local SJIS = { ['\129\168'] = '>', ['\129\169'] = '<', ['\129\170'] = '+', ['\129\171'] = '-', ['\129\64'] = ' ',
    ['\129\154'] = '*', ['\129\153'] = '-', ['\129\69'] = '-', ['\129\124'] = '-', ['\129\117'] = '"', ['\129\118'] = '"',
    ['\129\155'] = 'O', ['\129\156'] = 'O', ['\129\157'] = 'O', ['\129\126'] = 'X', ['\129\158'] = '<>', ['\129\160'] = '[]' }

local function clean(s)
    -- auto-translate phrases ("Ready!", "Thank you." ...): 6 bytes each, from 0xFD to 0xFD - spelled out as the game
    -- shows them (left as bytes they came out as "?!" garbage in others' party lines)
    if s:find('\253', 1, true) then
        local ok, t = pcall(function (...) return vana.ashita.parse_auto_translate(...) end, s, true)
        if ok and type(t) == 'string' and t ~= '' then s = t
        else s = s:gsub('\253[^\253]*\253', '') end
    end
    s = s:gsub('\239\39', '{'):gsub('\239%(', '}')          -- auto-translate brackets
    s = s:gsub('[\30\31\127].', '')                         -- colour / control codes (two bytes each)
    s = s:gsub('[\129-\159\224-\252].', function (c) return SJIS[c] end) -- the game's symbols (kana / kanji left as they are)
    if s:find('[\128-\255]') and vana.encoding and vana.encoding.from_shift_jis then
        local ok, r = pcall(function (...) return vana.encoding.from_shift_jis(...) end, s)
        if ok and type(r) == 'string' then s = r end
    end
    s = s:gsub('\7', ' ')                                      -- (the game's line break inside one message: a space)
    s = s:gsub('[%z\1-\8\11-\31]', ''):gsub('\r', ''):gsub('\n', ' ')
    s = s:gsub('  +', ' '):gsub('%s+$', '')
    s = s:gsub('^%[%d%d:%d%d:%d%d%]%s*', '')                -- (the timestamp addon's "[12:33:44] ": the log has its own)
    return s
end
C.clean = clean

-------------------------------------------------------------------------------
-- The logs (talk kept apart from battle spam so a long fight never pushes conversations out)
-------------------------------------------------------------------------------

local MAX_CHAT, MAX_COMBAT = 1500, 800
local st = {
    chat = {}, combat = {},
    unread = {},
    win = { chat = { scroll = 0, hv = 0 }, combat = { scroll = 0, hv = 0 }, full = { scroll = 0, hv = 0 } },
    hidden_game = false,
    logfile = nil, logpath = nil,
}
C.st = st

local function now() return (vana.time and vana.time.clock and vana.time.clock()) or os.clock() end

local function save_line(cfg, e)
    if not cfg.chat_save then
        if st.logfile then pcall(function () st.logfile:close() end) st.logfile, st.logpath = nil, nil end
        return
    end
    local dir = (vana.paths and vana.paths.addon or '.') .. '\\logs\\'
    pcall(function () if vana.fs and vana.fs.mkdir and not vana.fs.exists(dir) then vana.fs.mkdir(dir) end end)
    local path = dir .. os.date('%Y-%m-%d', e.ts) .. '.txt'
    if st.logpath ~= path then
        if st.logfile then pcall(function () st.logfile:close() end) end
        st.logfile, st.logpath = io.open(path, 'a'), path
    end
    if st.logfile then
        st.logfile:write(os.date('[%H:%M:%S] ', e.ts) .. '[' .. e.kind .. '] ' .. e.text .. '\n')
        st.logfile:flush()
    end
end


-------------------------------------------------------------------------------
-- 0.19.14: colour inside a line - who's talking, NPC speech, titles, warnings, numbers, items (cfg.chat_colours)
-------------------------------------------------------------------------------
local WARN = { 'out of range', 'too far away', 'cannot see', '^You cannot', "^You can't", '^Unable to', 'is interrupted',
    'not enough', '^You must', 'cannot use', 'cannot be used', 'no valid target', 'lose sight', 'is paralyzed', 'resists',
    'is not available', 'failed', '^Invalid', 'is full', 'inventory is full', 'do not meet', 'cannot purchase',
    'not allowed', 'cannot be', 'You are not' }
local LEVEL = { 'attains level', 'reaches level', 'level up', 'learns a new', 'Merit point', 'mastery' }
local function name_runs(kind, pre, name, post, rest)
    local r = {}
    if pre ~= '' then r[#r + 1] = { pre, COL.tag } end
    r[#r + 1] = { name, NAME[kind] or COL.me }
    if post ~= '' then r[#r + 1] = { post, COL.tag } end
    if rest ~= '' then r[#r + 1] = { rest, nil } end
    return r
end
-- numbers in gold, the rest in one colour (nil = the channel's)
local function numbers(text, base)
    local r, i = {}, 1
    for a, num, b in text:gmatch('()([%d][%d,%.]*)()') do
        if a > i then r[#r + 1] = { text:sub(i, a - 1), base } end
        r[#r + 1] = { num, COL.number }
        i = b
    end
    if i <= #text then r[#r + 1] = { text:sub(i), base } end
    return r
end
-- 1.2.39 (the author: "High-Quality should be bright pink ... the items that drop a different colour"): after the rules
-- below, a High-Quality craft result goes hot pink, and the item in a "finds a ... on the ..." / lot / pool line is
-- picked out from the rest of the (gold) drop line
local function paint(runs, s, e, col)
    -- recolour characters s..e of the whole line, splitting runs as needed
    local out, pos = {}, 1
    for _, r in ipairs(runs) do
        local t, c = r[1], r[2]
        local a, b = pos, pos + #t - 1
        if b < s or a > e then out[#out + 1] = r
        else
            local i1, i2 = math.max(s, a) - a + 1, math.min(e, b) - a + 1
            if i1 > 1 then out[#out + 1] = { t:sub(1, i1 - 1), c } end
            out[#out + 1] = { t:sub(i1, i2), col }
            if i2 < #t then out[#out + 1] = { t:sub(i2 + 1), c } end
        end
        pos = b + 1
    end
    return out
end
local DROP_ITEM = {
    '^.-[Ff]inds? an? ()(.-)() on ', '^.-[Ff]inds? ()(.-)() on ',
    "'s lot for the ()(.-)(): ", "'s lot for ()(.-)(): ", ' lots? for the ()(.-)()%.', '^()(.-)() was lost%.', '^()(.-)() is lost%.',
    ' passes? the ()(.-)()%.',
}
local decorate_rules
function C.decorate(kind, text, me)
    local runs = decorate_rules(kind, text, me)
    local talk = ({ say = 1, shout = 1, yell = 1, tell = 1, party = 1, ls = 1, ls2 = 1, emote = 1, unity = 1 })[kind]
    if not talk then
        local hs, he = text:find('High%-Quality')
        if not hs then hs, he = text:find('[Hh]igh [Qq]uality') end
        if hs then runs = paint(runs or { { text, nil } }, hs, he, COL.hq) end
        if C.is_loot and C.is_loot(text) then
            for _, pat in ipairs(DROP_ITEM) do
                local s1, item, e1 = text:match(pat)
                if s1 and item ~= '' and #item < 40 then
                    runs = paint(runs or { { text, nil } }, s1, e1 - 1, COL.item)
                    break
                end
            end
        end
    end
    return runs
end
decorate_rules = function (kind, text, me)
    -- (1.1.16: addons' [tag] lines first, whatever mode they came in - Ashita's print uses a talk mode)
    -- 1.1.12: checker's line coloured by how tough the monster is (the game's own check colours; too weak = plain white)
    do
        -- (checker's arrow is the game's own "\129\168" - a UTF-8 right arrow once cleaned: read either as ">")
        -- (1.1.15: and as VanaCore hands it over - "\194\129\194\168" - or any other non-ASCII arrow before "(Lv.")
        local ct = text:gsub('\226\134\146', '>'):gsub('\194\129\194\168', '>'):gsub('\129\168', '>')
        ct = ct:gsub('%s*[\128-\255]+%s*(%(Lv%.)', ' > %1')
        local tg, mob, lv, how, extra = ct:match('^(%[checker%])%s*(.-)%s*>%s*(%(Lv%.%s*[%d%?]+%))%s*(.-)%s*(%(.-%))%s*$')
        if not tg then
            tg, mob, lv, how = ct:match('^(%[checker%])%s*(.-)%s*>%s*(%(Lv%.%s*[%d%?]+%))%s*(.-)%s*$')
            extra = nil
        end
        if tg and how then
            local low = how:lower()
            local col = '#FFFFFF'
            if low:find('too weak') then col = '#FFFFFF'
            elseif low:find('easy prey') then col = '#6FA8FF'
            elseif low:find('decent challenge') then col = '#6FE3D6'
            elseif low:find('even match') then col = '#9CFF8A'
            elseif low:find('incredibly tough') then col = '#FF5C5C'
            elseif low:find('very tough') then col = '#FFA472'
            elseif low:find('tough') then col = '#FFE36E'
            elseif low:find('impossible') then col = '#E39BFF' end
            if how == '' then how = 'impossible to gauge' end
            -- (1.2.1: remembered for the target bar - the monster's level in this colour beside its name)
            C.cons = C.cons or {}
            C.cons[mob:lower()] = { col = col, lv = lv:match('%(Lv%.%s*([%d%?]+)%)'), at = os.time() }
            local r = { { tg .. ' ', C.tag_colour(tg) }, { mob .. ' ', col }, { '> ', COL.tag }, { lv .. ' ', col }, { how, col } }
            if extra then
                -- (Low Evasion, High Defense...): low green, high red
                r[#r + 1] = { ' (', COL.tag }
                local inner, first = extra:sub(2, -2), true
                for part in inner:gmatch('[^,]+') do
                    part = part:gsub('^%s+', '')
                    if not first then r[#r + 1] = { ', ', COL.tag } end
                    first = false
                    local pl = part:lower()
                    r[#r + 1] = { part, pl:find('^low') and '#9CFF8A' or (pl:find('^high') and '#FF7A8A' or COL.addon_text) }
                end
                r[#r + 1] = { ')', COL.tag }
            end
            return r
        end
    end
    -- 1.1.10: each [tag] its own colour (several in a row too: "[Omni Core] [Happy Translate] ...")
    if text:match('^%[[%w_%-%. ]+%]') and not text:match('^%[%d+%]') then
        local r, rest2 = {}, text
        while true do
            local tg, after = rest2:match('^(%[[%w_%-%. ]+%])%s?(.*)$')
            if not tg then break end
            r[#r + 1] = { tg .. ' ', C.tag_colour(tg) }
            rest2 = after
        end
        r[#r + 1] = { rest2, COL.addon_text }
        return r
    end
    local talk = NAME[kind]
    if talk then
        local pre, name, post, rest = text:match('^(%[%d+%]<)([^>]+)(>%s?)(.*)$')            -- [1]<Name> (linkshell)
        if not pre then pre, name, post, rest = text:match('^(<)([^>]+)(>%s?)(.*)$') end     -- <Name>
        if not pre then pre, name, post, rest = text:match('^(%()([^%)]+)(%)%s?)(.*)$') end -- (Name) party
        if not pre then pre, name, post, rest = text:match('^(>>)([%w_]+)(%s?:%s?)(.*)$') end -- >>Name : (your tell)
        if not pre then name, post, rest = text:match('^([%w_]+)(>>%s?)(.*)$') pre = '' end -- Name>> (their tell)
        if not name then name, post, rest = text:match('^([%w_]+)(%s:%s?)(.*)$') pre = '' end -- Name : (say)
        if not name then name, post, rest = text:match('^([%w_]+)(%[[^%]]+%]%s?:%s?)(.*)$') pre = '' end -- Name[Zone]: (yell)
        if name then return name_runs(kind, pre or '', name, post or '', rest or '') end
        -- 1.2.26: no speaker - the server talking in a chat mode (LS points, Activity Points, Summit...): the rules below
    end
    -- 0.19.41: quest / trial progress - "Adept Trial [WHM] 3/10 (Lich in Toraimarai Canal)": the quest gold, the job
    -- blue, the count green (cyan once it's done), what and where violet
    do
        local qn, qrest = text:match('^(.-)%s*(%d+%s*/%s*%d+.*)$')
        local cnt, a2, b2 = nil, nil, nil
        if qn and qrest then
            cnt = qrest:match('^(%d+%s*/%s*%d+)')
            a2, b2 = (cnt or ''):match('^(%d+)%s*/%s*(%d+)$')
        end
        if cnt and (text:find('%(.-%)%s*$') or text:find('%[%u%u%u%]') or text:lower():find('trial') or text:lower():find('quest')) then
            local r = {}
            local nm, job, after = qn:match('^(.-)%s*(%[%u%u%u%])%s*(.*)$')
            if nm then
                r[#r + 1] = { nm .. ' ', COL.quest }
                r[#r + 1] = { job .. ' ', COL.quest_job }
                if after ~= '' then r[#r + 1] = { after .. ' ', COL.quest } end
            else
                r[#r + 1] = { qn .. ' ', COL.quest }
            end
            local done = a2 and b2 and tonumber(a2) >= tonumber(b2)
            r[#r + 1] = { cnt, done and COL.quest_done or COL.quest_count }
            local tail = qrest:sub(#cnt + 1)
            if tail ~= '' then r[#r + 1] = { tail, COL.quest_where } end
            return r
        end
    end
    -- NPC speech: {Apururu} text  /  Harara, W.W. : text
    local n, rest = text:match('^{([^}]+)}%s?(.*)$')
    if n then return { { n .. ' ', COL.npc }, { rest, COL.npc_text } } end
    local nn, sep, nrest = text:match("^([%u][%w%s,%.'%-]-)(%s:%s?)(.*)$")
    if nn and #nn <= 32 then return { { nn, COL.npc }, { sep, COL.tag }, { nrest, COL.npc_text } } end
    -- the zone you're in
    if text:find('^=== ') then return { { text, COL.zone } } end
    -- an addon's own message: [name] text
    -- Summit / server notices
    if text:find('under the effect') or text:find('gains the effect') or text:find('receives the effect') then
        return numbers(text, COL.buff)
    end
    if text:find('^\226\128\187') or text:find('^%*') or text:find('Summit') then return numbers(text, COL.summit) end
    if text:find('linkshell points') or text:find('Activity Points') then return numbers(text, COL.lsinfo) end
    -- someone's title
    local who, title = text:match("^(.-)'s title: (.+)$")
    if who then return { { who, COL.title_name }, { "'s title: ", COL.tag }, { title, COL.title } } end
    if text:find('^Search result') then
        return numbers(text, COL.search)
    end
    for _, w in ipairs(WARN) do if text:find(w) then return { { text, COL.warn } } end end
    for _, w in ipairs(LEVEL) do if text:find(w, 1, true) then return numbers(text, COL.level) end end
    local kp, kn = text:match('^(.-[Kk]ey item:?%s*)(.-)%.?$')
    if kp and kn ~= '' then return { { kp, nil }, { kn, COL.ki } } end
    -- key items / items obtained: the item's name in gold
    local a, item, b = text:match('^(.- obtains? an? )(.-)(%.?)$')
    if not a then a, item, b = text:match('^(.- obtains? )(.-)(%.?)$') end
    if a then
        return { { a, nil }, { item, text:find('[Kk]ey item') and COL.ki or COL.item }, { b, nil } }
    end
    if text:find('gains? %d') or text:find('[Ll]imit point') or text:find('[Ee]xperience point') or text:find('%d+ gil') then
        return numbers(text, nil)
    end
    if me and me ~= '' and text:find(me, 1, true) then
        local i, j = text:find(me, 1, true)
        return { { text:sub(1, i - 1), nil }, { me, COL.me }, { text:sub(j + 1), nil } }
    end
    return nil
end

function C.add(cfg, mode, raw, written)
    if raw == nil or #raw == 0 or #raw > 2048 then return end
    -- (0.19.22: the same line again within 2 seconds - a copy handed back after being put back - shown once)
    do
        local t0 = clean(raw)
        local tn = now()
        st.recent = st.recent or {}
        if t0 ~= '' and st.recent[t0] and tn - st.recent[t0] < 2 then return end
        st.recent[t0] = tn
        st.recent_n = (st.recent_n or 0) + 1
        if st.recent_n > 400 then st.recent, st.recent_n = { [t0] = tn }, 1 end
    end
    -- (0.19.20: a line put back into the chat from inside Omni Core - Happy Translate gives an untranslated line back
    -- - that's already showing: not shown twice)
    if written and not raw:find('\30\5>> ', 1, true) then
        local t = clean(raw)
        local tn = os.time()
        for _, list in ipairs({ st.chat, st.combat }) do
            for j = #list, math.max(1, #list - 40), -1 do
                local o = list[j]
                if o and o.text == t and tn - (o.ts or 0) < 60 then return end
            end
        end
    end
    local m = mode % 256
    if m == 152 then return end
    local text = clean(raw)
    if text == '' then return end
    -- 1.2.4: lines you asked not to see (Settings > Chat): gil from a kill ("Obtained 87 gil."), and Records of Eminence
    -- progress ("Records of Eminence: Vanquish Multiple Enemies I." then "Progress: 42/200.") - finishing one still shows
    if cfg.chat_hide_gil ~= false and text:match('^Obtained [%d,]+ gil%.?$') then return end
    if cfg.chat_hide_roe ~= false then
        if text:match('^Records of Eminence: .+') and not text:lower():find('complete', 1, true) then st.roe_at = now() return end
        if text:match('^Progress: [%d,]+/[%d,]+%.?$') and st.roe_at and now() - st.roe_at < 3 then return end
    end
    local kind = kind_of(m)
    -- 1.2.12: a linkshell's message of the day ("[1]< Fun: Luckytassy >" then the message, in its own system mode)
    -- in that linkshell's colour and tab: the header says which (1 or 2), the lines right after it in that mode follow it
    do
        local which = text:match('^%[([12])%]%s*<.->%s*$')
        if which then
            kind = (which == '2') and 'ls2' or 'ls'
            st.motd = { kind = kind, mode = m, at = now() }
        elseif st.motd and st.motd.mode == m and now() - st.motd.at < 2 and kind ~= 'ls' and kind ~= 'ls2' then
            kind = st.motd.kind
            st.motd = nil -- (just the one message under its header)
        end
    end
    -- your OWN lines come back in their own modes (say 1, shout 2, yell 3, tell 4, party 5, ls 6, emote 7, unity 211,
    -- ls2 213; others' are 9-15 / 212 / 214): the channel you're typing in is the one you last spoke in
    if m == 1 or m == 2 or m == 3 or m == 4 or m == 5 or m == 6 or m == 7 or m == 211 or m == 213 then
        st.last_sent, st.mode = kind, kind
    end
    -- battle lines in Omni Core's compact form (names coloured by who they are), or as the game says them
    local runs
    -- 1.1.14: an addon's own [tag] line that came in a battle mode (checker's /check answer) is coloured like the
    -- others, not squeezed into the battle look
    local tagged = text:match('^%[[%w_%-%. ]+%]') ~= nil and not text:match('^%[%d+%]')
    if kind == 'combat' and cfg.chat_compact ~= false and not tagged then
        local ok, r, how = pcall(CB.compact, text, now())
        if ok and r then
            if how == 'folded' and st.fold_e and st.fold_e.runs == r then
                local fe = st.fold_e
                fe.text, fe.ww, fe.at = CB.plain(r), nil, now()
                return
            end
            runs = r
        end
    end
    -- Happy Translate's translation (it adds "  >> ..." in the game's pink colour code): kept in pink, as in omni
    if not runs then
        local ti = raw:find('\30\5>> ', 1, true)
        if ti then
            local main, tr = clean(raw:sub(1, ti - 1)), clean(raw:sub(ti))
            if main ~= '' and tr ~= '' then
                -- (the untranslated line, shown when it came in: replaced by this one)
                for j = #st.chat, math.max(1, #st.chat - 40), -1 do
                    local o = st.chat[j]
                    if o and o.text == main and not o.translated and os.time() - (o.ts or 0) < 60 then table.remove(st.chat, j) break end
                end
                runs = nil
                if cfg.chat_colours ~= false then local okd, d = pcall(C.decorate, kind, main) if okd then runs = d end end
                runs = runs or { { main, nil } }
                runs[#runs + 1] = { '  ', nil }
                runs[#runs + 1] = { tr, COL.translate or '#FF8FD0' }
                text = main .. '  ' .. tr
            end
        end
    end
    -- (talk, NPCs, titles, warnings...: coloured pieces; never battle lines, which have their own)
    if not runs and (kind ~= 'combat' or tagged) and cfg.chat_colours ~= false then
        local me = st.me
        if me == nil then local ok, p = pcall(vana.game.player) me = ok and p and p.name or nil st.me = me end
        local ok, r = pcall(C.decorate, kind, text, me)
        if ok and r then runs = r end
    end
    local e = { text = runs and CB.plain(runs) or text, runs = runs, kind = kind, mode = m, ts = os.time(), at = now(),
        translated = raw:find('\30\5>> ', 1, true) ~= nil,
        jp = text:find('[\128-\255]') ~= nil }
    -- drops in gold (found on a monster, lots, obtained, the treasure pool)
    local talk = { say = 1, shout = 1, yell = 1, tell = 1, party = 1, ls = 1, ls2 = 1, emote = 1, unity = 1 }
    if (not runs or kind ~= 'combat') and not talk[kind] and C.is_loot(text) then e.col = COL.loot end -- (never what people say)
    if runs and kind == 'combat' then st.fold_e = e end
    local into = (kind == 'combat' and cfg.chat_split) and st.combat or st.chat
    into[#into + 1] = e
    local cap = into == st.combat and MAX_COMBAT or MAX_CHAT
    if #into > cap then table.remove(into, 1) end
    -- keep a scrolled-back window where it is
    local w = into == st.combat and st.win.combat or st.win.chat
    if w.scroll > 0 then w.scroll = w.scroll + 1 end
    if into == st.chat then
        local cur = cfg.chat_tab or 1
        for i, t in ipairs(TABS) do
            if i ~= 1 and i ~= cur and t[2] and t[2][kind] then st.unread[i] = true end
        end
    end
    pcall(save_line, cfg, e)
end

-------------------------------------------------------------------------------
-- The game's chat log hidden / shown (VanaCore gameui; the player allows it once)
-------------------------------------------------------------------------------

function C.apply_game_chat(cfg)
    local want = cfg.chat_shown and cfg.hide_game_chat
    -- (0.19.20: the game shows its log again for an NPC's talk / an event: hidden again every 2 s while it should be)
    if want and st.hidden_game and now() - (st.rehide_at or 0) > 2 then
        st.rehide_at = now()
        pcall(vana.gameui.hide, 'chat_log')
    end
    if want == st.hidden_game then return end
    local ok = pcall(want and vana.gameui.hide or vana.gameui.show, 'chat_log')
    if ok then st.hidden_game = want end
end

-- 1.3.0: the game's own chat windows (main log 'logwindo', Log Window 2 'logwin2') as the chat's places, for the boxes
-- that sit by the chat (compass ring, Gear & Bags); read four times a second
function C.game_rects()
    if L.t < (st.grect_next or 0) then return end
    st.grect_next = L.t + 0.25
    local function rect(name)
        local ok, w = pcall(vana.gameui.window, name)
        if not ok or type(w) ~= 'table' then return nil end
        local x, y, ww, hh = tonumber(w.x), tonumber(w.y), tonumber(w.w), tonumber(w.h)
        if not (x and y and ww and hh) or ww < 40 or hh < 20 then return nil end
        return { x, y, ww, hh }
    end
    local main, two = rect('logwindo'), rect('logwin2')
    -- (1.3.2) the typing line's width, while it's open: to centre it in the chat
    local line = rect('inline')
    -- (1.3.13: only while you're typing, and kept once learnt - read when it was closed it gave another width, and
    -- the window grew and shrank back each time)
    if st.typing and line and line[3] > 100 and line[4] < 120 then
        if not st.input_w or math.abs(line[3] - st.input_w) > 6 then st.input_w = line[3] end
        if not st.input_h or math.abs(line[4] - st.input_h) > 4 then st.input_h = line[4] end
    end
    st.rects = st.rects or {}
    -- (1.3.8: the pair as one place for the boxes beside it - Gear & Bags goes right of the right-hand window, the
    -- compass over the left one - at a steady height (the chat's own setting), not the game windows' changing one)
    local left, right = main, two
    if main and two and two[1] < main[1] then left, right = two, main end
    st.rects.chat, st.rects.combat = main, two
    if left or right then
        local a, b = left or right, right or left
        local x0 = math.min(a[1], b[1])
        local x1 = math.max(a[1] + a[3], b[1] + b[3])
        local y1 = math.max(a[2] + a[4], b[2] + b[4])
        local cfg = C.cfg_ref
        local hh = S(((cfg and cfg.chat_h) or 130) + 26)
        st.rect = { x0, y1 - hh, x1 - x0, hh }
        st.rects.left = { a[1], y1 - hh, a[3], hh }
    end
    st.busy = false
end

-- 1.3.0: a line you asked not to see (Settings > Chat: gil from kills, RoE progress) - kept out of the game's own chat
function C.hidden(cfg, raw)
    local text = clean(raw or '')
    if cfg.chat_hide_gil ~= false and text:match('^Obtained [%d,]+ gil%.?$') then return true end
    if cfg.chat_hide_roe ~= false then
        if text:match('^Records of Eminence: .+') and not text:lower():find('complete', 1, true) then st.roe_hide_at = now() return true end
        if text:match('^Progress: [%d,]+/[%d,]+%.?$') and st.roe_hide_at and now() - st.roe_hide_at < 3 then return true end
    end
    return false
end

-- 1.3.14 (the author: "make the damage and buffs and other things look like this in the window 1 bar" - Omni Core's compact
-- battle lines - "I dont want normal attacks to show up from ally/others, only special attacks, TP moves and magic"):
-- with the game's own chat, battle lines are rewritten short ("[Yoke] Mage's Ballad -> {3}: Yoke, Paofu, and Yoxi
-- (Ballad)"), and other people's plain melee (hits, misses, crits, ranged) is kept out - yours, and any aimed at you,
-- stay. Lines are held a moment (0.35 s) so later targets of the same spell fold into one line, then written back in
-- their own mode, so they stay in Window 1 in the game's colour for it.
local CBm = require('oc_combat')
local hold = { q = {}, at = 0 }
-- 1.3.17 (the author: "change the colours for each action: one for abilities, one for healing received, one for buffs"):
-- the game's chat can only colour with its own palette, so each kind takes a chat channel's colour (as set in the
-- game's Config): \31 + a mode number. game_colors overrides any of them ({ magic = 5, ... }); /oc colortest shows them.
local GAME_COL = {
    magic = 5,      -- spells: the Party colour (cyan)
    ability = 213,  -- job abilities: Linkshell 2 (lime)
    ws = 2,         -- weapon skills, TP moves, skillchains: Shout (orange)
    heal = 6,       -- HP / MP restored: Linkshell (green)
    buff = 211,     -- effects gained: Unity
    debuff = 4,     -- enfeebles and status ailments: Tell (pink)
    dmg = 3,        -- damage numbers: Yell
    defeat = 123,   -- defeats: the error red
    off = 7,        -- an effect wearing off: Emote
}
C.GAME_COL = GAME_COL
local DEBUFF = { slow = 1, paralysis = 1, poison = 1, blindness = 1, silence = 1, sleep = 1, bind = 1, gravity = 1,
    petrification = 1, stun = 1, curse = 1, weight = 1, addle = 1, dia = 1, bio = 1, ['defense down'] = 1, ['attack down'] = 1,
    ['evasion down'] = 1, ['accuracy down'] = 1, ['magic def. down'] = 1, ['magic acc. down'] = 1, elegy = 1, requiem = 1,
    lullaby = 1, threnody = 1, ['max hp down'] = 1, plague = 1, amnesia = 1, doom = 1, terror = 1, charm = 1, burn = 1,
    frost = 1, choke = 1, rasp = 1, shock = 1, drown = 1, flash = 1, distract = 1, frazzle = 1, ['inundation'] = 1 }
local function code(cfg, k, mode)
    local n = (cfg and type(cfg.game_colors) == 'table' and cfg.game_colors[k]) or GAME_COL[k]
    if not n or n == 0 then return '' end
    return '\31' .. string.char(n)
end
local function game_text(runs, raw, mode, cfg)
    local s = (raw or ''):gsub('%s+', ' ')
    local back = '\31' .. string.char((mode or 0) % 256) -- back to the line's own colour
    -- what kind of action this line is
    local act_kind = 'ability'
    if s:find(' casts ') or s:find(' starts casting ') or s:find('^Magic Burst') then act_kind = 'magic'
    elseif s:find(' readies ') or s:find('^Skillchain') or s:find(' points? of damage') then act_kind = 'ws' end
    local out = {}
    for _, r in ipairs(runs) do
        local t, c = r[1], r[2]
        t = t:gsub('\194\187', '\129\168') -- the arrow, in the game's own letters
        local k = nil
        if c == CBm.COL.action then k = act_kind
        elseif c == CBm.COL.dmg then k = 'dmg'
        elseif c == CBm.COL.heal or c == CBm.COL.mp then k = 'heal'
        elseif c == CBm.COL.sc then k = (t:find('defeat') and 'defeat') or 'ws'
        elseif c == CBm.COL.effect then
            local e = t:match('%((.-)%)') or t
            k = DEBUFF[e:lower():gsub('%s+[IVX]+$', '')] and 'debuff' or 'buff'
        elseif c == CBm.COL.dim and t:find('wore off') then k = 'off' end
        local cc = k and code(cfg, k, mode) or ''
        out[#out + 1] = (cc ~= '' and (cc .. t .. back)) or t
    end
    return table.concat(out)
end
-- /oc colortest: a sample of each kind in its colour
function C.colortest(cfg)
    local order = { 'magic', 'ability', 'ws', 'heal', 'buff', 'debuff', 'dmg', 'defeat', 'off' }
    for _, k in ipairs(order) do
        local n = (type(cfg.game_colors) == 'table' and cfg.game_colors[k]) or GAME_COL[k]
        pcall(vana.chat.write, ('%s%s\31\1 (game_colors.%s = %d)'):format(code(cfg, k, 1), k, k, n), 1)
    end
end
function C.battle_flush(force)
    if #hold.q == 0 then return end
    if not force and now() - hold.at < 0.35 then return end
    local q = hold.q
    hold.q = {}
    for _, it in ipairs(q) do
        C.writing = true
        pcall(vana.chat.write, game_text(it.runs, it.raw, it.mode, C.cfg_ref), it.mode)
        C.writing = false
    end
end
-- returns true when the line is taken (held to be written back, or kept out)
function C.game_battle(cfg, mode, raw)
    if cfg.game_compact == false or C.writing then return false end
    local m = (mode or 0) % 256
    if kind_of(m) ~= 'combat' then return false end
    local text = clean(raw or '')
    if text == '' or text:match('^%[') then return false end
    local s = text:gsub('%s+', ' ')
    -- other people's plain attacks
    if cfg.game_hide_melee ~= false then
        local a, b = s:match('^(.-) hits? (.-) for %d+ points? of damage%.$')
        if not a then a, b = s:match('^(.-) misses (.-)%.$') end
        if not a then a, b = s:match('^(.-) scores? a critical hit! (.-) takes? %d+ points? of damage%.$') end
        if not a then a, b = s:match("^(.-)'s ranged attack hits (.-) for %d+ points? of damage%.$") end
        if a then
            local me = nil
            pcall(function () local pl = vana.game.player() me = pl and pl.name end)
            a, b = a:gsub('^[Tt]he ', ''), b:gsub('^[Tt]he ', '')
            if me and a ~= me and b ~= me then return true end
        end
    end
    local ok, runs, how = pcall(CBm.compact, text, now())
    if not ok or not runs then return false end
    hold.at = now()
    if how == 'folded' then
        -- the earlier line's runs were changed in place; it's still waiting to be written
        local found = false
        for _, it in ipairs(hold.q) do if it.runs == runs then found = true end end
        if found then return true end
    end
    hold.q[#hold.q + 1] = { runs = runs, mode = mode, raw = text }
    return true
end

function C.release()
    if st.hidden_game then pcall(vana.gameui.show, 'chat_log') st.hidden_game = false end
    if st.logfile then pcall(function () st.logfile:close() end) st.logfile = nil end
end

-------------------------------------------------------------------------------
-- Drawing
-------------------------------------------------------------------------------

local function font_for(e) return (e.jp and F.jp) or F.text end

-- the line's words wrapped to width (cached per width)
local function wrap(e, maxw, size)
    if e.ww == maxw and e.wsize == size and e.lines then return e.lines end
    local font = font_for(e)
    -- each word keeps its colour (compact battle lines); plain lines have one colour (nil = the channel's)
    local toks = {}
    for _, r in ipairs(e.runs or { { e.text, nil } }) do
        for piece in r[1]:gmatch('%s*%S+') do toks[#toks + 1] = { piece, r[2] } end
        if r[1]:match('%s$') and #toks > 0 then toks[#toks + 1] = { ' ', r[2], space = true } end
    end
    local out, cur, cx = {}, {}, 0
    for _, t in ipairs(toks) do
        local txt = t[1]
        if t.space then
            if #cur > 0 then cx = cx + L.measure(' ', font, size) end
        else
            local tw = L.measure(txt, font, size)
            if #cur > 0 and cx + tw > maxw then
                out[#out + 1] = cur
                cur, cx = {}, 0
                txt = txt:gsub('^%s+', '')
                tw = L.measure(txt, font, size)
            elseif #cur == 0 then
                txt = txt:gsub('^%s+', '')
                tw = L.measure(txt, font, size)
            end
            cur[#cur + 1] = { txt, t[2], cx }
            cx = cx + tw
        end
    end
    if #cur > 0 then out[#out + 1] = cur end
    if #out == 0 then out[1] = {} end
    e.lines, e.ww, e.wsize = out, maxw, size
    return out
end

-- the game's typing line ('inline'): its place and size on the screen, if it's where Omni Core put it (near the
-- chat's slot). st.line = { x, y, w, h } while it's open; st.line_w / st.line_h kept to size and centre it.
function C.read_line(cx, slot_bottom, cw)
    if L.t < (st.line_next or 0) then return end
    st.line_next = L.t + 0.25
    local ok, wdw = pcall(vana.gameui.window, 'inline')
    if not ok or type(wdw) ~= 'table' then st.line = nil return end
    local x, y, w, h = tonumber(wdw.x), tonumber(wdw.y), tonumber(wdw.w), tonumber(wdw.h)
    if not (x and y and w and h) or w < S(60) or h < S(8) or h > S(80) then st.line = nil return end
    -- only if it's in the chat (else it's somewhere else, or in other units: keep the plain slot)
    if x < cx - S(40) or x > cx + cw or math.abs((y + h) - slot_bottom) > S(60) then st.line = nil return end
    st.line = { x = x, y = y, w = w, h = h }
    st.line_w, st.line_h = w, h
    -- wider than the chat: the chat grows to hold it (with 10 px each side) - see C.fit_width
end

-------------------------------------------------------------------------------
-- What you're typing, read from the game's chat manager (the Ashita-style object VanaCore hands addons as
-- vana.ashita.object('chat'): GetInputTextRaw is its 9th method (slot 8), GetInputTextRawCaretPosition slot 11,
-- IsInputOpen slot 19). With it Omni Core draws the typing line itself; without it the game's own line is docked.
-------------------------------------------------------------------------------

local ffi = require('ffi')
local IN = { ok = nil }
local function input_object()
    if IN.ok == false then return nil end
    if IN.ptr == nil then
        local ok, p = pcall(function (...) return vana.ashita.object(...) end, 'chat')
        if not ok or p == nil then IN.ok = false return nil end
        IN.ptr = ffi.cast('void*', p)
        IN.ok = true
    end
    return IN.ptr
end
-- (0.19.12: each function type made once - a type written out in ffi.cast is a NEW type every call, and at 3 a
-- frame LuaJIT's type table filled up within minutes: "table overflow" for everything after, Trove included)
local CT = {}
local function method(slot, ctype)
    local p = input_object()
    if p == nil then return nil end
    local vt = ffi.cast('void***', p)[0]
    CT[ctype] = CT[ctype] or ffi.typeof(ctype)
    return ffi.cast(CT[ctype], vt[slot]), p
end

-- open, raw text (Shift-JIS, the game's codes), caret (bytes); nil if it can't be read
function C.read_input()
    local ok, open, raw, caret = pcall(function ()
        local is_open, p = method(19, 'uint8_t (__thiscall *)(void*)')
        if is_open == nil then return nil end
        local o = is_open(p)
        local get = method(8, 'const char* (__thiscall *)(void*)')
        local s = get(p)
        local text = s ~= nil and ffi.string(s) or ''
        local cget = method(11, 'uint32_t (__thiscall *)(void*)')
        return o ~= 0, text, tonumber(cget(p)) or #text
    end)
    if not ok then IN.ok = false return nil end
    return open, raw, caret
end
function C.text_colour(cfg, channel_colour)
    local c = cfg and cfg.typing_color or 'white'
    if c == 'channel' then return channel_colour end
    if type(c) == 'string' and c:match('^#%x%x%x%x%x%x$') then return c:upper() end
    return '#FFFFFF'
end
function C.can_read_input() return input_object() ~= nil end

-- the typed text as it reads (auto-translate phrases spelled out, symbols, UTF-8)
local function shown(raw)
    if raw == nil or raw == '' then return '' end
    local ok, t = pcall(function (...) return vana.ashita.parse_auto_translate(...) end, raw, true)
    return clean((ok and type(t) == 'string') and t or raw)
end
C.shown = shown

-- which channel you're typing in: the game's typing-line tab ("Party", "Linkshell"...) if its window shows it,
-- else the channel of the last line you sent (text_out). st.mode = a kind ('say', 'party', 'ls'...)
local TAB_KIND = { say = 'say', shout = 'shout', yell = 'yell', party = 'party', linkshell = 'ls', linkshell1 = 'ls',
    ['linkshell 1'] = 'ls', linkshell2 = 'ls2', ['linkshell 2'] = 'ls2', tell = 'tell', emote = 'emote', unity = 'unity' }
local CMD_KIND = { ['/p'] = 'party', ['/party'] = 'party', ['/l'] = 'ls', ['/linkshell'] = 'ls', ['/l1'] = 'ls',
    ['/l2'] = 'ls2', ['/linkshell2'] = 'ls2', ['/s'] = 'say', ['/say'] = 'say', ['/sh'] = 'shout', ['/shout'] = 'shout',
    ['/y'] = 'yell', ['/yell'] = 'yell', ['/t'] = 'tell', ['/tell'] = 'tell', ['/em'] = 'emote', ['/emote'] = 'emote',
    ['/u'] = 'unity', ['/unity'] = 'unity' }
local MODE_LABEL = { say = 'SAY', shout = 'SHOUT', yell = 'YELL', party = 'PARTY', ls = 'LS1', ls2 = 'LS2', tell = 'TELL',
    emote = 'EMOTE', unity = 'UNITY' }
C.MODE_LABEL = MODE_LABEL

function C.detect_mode()
    if L.t < (st.mode_next or 0) then return end
    st.mode_next = L.t + 0.2
    if st.own_raw ~= nil then
        -- read straight from the chat manager: a command at the start, else your channel
        local cmd = st.own_raw:match('^%s*(/%a+%d?)%s') or st.own_raw:match('^%s*(/%a+%d?)$')
        local ck = cmd and CMD_KIND[cmd:lower()]
        st.mode = ck or st.last_sent or 'say'
        return
    end
    local ok, wdw = pcall(vana.gameui.window, 'inline')
    local saw_text, typed, tab = false, nil, nil
    if ok and type(wdw) == 'table' and type(wdw.lines) == 'table' then
        for _, ln in ipairs(wdw.lines) do
            local t = type(ln) == 'table' and ln.text or nil
            if type(t) == 'string' then
                t = t:gsub('[%c]', '')
                local trimmed = t:gsub('^%s+', ''):gsub('%s+$', '')
                local k = TAB_KIND[trimmed:lower()]
                if k then
                    tab = k
                elseif trimmed ~= '' and trimmed ~= '|' then
                    saw_text = true
                    -- a channel command at the start: "/p", "/p hello", "/l2 ..." (with or without the space yet)
                    local cmd = trimmed:match('^(/%a+%d?)%s') or trimmed:match('^(/%a+%d?)$')
                    local ck = cmd and CMD_KIND[cmd:lower()]
                    if ck then typed = ck end
                end
            end
        end
    end
    -- sticky while you type: a command seen stays until the text plainly isn't one (a frame with no text read keeps it)
    if typed then
        st.typed_mode = typed
    elseif saw_text then
        st.typed_mode = nil
    end
    st.mode = st.typed_mode or tab or st.last_sent or st.mode or 'say'
end

-- a channel picked in the game's Chat menu (Say / Tell / Party / Linkshell / Linkshell 2 / Unity / Shout)
function C.picked(name)
    if type(name) ~= 'string' then return end
    local k = TAB_KIND[(name:gsub('[%c]', ''):gsub('^%s+', ''):gsub('%s+$', '')):lower()]
    if k then st.last_sent, st.mode = k, k end
end

-- a line you sent (text_out): its channel is the one you're on
function C.sent(mode)
    local k = kind_of((mode or 0) % 256)
    if MODE_LABEL[k] then st.last_sent = k st.mode = k end
end

local FLAGS = 1 + 2 + 8 + 16 + 32 + 128 + 256 + 4096 + 65536

-- one chat window. key 'chat' or 'combat'; entries; tabs (true for the chat). Returns true when moved / resized.
local function draw_window(cfg, key, entries, tabs, x0, y0, w0, h0, title)
    local sw, sh = vana.ui.screen()
    if not sw or sw <= 0 then sw, sh = 1920, 1080 end
    local W = st.win[key]
    local changed = nil
    local tab_h = S(26) -- (the same for the chat and the combat log: the two windows are the same height)
    local w, h = S(w0), S(h0) + tab_h
    local x = math.max(0, math.min(sw - w, S(x0)))
    local y = math.max(0, math.min(sh - h, S(y0)))
    if W.drag then x, y = W.drag.nx or x, W.drag.ny or y end
    if W.size then w, h = W.size.nw or w, W.size.nh or h end

    imgui.SetNextWindowPos({ x, y }, 1)
    imgui.SetNextWindowSize({ w, h }, 1)
    st.rects = st.rects or {}
    st.rects[key] = { x, y, w, h }
    if key == 'chat' then
        st.rect = { x, y, w, h }
        st.busy = W.drag ~= nil or W.size ~= nil
    end
    if imgui.Begin('##omnicore_' .. key, nil, FLAGS) then
        local dl = imgui.GetWindowDrawList()
        local ok, err = pcall(function ()
            local hovered = imgui.IsWindowHovered() or W.drag ~= nil or W.size ~= nil
            W.hv = L.lerp(W.hv, hovered and 1 or 0, math.min(1, L.dt * 8))
            local lit = W.hv
            local r = S(8)
            local body_h = h - tab_h
            -- typing (the game's chat line is open): a slot opens above the tabs and the game's line is placed in it
            local slot_h = 0
            if key == 'chat' and cfg.input_dock then
                st.type_anim = L.lerp(st.type_anim or 0, st.typing and 1 or 0, math.min(1, L.dt * 16))
                if st.type_anim < 0.01 then st.type_anim = 0 end
                -- the game's line as it really is (its window 'inline'): learnt while it's open, kept for next time
                st.own_raw = nil
                if cfg.input_own and C.can_read_input() then
                    local open, raw, caret = C.read_input()
                    -- (open by the game's flag OR its open event: never decide you've stopped typing while you haven't -
                    -- the game's own line is hidden, so that would be typing blind)
                    if open ~= nil and (open or st.typing) then st.typing, st.own_raw, st.own_caret = true, raw or '', caret end
                end
                if st.typing then
                    if st.own_raw == nil then C.read_line(x, y + body_h, w) end
                    C.detect_mode()
                end
                local full = (st.own_raw ~= nil or (cfg.input_own and C.can_read_input())) and S(32)
                    or (st.line_h and (st.line_h + S(10)) or S(34))
                slot_h = full * st.type_anim
                -- (the slot's place when fully open: just above the tab row; the game's line is put there once)
                st.slot = { x = x, y = y + body_h - full, w = w, h = full, bottom = y + body_h }
            end
            body_h = body_h - slot_h

            -- the panel: dark glass, darker at the bottom, see-through toward the top; brighter while the mouse is over
            local base = cfg.chat_panel / 100
            local a_top, a_bot = base * (0.25 + 0.45 * lit), base * (0.75 + 0.25 * lit)
            dl:AddRectFilledMultiColor({ x, y }, { x + w, y + body_h }, u32(P.glass, a_top), u32(P.glass, a_top), u32(P.glass, a_bot), u32(P.glass, a_bot))
            dl:AddRectFilled({ x, y + body_h }, { x + w, y + h }, u32(P.glass, base * (0.8 + 0.2 * lit)), r, 192)
            dl:AddRect({ x, y }, { x + w, y + h }, u32(P.edge, 0.25 + 0.6 * lit), r, 240, 1)
            dl:AddRectFilledMultiColor({ x + r, y + body_h }, { x + w / 2, y + body_h + 1 }, u32(P.accent, 0), u32(P.accent, 0.5 + 0.3 * lit), u32(P.accent, 0.5 + 0.3 * lit), u32(P.accent, 0))
            dl:AddRectFilledMultiColor({ x + w / 2, y + body_h }, { x + w - r, y + body_h + 1 }, u32(P.accent, 0.5 + 0.3 * lit), u32(P.accent2, 0), u32(P.accent2, 0), u32(P.accent, 0.5 + 0.3 * lit))

            -- the body: drag to move
            imgui.SetCursorScreenPos({ x, y })
            imgui.InvisibleButton('##oc_' .. key .. '_body', { w, body_h })
            local mx, my = imgui.GetMousePos()
            if imgui.IsItemActive() and not cfg.chat_locked then
                if W.drag == nil then W.drag = { mx = mx, my = my, x = x, y = y } end
                local d = W.drag
                d.nx = math.max(0, math.min(sw - w, d.x + mx - d.mx))
                d.ny = math.max(0, math.min(sh - h, d.y + my - d.my))
            end
            if imgui.IsItemDeactivated() and W.drag then
                changed = { x = W.drag.nx or x, y = W.drag.ny or y }
                W.drag = nil
            end
            -- the mouse wheel scrolls back through the lines
            local io = imgui.GetIO()
            if imgui.IsWindowHovered() and io and io.MouseWheel and io.MouseWheel ~= 0 then
                W.scroll = math.max(0, math.min(#entries - 1, W.scroll + (io.MouseWheel > 0 and 3 or -3)))
            end

            -- the lines, newest at the bottom
            local size = cfg.chat_size
            local lh = S(size + 4)
            local pad = S(10)
            local tw = cfg.chat_time and (L.measure('00:00:00', F.text, size - 3) + S(8)) or 0 -- (1.2.19: seconds too)
            local tx = x + pad + S(6)
            local maxw = w - pad * 2 - S(6) - tw
            local yy = y + body_h - S(6)
            local tnow = now()
            local tab = tabs and TABS[cfg.chat_tab or 1] or nil
            local filter = tab and tab[2] or nil
            dl:PushClipRect({ x, y + S(2) }, { x + w, y + body_h - S(2) }, true)
            local i = #entries - W.scroll
            while i >= 1 and yy > y do
                local e = entries[i]
                if filter == nil or filter[e.kind] then
                    local a = 1
                    if cfg.chat_fade and W.scroll == 0 and key ~= 'full' then
                        local age = tnow - e.at
                        local hold = cfg.chat_hold
                        if age > hold then a = math.max(0, 1 - (age - hold) / 2) end
                        a = math.max(a, lit)
                    end
                    if a <= 0.01 then break end
                    local lines = wrap(e, maxw, size)
                    local col = e.col or COL[e.kind] or COL.other
                    local font = font_for(e)
                    local top = yy - #lines * lh
                    -- the channel mark
                    dl:AddRectFilled({ x + pad, top + S(3) }, { x + pad + S(2), yy - S(3) }, u32(col, 0.85 * a), S(1))
                    if cfg.chat_time then
                        L.text(dl, x + pad + S(6), top + S(2), os.date('%H:%M:%S', e.ts), P.dim, F.text, size - 3, a)
                    end
                    for li, line in ipairs(lines) do
                        local ly = top + (li - 1) * lh
                        for _, tk in ipairs(line) do
                            local lx = tx + tw + tk[3]
                            L.text(dl, lx + 1, ly + 1, tk[1], '#000000', font, size, 0.6 * a)
                            L.text(dl, lx, ly, tk[1], tk[2] or col, font, size, a)
                        end
                    end
                    yy = top - S(1)
                end
                i = i - 1
            end
            dl:PopClipRect()

            -- scrolled back: a "newest" button at the bottom right of the lines
            if W.scroll > 0 then
                local bw, bh = S(78), S(20)
                local bx, by = x + w - bw - S(8), y + body_h - bh - S(6)
                if L.button(dl, '##oc_' .. key .. '_newest', bx, by, bw, bh, 'Newest', P.accent) then W.scroll = 0 end
            end

            -- the bottom row: tabs (chat) or the title (combat)
            local ty = y + h - tab_h -- (the tab row stays at the bottom, under the typing slot)
            local tx2 = x + S(8)
            if tabs then
                for ti, t in ipairs(TABS) do
                    local label = t[1]
                    local lw = L.measure(label, F.semi, 13) + S(16)
                    local pressed, _, thv = L.hit('##oc_tab' .. ti, tx2, ty + S(3), lw, tab_h - S(6))
                    local on = (cfg.chat_tab or 1) == ti
                    if on then
                        dl:AddRectFilled({ tx2, ty + S(3) }, { tx2 + lw, ty + tab_h - S(3) }, u32(P.accent, 0.16), S(5))
                        dl:AddRectFilled({ tx2 + S(6), ty + tab_h - S(4) }, { tx2 + lw - S(6), ty + tab_h - S(3) }, u32(P.accent, 0.9))
                    elseif thv > 0.01 then
                        dl:AddRectFilled({ tx2, ty + S(3) }, { tx2 + lw, ty + tab_h - S(3) }, u32(P.glass2, thv), S(5))
                    end
                    local tcol = on and P.accent or L.mix(P.dim, P.text, thv)
                    L.text_center(dl, tx2, ty + tab_h / 2, lw, label, tcol, F.semi, 13, 0.6 + 0.4 * math.max(lit, on and 1 or 0))
                    if st.unread[ti] then
                        local dc = (t[2] and COL[next(t[2])]) or P.accent
                        dl:AddCircleFilled({ tx2 + lw - S(4), ty + S(7) }, S(3), u32(dc, 1), 12)
                    end
                    if pressed then
                        cfg.chat_tab = ti
                        st.unread[ti] = nil
                        W.scroll = 0
                        changed = changed or {}
                    end
                    tx2 = tx2 + lw + S(2)
                end
            else
                L.text_mid(dl, tx2 + S(4), ty + tab_h / 2, title, P.dim, F.semi, 12, 0.6 + 0.4 * lit)
            end

            -- the typing slot's frame (the game's line is drawn into it, over this)
            if slot_h > S(1) then
                local a = st.type_anim
                -- the frame hugs the game's line where it really is (else the slot); no fill, the line shows through it
                local fx0, fy0, fx1, fy1
                local ln = st.line
                if ln and st.typing then
                    local pad = S(3)
                    fx0, fy0, fx1, fy1 = ln.x - pad, ln.y - pad, ln.x + ln.w + pad, ln.y + ln.h + pad
                else
                    fx0, fy0, fx1, fy1 = x + S(4), y + body_h + S(3), x + w - S(4), y + body_h + slot_h - S(3)
                end
                local rr = S(5)
                -- the typing row is a row of the chat itself: across its whole width, a shade darker than the lines,
                -- with the same crystal hairline as the tab row on top (the game's line is drawn over it)
                local ry0, ry1 = y + body_h, y + body_h + slot_h
                -- everything in the channel's colour (party blue, LS1 green...), as the chat's lines are
                local mc = COL[st.mode or 'say'] or P.accent
                -- solid dark glass (the game's bar is see-through: over snow or sand a light row made white on white)
                -- (black look: plain solid black, never faded with the chat - nothing behind it can show through)
                local black = (cfg.input_look or 'black') == 'black'
                if black then
                    dl:AddRectFilled({ x + 1, ry0 }, { x + w - 1, ry1 }, u32('#000000', 1))
                else
                    dl:AddRectFilled({ x + 1, ry0 }, { x + w - 1, ry1 }, u32(mc == COL.say and P.well or L.mix(P.well, mc, 0.10), 0.96 * a))
                    dl:AddRectFilledMultiColor({ x + 1, ry0 }, { x + w - 1, ry1 }, u32(mc, 0.14 * a), u32(mc, 0.03 * a), u32(mc, 0.03 * a), u32(mc, 0.14 * a))
                end
                dl:AddRectFilledMultiColor({ x + r, ry0 }, { x + w / 2, ry0 + 1 }, u32(mc, 0), u32(mc, 0.7 * a), u32(mc, 0.7 * a), u32(mc, 0))
                dl:AddRectFilledMultiColor({ x + w / 2, ry0 }, { x + w - r, ry0 + 1 }, u32(mc, 0.7 * a), u32(mc, 0), u32(mc, 0), u32(mc, 0.7 * a))
                -- a thin outline round the game's line itself, the mark at its left like the lines' marks, the channel's name
                if st.own_raw == nil then dl:AddRect({ fx0, fy0 }, { fx1, fy1 }, u32(mc, (cfg.input_clear and 0.45 or 0.5) * a), rr, 240, 1) end
                dl:AddRectFilled({ x + S(4), fy0 + S(3) }, { x + S(7), fy1 - S(3) }, u32(mc, 0.95 * a), S(1))
                -- Omni Core's own typing line: your words in the channel's colour, a blinking caret
                if st.own_raw ~= nil then
                    -- the words' colour: white (default), the channel's, or one of your own (#RRGGBB)
                    local tcol = C.text_colour(cfg, mc)
                    local ta = black and 1 or a
                    local size = cfg.chat_size + 1
                    local text = shown(st.own_raw)
                    local font = text:find('[\128-\255]') and (F.jp or F.text) or F.text
                    local before = shown(st.own_raw:sub(1, st.own_caret or #st.own_raw))
                    local tx0 = x + S(16)
                    local room = w - S(32)
                    local bw = L.measure(before, font, size)
                    local shift = math.max(0, bw - room + S(10)) -- (long lines: the caret's end stays in view)
                    local cy = (ry0 + ry1) / 2
                    dl:PushClipRect({ tx0 - 1, ry0 }, { x + w - S(12), ry1 }, true)
                    if text == '' then
                        L.text_mid(dl, tx0, cy, 'Type a message or /command', P.faint, F.text, size - 1, a)
                    else
                        L.text_mid(dl, tx0 - shift + 1, cy + 1, text, '#000000', font, size, 0.6 * ta)
                        L.text_mid(dl, tx0 - shift, cy, text, tcol, font, size, ta)
                    end
                    if math.floor(L.t * 2) % 2 == 0 then
                        local cx = tx0 - shift + bw + 1
                        dl:AddRectFilled({ cx, cy - S(size / 2) }, { cx + S(2), cy + S(size / 2) }, u32(tcol, ta), 1)
                    end
                    dl:PopClipRect()
                end

            end

            -- typing: the channel's name at the right of the tab row, in its colour (the game's bar would cover it above)
            if key == 'chat' and cfg.input_dock and (st.type_anim or 0) > 0.02 then
                local mc = COL[st.mode or 'say'] or P.accent
                local label = 'TYPING IN ' .. (MODE_LABEL[st.mode or 'say'] or 'SAY')
                local lw = L.measure(label, F.semi, 11)
                local lx = x + w - lw - S(26)
                local tyy = y + h - tab_h
                dl:AddCircleFilled({ lx - S(8), tyy + tab_h / 2 }, S(3), u32(mc, st.type_anim), 12)
                L.text_mid(dl, lx, tyy + tab_h / 2, label, mc, F.semi, 11, st.type_anim)
            end

            -- the resize corner (bottom right)
            if not cfg.chat_locked then
                local g = S(14)
                local gx, gy = x + w - g - S(2), y + h - g - S(2)
                imgui.SetCursorScreenPos({ gx, gy })
                imgui.InvisibleButton('##oc_' .. key .. '_size', { g, g })
                local ghv = imgui.IsItemHovered() or imgui.IsItemActive()
                if imgui.IsItemActive() then
                    if W.size == nil then W.size = { mx = mx, my = my, w = w, h = h } end
                    local d = W.size
                    local minw = (key == 'chat' and cfg.input_dock and st.line_w) and (st.line_w + S(20)) or S(260)
                    d.nw = math.max(math.max(S(260), minw), math.min(sw - x, d.w + mx - d.mx))
                    d.nh = math.max(S(110), math.min(sh - y, d.h + my - d.my))
                end
                if imgui.IsItemDeactivated() and W.size then
                    changed = changed or {}
                    changed.w, changed.h = (W.size.nw or w), (W.size.nh or h) - tab_h
                    W.size = nil
                end
                local ga = (ghv and 0.9 or 0.25 * lit)
                for k = 1, 3 do
                    local o = S(4) * k
                    dl:AddLine({ x + w - S(4) - o, y + h - S(4) }, { x + w - S(4), y + h - S(4) - o }, u32(P.accent, ga), 1)
                end
            end
        end)
        if not ok then
            st.err = st.err or -100
            if L.t - st.err > 10 then
                st.err = L.t
                vana.log('omnicore chat: ' .. tostring(err))
            end
        end
    end
    imgui.End()
    return changed
end

-- the chat as wide as the game's typing line needs (it can't be made narrower): true if it changed
function C.fit_width(cfg)
    if not (cfg.input_dock and st.line_w) or (cfg.input_own and C.can_read_input()) then return false end
    local need = math.ceil(st.line_w / L.scale) + 20
    if cfg.chat_w < need then
        cfg.chat_w = need
        return true
    end
    return false
end

-- returns true when a setting changed (the caller saves)
-- a line about loot
local LOOT = {
    '^You find ', ' finds? .- on ', "'s lot for ", ' obtains? ', '^You obtain', ' treasure pool', ' was lost%.',
    ' is lost%.', ' passes? ', ' lots? for ', ' throws? away ', 'distributed', ' obtained%.',
}
function C.is_loot(t)
    for _, p in ipairs(LOOT) do
        if t:find(p) then return true end
    end
    return false
end

-- the game's maximized chat (its full log): open? ('fulllog' among the game's windows that are up)
local full = { at = -1, open = false }
function C.full_open()
    if L.t - full.at < 0.15 then return full.open end
    full.at = L.t
    local open = false
    local ok, list = pcall(vana.gameui.windows)
    if ok and type(list) == 'table' then
        for k, v in pairs(list) do
            local n = type(v) == 'string' and v or (type(v) == 'table' and (v.name or v[1])) or (type(k) == 'string' and k) or nil
            if type(n) == 'string' and n:find('fulllog', 1, true) then
                if type(v) ~= 'table' or not v.closing then open = true end
            end
        end
    end
    full.open = open
    return open
end

-- Omni Core's own full log in its place: every line (no fading), the tabs, scrolled with the wheel; tall, at the left
function C.draw_full(cfg)
    local sw, sh = vana.ui.screen()
    if not sw or sw <= 0 then sw, sh = 1920, 1080 end
    local k = L.scale
    local top = 52
    local hh = math.floor(sh / k * 0.78)
    local ww = math.max(cfg.chat_w, 720)
    local entries = st.chat
    if cfg.full_both ~= false and cfg.chat_split then
        -- chat and battle lines together, in time order
        local all, i, j = {}, 1, 1
        local a, b = st.chat, st.combat
        while i <= #a or j <= #b do
            if j > #b or (i <= #a and a[i].at <= b[j].at) then all[#all + 1] = a[i] i = i + 1
            else all[#all + 1] = b[j] j = j + 1 end
        end
        entries = all
    end
    draw_window(cfg, 'full', entries, true, 8, top, ww, hh, 'LOG')
end

function C.draw(cfg)
    local sw, sh = vana.ui.screen()
    if not sw or sw <= 0 then sw, sh = 1920, 1080 end
    local k = L.scale
    local dirty = C.fit_width(cfg)
    -- (positions and sizes are kept at 1080p units: on screen they're * scale)
    -- first place: the bottom-left corner, flush to both edges
    -- chat_x / chat_y: the PAIR's left edge and top (the combat log on the left with combat_left, else the chat)
    local bx = cfg.chat_x >= 0 and cfg.chat_x or 0
    local cy = cfg.chat_y >= 0 and cfg.chat_y or (sh / k - cfg.chat_h - 26 - 10)
    -- (never past the screen's bottom edge: the boxes beside it are cut off there otherwise)
    cy = math.min(cy, sh / k - cfg.chat_h - 26 - 10)
    local left_combat = cfg.chat_split and cfg.combat_left ~= false
    local cx = left_combat and (bx + cfg.combat_w + 8) or bx
    local px = left_combat and bx or (bx + cfg.chat_w + 8)
    local moved = draw_window(cfg, 'chat', st.chat, true, cx, cy, cfg.chat_w, cfg.chat_h)
    if moved then
        if moved.x then
            cfg.chat_x = math.floor(moved.x / k) - (left_combat and (cfg.combat_w + 8) or 0)
            cfg.chat_y = math.floor(moved.y / k)
        end
        if moved.w then cfg.chat_w, cfg.chat_h = math.floor(moved.w / k), math.floor(moved.h / k) end
        dirty = true
    end
    if cfg.chat_split then
        -- the combat log: beside the chat (left of it by default), the same height (its own width)
        local m2 = draw_window(cfg, 'combat', st.combat, false, px, cy, cfg.combat_w, cfg.chat_h, 'COMBAT')
        if m2 then
            if m2.w then cfg.combat_w = math.floor(m2.w / k) end
            if m2.h then cfg.chat_h = math.floor(m2.h / k) end
            if m2.x then
                -- dragging the combat log moves the pair
                cfg.chat_x = math.floor(m2.x / k) - (left_combat and 0 or (cfg.chat_w + 8))
                cfg.chat_y = math.floor(m2.y / k)
            end
            dirty = true
        end
    end
    return dirty
end

return C
