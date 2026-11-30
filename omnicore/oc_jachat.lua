-------------------------------------------------------------------------------
-- Omni Core tool: JA Chat (ported from omni's omni_jachat.lua) - your own line in party chat for each job ability
--   Type a line in an ability's box and, whenever you use it, the line goes to /p. Several lines: split them with " | "
--   and one is picked at random (never the same twice running). Start a line with /s, /sh, /l, /l2 or /y for another
--   chat (/em and other commands are typed instead). <t> and <me> are filled in.
--   Lines go as a chat packet (not typed), so they never cut off a macro that's still running; or "typed" mode: typed
--   3 s after your last action. Saved to jachat.txt in Omni Core's folder (omni's own lines are copied in once).
--   The list: abilities you've lines for, ones you've used, and any you add by name.
--   /oc jachat on | off | last | typed | packet
-------------------------------------------------------------------------------

local L = require('oc_look')
local imgui = vana.imgui
local P, S = L.P, L.S
local A = require('oc_action')

local T = { id = 'jachat', name = 'JA Chat', icon = 'comment', widgets = true }
local W
function T.attach(w) W = w end
local function note(t) if W then W.note('JA Chat: ' .. t) end end

local SEP = ' | '
local st = { on = true, mode = 'packet', lines = {} }
local bufs, seen_list, add_buf = {}, {}, { '' }
local dirty_at = nil

local function root()
    local p = (addon and addon.path or '.'):gsub('[\\/]+$', '')
    local r = p:gsub('[\\/]addons[\\/]vanacore[\\/]omnicore$', '')
    return p, (r ~= p) and r or nil
end
local function path() return (root()) .. '\\jachat.txt' end

local function split(b)
    local out = {}
    for raw in (b .. SEP):gmatch('(.-)' .. SEP:gsub('%p', '%%%0')) do
        local piece = raw:match('^%s*(.-)%s*$')
        if piece ~= '' then out[#out + 1] = piece end
    end
    return out
end
local function serialize()
    local out = { 'on\t' .. (st.on and '1' or '0'), 'mode\t' .. st.mode }
    local keys = {}
    for k, v in pairs(st.lines) do if #v.texts > 0 then keys[#keys + 1] = k end end
    table.sort(keys)
    for _, k in ipairs(keys) do
        for _, line in ipairs(st.lines[k].texts) do out[#out + 1] = st.lines[k].name .. '\t' .. line:gsub('[\r\n\t]', ' ') end
    end
    return table.concat(out, '\n') .. '\n'
end
local function save()
    pcall(function ()
        local f = io.open(path(), 'w')
        if not f then return end
        f:write(serialize())
        f:close()
    end)
end
local function parse(text)
    local on, mode, lines = true, 'packet', {}
    for raw in (text .. '\n'):gmatch('([^\n]*)\n') do
        local line = raw:gsub('\r$', '')
        local a, b = line:match('^([^\t]+)\t(.*)$')
        if a == 'on' then on = (b == '1')
        elseif a == 'mode' then mode = (b == 'typed') and 'typed' or 'packet'
        elseif a and b and not b:match('^%s*$') then
            local k = a:lower()
            lines[k] = lines[k] or { name = a, texts = {} }
            for _, piece in ipairs(split(b)) do table.insert(lines[k].texts, piece) end
        end
    end
    return on, mode, lines
end
local function read(p)
    local f = io.open(p, 'r')
    if not f then return nil end
    local s = f:read('*a')
    f:close()
    return s
end
function T.seed()
    local text = read(path())
    if not text then
        -- first run: omni's lines (config\addons\omni\jachat.txt), copied once
        local _, r = root()
        text = r and read(r .. '\\config\\addons\\omni\\jachat.txt')
        if text then
            st.on, st.mode, st.lines = parse(text)
            save()
            return
        end
        return
    end
    st.on, st.mode, st.lines = parse(text)
end

local CHANNELS = { p = 4, party = 4, s = 0, say = 0, sh = 1, shout = 1, l = 5, linkshell = 5, l2 = 27, linkshell2 = 27, y = 26, yell = 26 }
local LOG = { [0] = 1, [1] = 2, [4] = 5, [5] = 6, [26] = 11, [27] = 213 }
local function my_name()
    local ok, pt = pcall(vana.game.party)
    return ok and pt and pt.members and pt.members[1] and pt.members[1].name or nil
end
local function target_name()
    local ok, tg = pcall(vana.game.target)
    if not ok or not tg or not tg.index or tg.index == 0 then return nil end
    local oke, e = pcall(vana.game.entity, tg.index)
    return oke and e and e.name or nil
end
local function chat_packet(mode, text)
    local b = { 0xB5, 0x00, 0x00, 0x00, mode, 0x00 }
    for i = 1, math.min(#text, 150) do b[#b + 1] = text:byte(i) end
    b[#b + 1] = 0
    while #b % 4 ~= 0 do b[#b + 1] = 0 end
    b[2] = (#b / 4) * 2
    local up = unpack or table.unpack
    return string.char(up(b))
end
local function send_line(text)
    local mode, body = 4, text
    local pre, rest = text:match('^/(%S+)%s+(.*)$')
    if pre then mode, body = CHANNELS[pre:lower()], rest end
    local me = my_name()
    body = body:gsub('<[tT]>', target_name() or 'it'):gsub('<[mM][eE]>', me or 'me')
    if mode == nil or body:find('<%a+>') then
        pcall(vana.chat.run, text:sub(1, 1) == '/' and text or ('/p ' .. text))
        return
    end
    local ok = pcall(function (...) return vana.packets.inject(...) end, false, 0xB5, chat_packet(mode, body))
    if ok then pcall(vana.chat.write, ('(%s) %s'):format(me or '?', body), LOG[mode] or 5)
    else pcall(vana.chat.run, '/p ' .. body) end
end

local pending, last_action = nil, 0
local last_key, last_t, last_pick, last_seen = '', 0, {}, nil
local function remember(name)
    for _, n in ipairs(seen_list) do if n:lower() == name:lower() then return end end
    seen_list[#seen_list + 1] = name
    table.sort(seen_list, function (a, b) return a:lower() < b:lower() end)
end
local function say(name)
    if not name then return end
    last_seen = name
    remember(name)
    if not st.on then return end
    local v = st.lines[name:lower()]
    if not v or #v.texts == 0 then return end
    if name == last_key and L.t - last_t < 4 then return end
    last_key, last_t = name, L.t
    local i = 1
    if #v.texts > 1 then repeat i = math.random(#v.texts) until i ~= last_pick[name:lower()] end
    last_pick[name:lower()] = i
    if st.mode == 'typed' then pending = v.texts[i] else send_line(v.texts[i]) end
end
local function ability_name(id)
    for _, k in ipairs({ id + 512, id }) do
        local ok, r = pcall(function () return vana.gamedata.abilities[k] end)
        local n = ok and r and (r.name or r.en)
        if n and n ~= '' and n ~= '.' then return n end
    end
    return nil
end

local zoning = false
function T.on_packet(id, d)
    if id == 0x00B then zoning = true return end
    if id == 0x00A then zoning = false return end
    if id ~= 0x028 or zoning then return end
    local ok, act = pcall(A.parse, d)
    if not ok or not act then return end
    local okm, me = pcall(vana.game.self)
    if not okm or act.actor_id ~= me then return end
    last_action = L.t
    if act.category == 6 or act.category == 14 or act.category == 15 then say(ability_name(act.param % 1024)) end
end
function T.on_packet_out(id, d)
    if id ~= 0x01A or zoning or #d < 0x0E then return end
    local cat = (d:byte(0x0A + 1) or 0) + (d:byte(0x0B + 1) or 0) * 256
    if cat ~= 9 then return end
    last_action = L.t
    say(ability_name((d:byte(0x0C + 1) or 0) + (d:byte(0x0D + 1) or 0) * 256))
end
function T.tick()
    if pending and L.t - last_action >= 3 then
        local text = pending
        pending = nil
        pcall(vana.chat.run, text:sub(1, 1) == '/' and text or ('/p ' .. text))
    end
    if dirty_at and L.t - dirty_at > 1 then dirty_at = nil save() end
end

T.commands = { jachat = function (rest)
    local sub = (rest or ''):lower()
    if sub == 'on' then st.on = true save()
    elseif sub == 'off' then st.on = false save()
    elseif sub == 'last' then
        local v = last_seen and st.lines[last_seen:lower()]
        note(('last ability seen: %s - %d line(s).'):format(tostring(last_seen or 'none yet'), v and #v.texts or 0))
        return
    elseif sub == 'typed' or sub == 'packet' then
        st.mode = sub save()
        note(sub == 'typed' and 'lines are typed, 3 seconds after your last action.' or 'lines go straight away as a chat packet.')
        return
    end
    note('JA Chat is ' .. (st.on and 'on.' or 'off.'))
end }

local function C(hex) return L.rgba(hex) end
local function row(name)
    local k = name:lower()
    local v = st.lines[k]
    local b = bufs[k]
    if not b then b = { v and table.concat(v.texts, SEP) or '' } bufs[k] = b end
    imgui.AlignTextToFramePadding()
    local n = v and #v.texts or 0
    imgui.TextColored(C(n > 0 and P.gold2 or P.dim), n > 1 and ('%s (%d)'):format(name, n) or name)
    imgui.SameLine(S(170))
    imgui.PushItemWidth(-1)
    if imgui.InputText('##ocjc_' .. k, b, 1000) then
        st.lines[k] = { name = name, texts = split(b[1]) }
        dirty_at = L.t
    end
    imgui.PopItemWidth()
    if imgui.IsItemHovered() and n > 1 then imgui.SetTooltip(table.concat(v.texts, '\n')) end
end

function T.widgets(cfg, w, h)
    local on = { st.on }
    if imgui.Checkbox('Say my line in party when I use a job ability##ocjc_on', on) then st.on = on[1] save() end
    imgui.SameLine(0, S(16))
    local typed = { st.mode == 'typed' }
    if imgui.Checkbox('Typed (after macros)##ocjc_typed', typed) then st.mode = typed[1] and 'typed' or 'packet' save() end
    imgui.TextColored(C(P.dim), 'Empty box = nothing said. Several lines? Split them with  |  and one is picked at random.')
    imgui.TextColored(C(P.dim), 'Lines go to /p - start a line with / for another chat (/s, /l, /em). <t> works.')
    imgui.PushItemWidth(S(200))
    local enter = imgui.InputTextWithHint('##ocjc_add', 'add an ability by name', add_buf, 64, 32)
    imgui.PopItemWidth()
    imgui.SameLine(0, S(6))
    if (imgui.Button('Add##ocjc_addb') or enter) and add_buf[1]:match('%S') then
        remember((add_buf[1]:gsub('^%s+', ''):gsub('%s+$', '')))
        add_buf[1] = ''
    end
    imgui.Separator()
    local shown, list = {}, {}
    for _, n in ipairs(seen_list) do if not shown[n:lower()] then shown[n:lower()] = true list[#list + 1] = n end end
    for k, v in pairs(st.lines) do if not shown[k] then shown[k] = true list[#list + 1] = v.name end end
    table.sort(list, function (a, b) return a:lower() < b:lower() end)
    if #list == 0 then imgui.TextColored(C(P.dim), 'No abilities yet - use one, or add it by name above.') end
    for _, n in ipairs(list) do row(n) end
end

return T
