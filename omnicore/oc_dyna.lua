-------------------------------------------------------------------------------
-- Omni Core: Dynamis drops (Omni Core's own code, MIT - see LICENSE).
--   Dynamis > Drops: pick a zone - its relic armour, its -1 pieces (the Dreamlands), CatsEyeXI's GEO / RUN pieces,
--   and its bosses / chapter NMs with their pop items and drops. Green = you have it (or its upgrade: +1 / +2, and
--   for a -1 piece the +1 it became), red = you haven't. Read from every bag (inventory, safes, storage, locker,
--   satchel, sack, case, wardrobes); tick anything you keep somewhere it can't see (a storage slip, a mule).
--   Data: oc_dyna_data.lua.
-------------------------------------------------------------------------------

local L = require('oc_look')
local P, F, S = L.P, L.F, L.S
local imgui = vana.imgui

local T = { id = 'dyna', name = 'Drops', icon = 'skull', group = 'Dynamis', order = 1, widgets = true }
local D
local function data()
    if D then return D end
    local ok, d = pcall(require, 'oc_dyna_data')
    D = (ok and type(d) == 'table') and d or { ZONES = {}, RELIC = {}, MINUS = {}, BOSSES = {} }
    return D
end

local function norm(s) return (tostring(s or ''):lower():gsub('[^%w%+%-]', '')) end
local JOBS = { 'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG', 'SMN', 'BLU',
    'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN' }

-- what you own, by name (every bag), looked at again every few seconds while the page is open
local own = { names = {}, at = -100 }
local function clock() local ok, t = pcall(vana.time.clock) return ok and t or os.clock() end
local function scan()
    if clock() - own.at < 4 then return end
    own.at = clock()
    local names = {}
    for bag = 0, 16 do
        pcall(function ()
            local b = vana.game.container(bag)
            if not b or not b.capacity then return end
            for i = 1, b.capacity - 1 do
                local it = b[i]
                if it and it.id and it.id > 0 and it.id ~= 65535 then
                    local row = vana.gamedata.items[it.id]
                    if row then
                        if row.name then names[norm(row.name)] = true end
                        if row.log_name then names[norm(row.log_name)] = true names[norm((row.log_name:gsub('^an? ', ''):gsub('^pair of ', '')))] = true end
                    end
                end
            end
        end)
    end
    own.names = names
end
local function owned(n) return own.names[norm(n)] == true end

-- have it: in a bag (or its upgrade), or ticked by you
local function ticked(cfg, n) return type(cfg.dyna_have) == 'table' and cfg.dyna_have[norm(n)] == true end
local function set_tick(cfg, n, v)
    if type(cfg.dyna_have) ~= 'table' then cfg.dyna_have = {} end
    cfg.dyna_have[norm(n)] = v or nil
    T.dirty = true
end
local function have_relic(cfg, n)
    if owned(n) then return 'have' end
    if owned(n .. ' +1') or owned(n .. ' +2') then return 'upgraded' end
    if ticked(cfg, n) then return 'ticked' end
    return nil
end
local function have_minus(cfg, base)
    if owned(base .. ' -1') then return 'have' end
    if owned(base .. ' +1') or owned(base .. ' +2') then return 'upgraded' end
    if ticked(cfg, base .. ' -1') then return 'ticked' end
    return nil
end
local function have_item(cfg, n)
    if owned(n) then return 'have' end
    if ticked(cfg, n) then return 'ticked' end
    return nil
end

local ui = { zone = nil, job = { 0 } }
local GREEN, RED, DIM, GOLD = { 0.45, 0.88, 0.5, 1 }, { 0.95, 0.42, 0.42, 1 }, { 0.6, 0.62, 0.68, 1 }, { 0.95, 0.8, 0.45, 1 }

-- one line: [tick] item  (state)
local function row(cfg, key, label, state, tick_name, extra)
    local t = { state ~= nil }
    local from_bag = state == 'have' or state == 'upgraded'
    if from_bag then
        imgui.Checkbox('##dy_' .. key, t) -- (shown ticked; a bag says so)
    elseif imgui.Checkbox('##dy_' .. key, t) then
        set_tick(cfg, tick_name, t[1])
    end
    if imgui.IsItemHovered() then imgui.SetTooltip(from_bag and 'In your bags' or 'Tick if you have it somewhere Omni Core can\'t see (a slip, a mule)') end
    imgui.SameLine(0, 6)
    imgui.TextColored(state and GREEN or RED, label)
    if state == 'upgraded' then imgui.SameLine(0, 8) imgui.TextColored(DIM, '(upgraded)') end
    if extra and extra ~= '' then imgui.SameLine(0, 8) imgui.TextColored(DIM, extra) end
end

function T.widgets(cfg, w, h)
    data()
    scan()
    -- the zone you're in, if it's a Dynamis zone; else the one picked last
    if not ui.zone then
        local ok, _, zid = pcall(function () return vana.game.self() end)
        for _, z in ipairs(D.ZONES) do if ok and z[3] == zid then ui.zone = z[1] end end
        ui.zone = ui.zone or cfg.dyna_zone or 'SAN'
    end
    -- zones
    for i, z in ipairs(D.ZONES) do
        if i > 1 then imgui.SameLine(0, 4) end
        local sel = ui.zone == z[1]
        if sel then imgui.PushStyleColor(21, L.rgba(P.accent, 0.55)) end
        if imgui.SmallButton(z[2] .. '##dyz' .. z[1]) then ui.zone = z[1] cfg.dyna_zone = z[1] T.dirty = true end
        if sel then imgui.PopStyleColor(1) end
    end
    -- which jobs
    imgui.PushItemWidth(150)
    local names = { 'All jobs', 'My main job' }
    for _, j in ipairs(JOBS) do names[#names + 1] = j end
    if cfg.dyna_job then ui.job[1] = cfg.dyna_job end
    if imgui.Combo('##dyjob', ui.job, table.concat(names, '\0') .. '\0') then cfg.dyna_job = ui.job[1] T.dirty = true end
    imgui.PopItemWidth()
    local want_job = nil
    if ui.job[1] == 1 then
        pcall(function () local p = vana.game.player() local ok2, row_ = pcall(function () return vana.gamedata.jobs[p.main_job] end) want_job = ok2 and row_ and (row_.abbr or row_.short) or nil end)
        if not want_job then pcall(function () want_job = JOBS[vana.game.player().main_job] end) end
    elseif ui.job[1] >= 2 then want_job = JOBS[ui.job[1] - 1] end
    imgui.SameLine(0, 12)
    imgui.TextDisabled('green = have (or upgraded)   red = not yet   tick = have it somewhere else')
    imgui.Separator()

    local zinfo
    for _, z in ipairs(D.ZONES) do if z[1] == ui.zone then zinfo = z end end
    if not zinfo then return end
    local function job_ok(j) return not want_job or want_job == j end

    if imgui.BeginChild('##dyna_scroll', { 0, 0 }, false, 0) then
        -- relic armour
        local list, got = {}, 0
        for _, r in ipairs(D.RELIC) do
            if r[3] > 0 and job_ok(r[1]) then
                for _, zk in ipairs(r[5]) do if zk == ui.zone then list[#list + 1] = r end end
            end
        end
        for _, r in ipairs(list) do if have_relic(cfg, r[4]) then got = got + 1 end end
        if imgui.CollapsingHeader(('Relic armour  (%d / %d)##dy_rel'):format(got, #list), 32) then
            for i, r in ipairs(list) do
                row(cfg, 'r' .. i .. r[4], r[4], have_relic(cfg, r[4]), r[4], r[1] .. ' ' .. r[2] .. ' (Lv' .. r[3] .. ')')
            end
            if #list == 0 then imgui.TextDisabled('none for this job here') end
        end
        -- -1 pieces (Dreamlands)
        local mslots = D.MINUS[ui.zone]
        if mslots then
            local ml, mg = {}, 0
            for _, r in ipairs(D.RELIC) do
                if r[3] > 0 and mslots[r[2]] and job_ok(r[1]) then ml[#ml + 1] = r end
            end
            for _, r in ipairs(ml) do if have_minus(cfg, r[4]) then mg = mg + 1 end end
            if imgui.CollapsingHeader(('-1 pieces  (%d / %d)##dy_min'):format(mg, #ml), 32) then
                for i, r in ipairs(ml) do
                    row(cfg, 'm' .. i .. r[4], r[4] .. ' -1', have_minus(cfg, r[4]), r[4] .. ' -1', r[1] .. ' ' .. r[2])
                end
            end
        end
        -- GEO / RUN (CatsEyeXI's own)
        local cl, cg = {}, 0
        for _, r in ipairs(D.RELIC) do
            if r[3] == 0 and job_ok(r[1]) then
                for _, zk in ipairs(r[5]) do if zk == ui.zone then cl[#cl + 1] = r end end
            end
        end
        if #cl > 0 then
            for _, r in ipairs(cl) do if have_relic(cfg, r[4]) then cg = cg + 1 end end
            if imgui.CollapsingHeader(('GEO / RUN relic  (%d / %d)##dy_cx'):format(cg, #cl), 32) then
                for i, r in ipairs(cl) do row(cfg, 'c' .. i .. r[4], r[4], have_relic(cfg, r[4]), r[4], r[1] .. ' ' .. r[2]) end
            end
        end
        -- bosses and NMs
        local bl = D.BOSSES[ui.zone] or {}
        if #bl > 0 and imgui.CollapsingHeader('Bosses and NMs (Dynamis 2.0)##dy_boss', 32) then
            for bi, b in ipairs(bl) do
                imgui.Spacing()
                local tag = (b[2] == 'arch') and 'zone boss' or ((b[2] == 'mega') and 'mega boss' or 'NM')
                imgui.TextColored(GOLD, b[1])
                imgui.SameLine(0, 8)
                imgui.TextColored(b[2] == 'nm' and DIM or { 0.95, 0.55, 0.45, 1 }, '[' .. tag .. ']')
                imgui.SameLine(0, 8)
                imgui.TextDisabled('pop: ' .. b[3])
                imgui.Indent(18)
                for di, d in ipairs(b[4]) do
                    local is_tome = d[1]:find('Fiendish Tome', 1, true) ~= nil
                    if is_tome then
                        imgui.TextColored(DIM, '- ' .. d[1] .. '  (pops the next boss)')
                    else
                        local rate = d[2] == 'C' and 'common' or (d[2] == 'U' and 'uncommon' or (d[2] == 'R' and 'rare' or d[2]))
                        row(cfg, 'b' .. bi .. '_' .. di .. d[1], d[1], have_item(cfg, d[1]), d[1], rate)
                    end
                end
                imgui.Unindent(18)
            end
        end
        imgui.Spacing()
        imgui.TextDisabled("Relic zones: the 75-era tables; GEO / RUN, bosses and NMs: BG-Wiki's CatsEyeXI Dynamis page.")
    end
    imgui.EndChild()
end

return T
