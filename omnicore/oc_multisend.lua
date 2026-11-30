-------------------------------------------------------------------------------
-- Omni Core tool: Multisend (ported from omni's omni_multisend.lua)
--   Uses the Multisend plugin (/ms) to drive your other character on this PC:
--     Follow Me    your other character walks after you (/ms followme on|off)
--     Sim-cast     the spell you cast, your alt casts too (and weapon skills, job abilities; or "copy everything":
--                  engage / disengage, ranged, items, /heal). Enemies: /assist you then <t> (or <bt> / their <t>),
--                  you or other players by name, self-only spells on <me>.
--     Quick buttons assist, attack, stop, follow, and a free command box.
--   CatsEyeXI allows one other character, so it all goes to "the others" (/ms sendothers).
-------------------------------------------------------------------------------

local L = require('oc_look')
local imgui = vana.imgui
local P, S = L.P, L.S

local T = { id = 'multisend', name = 'Multisend', icon = 'users', widgets = true }
local cfg_ref = nil
local followme = false
local queue, last_sent = {}, nil
local free_cmd = { '' }
local assisted = { index = nil, at = -100 }
local ASSIST_GAP = 0.8

local function s(k, d) local c = cfg_ref if not c or c['ms_' .. k] == nil then return d end return c['ms_' .. k] end
local function set(k, v) if cfg_ref then cfg_ref['ms_' .. k] = v T.dirty = true end end
local function run(cmd) pcall(vana.chat.run, cmd) end
local function to_alts(cmd) return '/ms sendothers ' .. cmd end
local function my_name()
    local ok, pt = pcall(vana.game.party)
    if ok and pt and pt.members and pt.members[1] then return pt.members[1].name end
    return nil
end
local me_index = nil
local function my_index()
    if me_index then
        local ok, e = pcall(vana.game.entity, me_index)
        if ok and e and e.is_self then return me_index end
    end
    for i = 0, 2303 do
        local ok, e = pcall(vana.game.entity, i)
        if ok and e and e.is_self then me_index = i return i end
    end
    return nil
end
local function row(tbl, id)
    local ok, r = pcall(function () return vana.gamedata[tbl][id] end)
    return ok and r or nil
end
local function rd16(d, o) return (d:byte(o + 1) or 0) + (d:byte(o + 2) or 0) * 256 end

local function target_for(index)
    if index == 0 or index == my_index() then
        if s('copy_all', false) then return '<me>', true end
        return my_name() or '<me>', true
    end
    local ok, e = pcall(vana.game.entity, index)
    if ok and e and e.is_pc and e.name then return e.name, false end
    return (s('enemy_target', 'assist') == 'bt') and '<bt>' or '<t>', false, true
end
local function wait() if s('copy_all', false) then return tonumber(s('all_delay', 0.3)) or 0.3 end return tonumber(s('delay', 0)) or 0 end
local function send(cmd, enemy, index)
    local at = L.t + wait()
    if enemy and s('enemy_target', 'assist') == 'assist' then
        local me = my_name()
        local same = index and index ~= 0 and assisted.index == index and L.t - assisted.at < 300
        if me and me ~= '' and not same then
            queue[#queue + 1] = { at = at, cmd = to_alts('/assist ' .. me) }
            at = at + ASSIST_GAP
            assisted.index, assisted.at = index, L.t
        elseif same then assisted.at = L.t end
    end
    queue[#queue + 1] = { at = at, cmd = to_alts(cmd) }
end
local function on(k) return s('copy_all', false) or s(k, false) end

local function on_action_out(d)
    if #d < 14 then return end
    local index, category, param = rd16(d, 0x08), rd16(d, 0x0A), rd16(d, 0x0C)
    local cmd, enemy = nil, false
    if category == 0x03 and on('simcast') then
        local sp = row('spells', param)
        local name = sp and (sp.name or sp.en)
        if name and name ~= '' then
            local tgt, _, is_enemy = target_for(index)
            local tg = sp.targets or sp.valid_targets
            if tg == 1 then tgt, is_enemy = '<me>', false end
            enemy = is_enemy == true
            cmd = ('/ma "%s" %s'):format(name, tgt)
        end
    elseif category == 0x07 and on('copy_ws') then
        local r = row('weapon_skills', param) or row('abilities', param)
        local name = r and (r.name or r.en)
        if name and name ~= '' then cmd, enemy = ('/ws "%s" %s'):format(name, (s('enemy_target', 'assist') == 'bt') and '<bt>' or '<t>'), true end
    elseif category == 0x09 and on('copy_ja') then
        local r = row('abilities', param + 512)
        if not (r and (r.name or r.en)) then r = row('abilities', param) end
        local name = r and (r.name or r.en)
        if name and name ~= '' then
            local tgt, is_me, is_enemy = target_for(index)
            if is_me then tgt = '<me>' end
            enemy = is_enemy == true
            cmd = ('/ja "%s" %s'):format(name, tgt)
        end
    elseif s('copy_all', false) and category == 0x02 then cmd, enemy = '/attack <t>', true
    elseif s('copy_all', false) and category == 0x04 then cmd = '/attack off' assisted.index = nil
    elseif s('copy_all', false) and category == 0x10 then cmd, enemy = '/ra <t>', true
    end
    if cmd then send(cmd, enemy, index) end
end
local function on_item_out(d)
    if #d < 0x11 then return end
    local index, slot, bagn = rd16(d, 0x0C), d:byte(0x0E + 1) or 0, d:byte(0x10 + 1) or 0
    local ok, c = pcall(vana.game.container, bagn)
    local it = ok and c and c[slot]
    if not it or not it.id or it.id == 0 or it.id == 65535 then return end
    local r = row('items', it.id)
    local name = r and r.name
    if not name or name == '' then return end
    local tgt, is_me, is_enemy = target_for(index)
    if is_me then tgt = '<me>' end
    send(('/item "%s" %s'):format(name, tgt), is_enemy == true, index)
end
local function on_heal_out(d)
    local mode = d:byte(0x04 + 1) or 0
    local on_now
    if mode == 1 then on_now = true elseif mode == 2 then on_now = false
    else
        local ok, st = pcall(function () local r = { vana.game.self() } return r[7] end)
        on_now = not (ok and st == 33)
    end
    send(on_now and '/heal on' or '/heal off', false, nil)
end

function T.on_packet_out(id, d)
    if id == 0x01A and (s('copy_all', false) or s('simcast', false) or s('copy_ws', false) or s('copy_ja', false)) then pcall(on_action_out, d)
    elseif id == 0x037 and s('copy_all', false) then pcall(on_item_out, d)
    elseif id == 0x0E8 and s('copy_all', false) then pcall(on_heal_out, d) end
end
function T.tick(cfg)
    cfg_ref = cfg
    if #queue > 0 and L.t >= queue[1].at then
        local q = table.remove(queue, 1)
        run(q.cmd)
        last_sent = q.cmd
    end
end
T.following = function () return followme end
T.toggle_follow = function () followme = not followme run('/ms followme ' .. (followme and 'on' or 'off')) end
T.commands = { follow = function () T.toggle_follow() end }

local function C(hex) return L.rgba(hex) end
local LW = 120
local function section(title, first)
    if not first then imgui.Dummy({ 1, S(6) }) end
    imgui.TextColored(C(P.gold2), title)
    imgui.Separator()
end
local function label(text)
    local y = imgui.GetCursorPosY() or 0
    imgui.SetCursorPosY(y + S(3))
    imgui.Text(text)
    imgui.SameLine(S(LW))
    imgui.SetCursorPosY(y)
end
local function check(lbl, k, tip)
    local v = { s(k, false) == true }
    if imgui.Checkbox(lbl, v) then set(k, v[1]) end
    if tip and imgui.IsItemHovered() then imgui.SetTooltip(tip) end
end
local function note(text, w)
    imgui.SetCursorPosX(S(LW))
    imgui.PushTextWrapPos(0)
    imgui.TextColored(C(P.dim), text)
    imgui.PopTextWrapPos()
end

function T.widgets(cfg, w, h)
    cfg_ref = cfg
    local me = my_name() or 'you'
    local fullW = w - S(LW) - S(10)
    section('Follow Me', true)
    label('Follow Me')
    imgui.PushStyleColor(21, C(followme and '#338C38' or '#732828'))
    if imgui.Button(followme and 'ON##ocms_fm' or 'OFF##ocms_fm', { S(80), 0 }) then T.toggle_follow() end
    imgui.PopStyleColor(1)
    imgui.SameLine(0, S(10))
    imgui.TextColored(C(P.dim), 'Your other character walks where ' .. me .. ' walks.')
    note('Uses the Multisend plugin. If nothing happens, load it in both games (/plugin load multisend ashita).')

    section('Sim-cast')
    label('Copy everything')
    check('##ocms_all', 'copy_all', 'Spells, weapon skills, job abilities, engage / disengage, ranged attacks, items and /heal:\nyour other character does whatever you do, a moment after you.')
    imgui.SameLine(0, S(10))
    if s('copy_all', false) then
        local ad = { tonumber(s('all_delay', 0.3)) or 0.3 }
        imgui.PushItemWidth(S(60))
        if imgui.InputFloat('##ocms_alld', ad, 0, 0, '%.1f') then set('all_delay', math.max(0, math.min(5, ad[1]))) end
        imgui.PopItemWidth()
        imgui.SameLine(0, S(6))
        imgui.TextColored(C(P.ok), 'seconds after you - everything you do, they do')
    else
        imgui.TextColored(C(P.dim), 'Off - only the ticks below are copied')
    end
    label('Copy my')
    check('Spells##ocms_sc', 'simcast', 'Every spell you cast, your other character casts too.')
    imgui.SameLine(0, S(20))
    check('Weapon skills##ocms_ws', 'copy_ws')
    imgui.SameLine(0, S(20))
    check('Job abilities##ocms_ja', 'copy_ja')
    label('Enemy target')
    local MODES = { 'assist', 'bt', 't' }
    local NAMES = { assist = 'Assist me, then <t>', bt = 'Battle target (<bt>)', t = 'Their own target (<t>)' }
    local cur = s('enemy_target', 'assist')
    imgui.PushItemWidth(S(240))
    if imgui.BeginCombo('##ocms_et', NAMES[cur] or NAMES.assist) then
        for _, m in ipairs(MODES) do if imgui.Selectable(NAMES[m], m == cur) then set('enemy_target', m) end end
        imgui.EndCombo()
    end
    imgui.PopItemWidth()
    if imgui.IsItemHovered() then imgui.SetTooltip('Assist me: they /assist you, then cast on <t> a second later - works on a fresh mob.\nBattle target: only finds a mob your party has already claimed.') end
    label('Wait')
    local d = { tonumber(s('delay', 0)) or 0 }
    imgui.PushItemWidth(S(60))
    if imgui.InputFloat('##ocms_delay', d, 0, 0, '%.1f') then set('delay', math.max(0, math.min(10, d[1]))) end
    imgui.PopItemWidth()
    imgui.SameLine(0, S(8))
    imgui.TextColored(C(P.dim), 'seconds before they copy you')
    if last_sent then imgui.SetCursorPosX(S(LW)) imgui.TextColored(C(P.ok), 'Last sent: ' .. last_sent) end

    section('Quick commands')
    label('Do')
    local bw = math.floor((fullW - S(12)) / 4)
    if imgui.Button('Assist me##ocms_as', { bw, 0 }) then run(to_alts('/assist ' .. me)) end
    imgui.SameLine(0, S(4))
    if imgui.Button('Attack##ocms_at', { bw, 0 }) then run(to_alts('/attack <bt>')) end
    imgui.SameLine(0, S(4))
    if imgui.Button('Stop attacking##ocms_off', { bw, 0 }) then run(to_alts('/attack off')) end
    imgui.SameLine(0, S(4))
    if imgui.Button('Follow me##ocms_fol', { bw, 0 }) then run(to_alts('/follow ' .. me)) end
    label('Command')
    imgui.PushItemWidth(fullW - S(80))
    local enter = imgui.InputText('##ocms_free', free_cmd, 120, 32)
    imgui.PopItemWidth()
    imgui.SameLine(0, S(6))
    if (imgui.Button('Send##ocms_send', { S(70), 0 }) or enter) and free_cmd[1] ~= '' then
        local c = free_cmd[1]
        if c:sub(1, 1) ~= '/' then c = '/' .. c end
        run(to_alts(c))
        last_sent = to_alts(c)
    end
    note('Any command, e.g. /ma "Haste" ' .. me .. ' - your other character does it.')
end

return T
