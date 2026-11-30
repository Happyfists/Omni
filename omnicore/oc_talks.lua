-------------------------------------------------------------------------------
-- Omni Core tool: Happy Talks - spoken alerts.
-- Omni Core's own code (MIT, see LICENSE). Rewritten for 1.1.0: what it listens for and how is Omni Core's own; the
-- packet ids and fields it reads are the game's (as publicly documented, e.g. Windower's fields.lua).
--   Says something when you get a tell, a GM tell, a party / alliance invite, a trade, an emote at you, someone checks
--   you, your bags are full, you skill up, or someone says your name in chat. Party and linkshell chat give a soft
--   sound instead (18 to pick from). Pick a voice pack, test each alert, switch each on or off.
--   The voice packs are omni's (assets\alerts in omni's folder - Kokoro TTS voices made for omni).
-------------------------------------------------------------------------------

local L = require('oc_look')
local imgui = vana.imgui
local P, S = L.P, L.S

local T = { id = 'talks', name = 'Happy Talks', icon = 'volume-high', widgets = true }
local cfg_ref = nil

local PACKS = {
    { id = 'random',  label = 'Random!',   tip = 'a different voice pack every time' },
    { id = 'heart',   label = 'Heart',     tip = 'US woman' },
    { id = 'emma',    label = 'Emma',      tip = 'British woman' },
    { id = 'lily',    label = 'Lily',      tip = 'British woman' },
    { id = 'sky',     label = 'Sky',       tip = 'soft US woman' },
    { id = 'michael', label = 'Michael',   tip = 'US man' },
    { id = 'george',  label = 'George',    tip = 'British man' },
    { id = 'moogle',  label = 'Moogle',    tip = 'kupo!' },
    { id = 'butler',  label = 'Butler',    tip = 'very proper' },
    { id = 'pirate',  label = 'Pirate',    tip = 'arr!' },
    { id = 'hype',    label = 'HYPE!!!',   tip = 'way over the top, with an air horn' },
    { id = 'comedy',  label = 'Comedy',    tip = 'cheeky jokes' },
    { id = 'drunk',   label = 'Drunk',     tip = 'one too many at the Kazham bar' },
    { id = 'rude',    label = 'Rude',      tip = 'oi, numpty!' },
    { id = 'sweary',  label = 'Sweary',    tip = 'mild swearing - bloody hell!' },
    { id = 'violent', label = 'Violent',   tip = 'cartoon berserker - SMASH!' },
    { id = 'grumpy',  label = 'Grumpy',    tip = 'not impressed' },
    { id = 'whisper', label = 'Whisper',   tip = 'psst...' },
    { id = 'frat',    label = 'Frat Bro',  tip = 'brooo, gains' },
    { id = 'fratgirl',label = 'Frat Girl', tip = 'oh my gosh, literally' },
    { id = 'indian',  label = 'Indian',    tip = 'kindly do the needful' },
    { id = 'german',  label = 'German',    tip = 'Achtung! very efficient' },
    { id = 'italian', label = 'Italian',   tip = 'mamma mia!' },
    { id = 'aussie',  label = 'Aussie',    tip = 'crikey, mate!' },
    { id = 'southern',label = 'Southern',  tip = 'well, bless your heart' },
    { id = 'chinese', label = 'Chinese',   tip = 'very lucky, very good!' },
    { id = 'scottish',label = 'Scottish',  tip = 'och aye, laddie!' },
    { id = 'french',  label = 'French',    tip = 'oh la la, mon cheri...' },
    { id = 'angrygerman',label = 'Angry German', tip = 'ACHTUNG! SCHNELL!' },
    { id = 'singalong',label = 'Sing-along', tip = 'old nursery tunes, new words' },
    { id = 'quotes',  label = 'Quotes',    tip = 'Shakespeare and history, Vana\'diel style' },
    { id = 'trailer', label = 'Trailer',   tip = 'in a world... (movie trailer voice)' },
    { id = 'nature',  label = 'Nature Show', tip = 'hushed wildlife documentary' },
    { id = 'action',  label = 'Action Hero', tip = 'gruff, explosions' },
    { id = 'royal',   label = 'Royal',     tip = 'one is most amused' },
    { id = 'football',label = 'Football',  tip = 'GET IN! back of the net!' },
    { id = 'wrestling',label = 'Wrestling', tip = 'ring the bell!' },
    { id = 'wizard',  label = 'Wizard',    tip = 'wise old mage' },
    { id = 'chimes',  label = 'Chimes',    tip = 'no voice, just tones' },
}

local ALERTS = {
    { key = 'tell', label = 'Tell', delay = 15 }, { key = 'gm', label = 'Tell from a GM', delay = 5 },
    { key = 'invite', label = 'Party / alliance invite', delay = 5 }, { key = 'trade', label = 'Trade', delay = 5 },
    { key = 'emote', label = 'Emote at you', delay = 5 }, { key = 'examined', label = 'Someone checks you', delay = 5 },
    { key = 'bags', label = 'Bags full', delay = 30 }, { key = 'skillup', label = 'Skill up', delay = 10 },
    { key = 'name', label = 'Your name said in chat', delay = 5 },
    { key = 'party', label = 'Party / alliance chat', delay = 1, sfx = 'ping' },
    { key = 'ls', label = 'Linkshell chat (LS1 / LS2)', delay = 1, sfx = 'bonk' },
}
local SFX = { 'ping', 'bonk', 'pop', 'chime', 'drop', 'bell', 'dingdong', 'blip', 'coin', 'bubble', 'knock', 'marimba',
    'pluck', 'sparkle', 'gong', 'boing', 'tick', 'kalimba' }
local DELAY, SFXDEF = {}, {}
for _, a in ipairs(ALERTS) do DELAY[a.key] = a.delay SFXDEF[a.key] = a.sfx end

local function opt(k, d) local c = cfg_ref if not c or c[k] == nil then return d end return c[k] end
local function set(k, v) if cfg_ref then cfg_ref[k] = v T.dirty = true end end
local function on(k, d) local v = opt(k, nil) if v == nil then return d end return v == true end
local function pack() local p = opt('talk_pack', 'heart') return p == 'classic' and 'heart' or p end -- (Classic was chatmon's clips: gone)

-- omni's voice packs: ...\addons\ashita\omni\assets\alerts\ (Omni Core sits in ...\addons\vanacore\omnicore)
local function base()
    local p = (addon and addon.path or '.'):gsub('[\\/]+$', '')
    local root = p:gsub('[\\/]vanacore[\\/]omnicore$', '')
    if root == p then root = p .. '\\..\\..' end
    return root .. '\\ashita\\omni\\assets\\alerts\\'
end

local last_rand = nil
local function random_pack()
    local pool = {}
    for _, p in ipairs(PACKS) do if p.id ~= 'random' and p.id ~= 'chimes' and p.id ~= last_rand then pool[#pool + 1] = p.id end end
    last_rand = pool[math.random(#pool)]
    return last_rand
end
local function sfx_of(key) return opt('talk_' .. key .. '_snd', nil) or SFXDEF[key] end
local function play(key, pk)
    local path
    if SFXDEF[key] then path = base() .. 'sfx\\' .. sfx_of(key) .. '.wav'
    else
        pk = pk or pack()
        if pk == 'random' then pk = random_pack() end
        path = base() .. pk .. '\\' .. key .. '.wav'
    end
    pcall(function (...) return vana.system.play_sound(...) end, path)
end
T.play = play

local last = {}
local function alert(key)
    if not on('talk_on', true) or not on('talk_' .. key, true) then return end
    local now = os.time()
    if last[key] and now - last[key] < (DELAY[key] or 5) then return end
    last[key] = now
    play(key)
end

-- what to listen for, as a table: incoming packet id -> a function that says which alert (or nil)
local function u16(d, at) return (d:byte(at + 1) or 0) + 256 * (d:byte(at + 2) or 0) end
local self_index = nil
local function is_me(index)
    if not index or index == 0 then return false end
    if self_index == nil then
        for i = 0, 2303 do
            local ok, e = pcall(vana.game.entity, i)
            if ok and e and e.is_self then self_index = i break end
        end
    end
    return index == self_index
end
local HEARD = {
    [0x017] = function (d) -- a chat line: a tell (kind 3); its GM flag set: from a GM
        if d:byte(5) ~= 3 then return nil end
        return (d:byte(6) or 0) ~= 0 and 'gm' or 'tell'
    end,
    [0x0DC] = function (d) local k = d:byte(12) return (k == 0 or k == 5) and 'invite' or nil end, -- invite: party / alliance
    [0x021] = function () return 'trade' end,                                              -- someone wants to trade
    [0x05A] = function (d) return is_me(u16(d, 0x0E)) and 'emote' or nil end,              -- an emote, at whom
    [0x11E] = function (d) return is_me(u16(d, 0x04)) and 'emote' or nil end,
    [0x009] = function (d) return u16(d, 0x0A) == 0x59 and 'examined' or nil end,           -- "... examines you"
    [0x029] = function (d) local m = u16(d, 0x18) return (m == 38 or m == 53) and 'skillup' or nil end,
}
function T.on_packet(id, d)
    local f = HEARD[id]
    if f then
        local ok, which = pcall(f, d)
        if ok and which then alert(which) end
    end
    return false
end

-- bags: checked every 10 seconds
local next_bag_check = 0
local function bag_full()
    local ok, c = pcall(vana.game.container, 0)
    if not ok or not c then return false end
    local room = (c.capacity or 81) - 1
    if room <= 0 then return false end
    local taken = 0
    for i = 1, room do
        local it = c[i]
        if it and it.id and it.id ~= 0 and it.id ~= 65535 then taken = taken + 1 end
    end
    return taken >= room
end
function T.tick(cfg)
    cfg_ref = cfg
    local now = os.time()
    if now >= next_bag_check then
        next_bag_check = now + 10
        if bag_full() then alert('bags') end
    end
end

-- chat: a soft sound for party / linkshell talk; your name said by someone else in a public channel: spoken
local SOUND_FOR = { [5] = 'party', [13] = 'party', [6] = 'ls', [14] = 'ls', [213] = 'ls', [214] = 'ls' }
local PUBLIC = { [9] = true, [10] = true, [11] = true, [13] = true, [14] = true, [212] = true, [214] = true, [220] = true, [222] = true }
local function my_name()
    local ok, pt = pcall(vana.game.party)
    local m = ok and pt and pt.members and pt.members[1]
    return m and m.name ~= '' and m.name or nil
end
local function said_by_me(low, me)
    -- (the speaker's own name at the start of the line: "Name :", "<Name>", "(Name)")
    return low:find(me .. ' :', 1, true) or low:find('<' .. me .. '>', 1, true) or low:find('(' .. me .. ')', 1, true)
end
function T.on_text(mode, msg)
    local sound = SOUND_FOR[mode]
    local me = PUBLIC[mode] and my_name()
    if me then
        local low, lme = msg:lower(), me:lower()
        if low:find(lme, 1, true) and not said_by_me(low, lme) then alert('name') return end
    end
    if sound then alert(sound) end
end

local function C(hex) return L.rgba(hex) end
function T.widgets(cfg, w, h)
    cfg_ref = cfg
    local master = { on('talk_on', true) }
    if imgui.Checkbox('Happy Talks on##octk_on', master) then set('talk_on', master[1]) end
    imgui.SameLine(0, S(8))
    imgui.TextColored(C(P.dim), 'spoken alerts for tells, invites, trades and more')
    imgui.Dummy({ 1, S(4) })
    imgui.TextColored(C(P.gold2), 'Voice')
    local cur = pack()
    local per = (w > S(520)) and 3 or 2
    local cw = math.floor((w - S(16) - (per - 1) * S(8)) / per)
    local pw = S(44)
    for i, p in ipairs(PACKS) do
        if (i - 1) % per ~= 0 then imgui.SameLine(0, S(8)) end
        local sel = cur == p.id
        imgui.PushStyleColor(21, C(sel and P.accent or P.glass))
        if imgui.Button((sel and '> ' or '') .. p.label .. '##octk_pk' .. i, { cw - pw - S(4), 0 }) then set('talk_pack', p.id) play('tell', p.id) end
        imgui.PopStyleColor(1)
        if imgui.IsItemHovered() then imgui.SetTooltip(p.tip) end
        imgui.SameLine(0, S(4))
        if imgui.Button('Play##octk_pp' .. i, { pw, 0 }) then play('tell', p.id) end
    end
    imgui.Dummy({ 1, S(6) })
    imgui.TextColored(C(P.gold2), 'Alerts')
    local x0 = imgui.GetCursorPosX() or 0
    for i, a in ipairs(ALERTS) do
        local v = { on('talk_' .. a.key, true) }
        if imgui.Checkbox(a.label .. '##octk_a' .. i, v) then set('talk_' .. a.key, v[1]) end
        imgui.SameLine(x0 + S(250))
        if imgui.SmallButton('Test##octk_t' .. i) then play(a.key) end
        if a.sfx then
            imgui.SameLine(0, S(6))
            local cs = sfx_of(a.key)
            imgui.PushItemWidth(S(110))
            if imgui.BeginCombo('##octk_snd' .. i, cs) then
                for _, n in ipairs(SFX) do
                    if imgui.Selectable(n .. '##octk_sel' .. i .. n, n == cs) then set('talk_' .. a.key .. '_snd', n) play(a.key) end
                end
                imgui.EndCombo()
            end
            imgui.PopItemWidth()
        end
    end
    imgui.Dummy({ 1, S(6) })
    imgui.TextColored(C(P.dim), "Unload chatmon if it's loaded, so you only hear one.")
end

return T
