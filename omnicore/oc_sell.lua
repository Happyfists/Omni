-------------------------------------------------------------------------------
-- Omni Core tool: Sell It (ported from omni's omni_sell.lua)
--   Sells with the server's /sellit command ("/sellit water crystal" sells every water crystal in your bag), one item
--   at a time: send, wait until it's gone from the bag, then the next. A saved sell list ("Sell it now" sells all of
--   it), and an inventory search to sell one item or add it to the list. Saved to sell_list.txt in Omni Core's folder.
-------------------------------------------------------------------------------

local L = require('oc_look')
local imgui = vana.imgui
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local T = { id = 'sell', name = 'Sell It', icon = 'coins', widgets = true }
local W
function T.attach(w) W = w end

local GAP, TIMEOUT = 1.0, 20
local list = {}
local filter, add_name = { '' }, { '' }
local queue = nil
local status, status_col = nil, nil

local function path() return (addon and addon.path or '.') .. '\\sell_list.txt' end
local function save()
    pcall(function ()
        local f = io.open(path(), 'w')
        if not f then return end
        for _, n in ipairs(list) do f:write(n, '\n') end
        f:close()
    end)
end
function T.seed()
    local f = io.open(path(), 'r')
    if not f then return end
    for raw in f:lines() do
        local line = raw:gsub('\r$', ''):gsub('^%s+', ''):gsub('%s+$', '')
        if line ~= '' then list[#list + 1] = line end
    end
    f:close()
end

local function say(text, col)
    status, status_col = text, col or P.gold2
    if W then W.note('Sell It: ' .. text) end
end

local function inventory()
    local out = {}
    pcall(function ()
        local c = vana.game.container(0)
        if not c then return end
        for i = 1, (c.capacity or 81) - 1 do
            local it = c[i]
            if it and it.id and it.id > 0 and it.id ~= 65535 then
                local row = vana.gamedata.items[it.id]
                local flags = row and (row.flags or row.Flags) or 0
                if row and row.name and math.floor(flags / 0x1000) % 2 == 0 then
                    out[#out + 1] = { id = it.id, count = it.count or 1, name = row.name }
                end
            end
        end
    end)
    return out
end
local function in_list(name)
    for _, n in ipairs(list) do if n:lower() == name:lower() then return true end end
    return false
end
local function add_to_list(name)
    name = tostring(name or ''):gsub('^%s+', ''):gsub('%s+$', '')
    if name ~= '' and not in_list(name) then list[#list + 1] = name save() end
end
local function held(name)
    local n = 0
    for _, it in ipairs(inventory()) do if it.name:lower() == name:lower() then n = n + it.count end end
    return n
end
local function start(names, label)
    local l = {}
    for _, n in ipairs(names) do l[#l + 1] = n end
    if #l == 0 then say('Nothing to sell.', P.danger) return end
    queue = { names = l, pos = 0, current = nil, next_at = L.t, sold = 0 }
    say('Selling ' .. label .. '...', P.warn)
end

function T.tick()
    if queue == nil or L.t < queue.next_at then return end
    if queue.current ~= nil then
        local left = held(queue.current)
        if left > 0 and L.t - queue.sent_at < TIMEOUT then queue.next_at = L.t + 0.5 return end
        if left == 0 then queue.sold = queue.sold + 1
        else say(string.format('%s did not sell (still %d in your bag) - skipping it.', queue.current, left), P.danger) end
        queue.current = nil
        queue.next_at = L.t + GAP
        return
    end
    while queue.pos < #queue.names do
        queue.pos = queue.pos + 1
        local name = queue.names[queue.pos]
        if held(name) > 0 then
            queue.current, queue.sent_at = name, L.t
            say(string.format('Selling %s (%d of %d)...', name, queue.pos, #queue.names), P.warn)
            pcall(vana.chat.run, '/sellit ' .. name:lower())
            queue.next_at = L.t + 1.0
            return
        end
    end
    local n = queue.sold
    queue = nil
    say(string.format('Done - sold %d item%s.', n, n == 1 and '' or 's'), P.ok)
end
T.sell_names = start
T.busy = function () return queue ~= nil end

local function C(hex) return L.rgba(hex) end
local function nice(n) return (n:gsub("(%a)([%w']*)", function (f, r) return f:upper() .. r end)) end

function T.widgets(cfg, w, h)
    imgui.TextColored(C(P.dim), 'Uses /sellit for each item, one after another.')
    imgui.Spacing()
    imgui.TextColored(C(P.accent), string.format('MY SELL LIST (%d)', #list))
    local shown = {}
    for i, n in ipairs(list) do shown[#shown + 1] = { name = n, i = i } end
    table.sort(shown, function (a, b) return a.name:lower() < b.name:lower() end)
    local cols = math.max(1, math.floor(w / S(190)))
    local cw = (w - S(10) * (cols - 1)) / cols
    local rows = math.ceil(#shown / cols)
    local remove = nil
    local x0 = imgui.GetCursorPosX()
    for r = 1, rows do
        for c = 1, cols do
            local e = shown[(c - 1) * rows + r]
            if e then
                local cx = x0 + (c - 1) * (cw + S(10))
                if c == 1 then imgui.SetCursorPosX(cx) else imgui.SameLine(cx) end
                imgui.Text(nice(e.name))
                imgui.SameLine(cx + cw - S(22))
                if imgui.SmallButton('x##ocs_rm' .. e.i) then remove = e.i end
                if imgui.IsItemHovered() then imgui.SetTooltip('Take ' .. nice(e.name) .. ' off the list') end
            end
        end
    end
    if remove then table.remove(list, remove) save() end
    if #list == 0 then imgui.TextColored(C(P.dim), 'Empty - add items on the line below, or "+ List" next to a bag item.') end
    imgui.Spacing()
    imgui.PushItemWidth(S(220))
    imgui.InputTextWithHint('##ocs_add', 'item to add', add_name, 64)
    imgui.PopItemWidth()
    imgui.SameLine(0, S(6))
    if imgui.Button('Add to list##ocs_addb') then add_to_list(add_name[1]) add_name[1] = '' end
    imgui.SameLine(0, S(14))
    if imgui.Button('Sell it now##ocs_now') then start(list, 'your sell list') end
    if queue ~= nil then
        imgui.SameLine(0, S(10))
        if imgui.Button('Stop selling##ocs_stop') then
            local n = queue.sold
            queue = nil
            say(string.format('Stopped - sold %d item%s.', n, n == 1 and '' or 's'), P.warn)
        end
    end
    imgui.Spacing()
    imgui.TextColored(C(P.dim), 'Bag search:')
    imgui.SameLine(0, S(6))
    imgui.PushItemWidth(S(220))
    imgui.InputText('##ocs_filter', filter, 64)
    imgui.PopItemWidth()
    local q = tostring(filter[1] or ''):lower():gsub('^%s+', ''):gsub('%s+$', '')
    if q ~= '' then
        local totals, order = {}, {}
        for _, it in ipairs(inventory()) do
            if it.name:lower():find(q, 1, true) then
                if not totals[it.name] then totals[it.name] = 0 order[#order + 1] = it.name end
                totals[it.name] = totals[it.name] + it.count
            end
        end
        if #order == 0 then imgui.TextColored(C(P.danger), 'Nothing sellable in your bag matches that.') end
        for i = 1, math.min(#order, 12) do
            local name = order[i]
            if imgui.SmallButton('Sell##ocs_one' .. i) then start({ name }, name) end
            imgui.SameLine()
            if not in_list(name) then
                if imgui.SmallButton('+ List##ocs_l' .. i) then add_to_list(name) end
                imgui.SameLine()
            end
            imgui.TextColored(C(in_list(name) and P.gold2 or P.text), string.format('%s  x%d', name, totals[name]))
        end
    end
    if status then
        imgui.Spacing()
        imgui.TextColored(C(status_col or P.text), status)
    end
end

return T
