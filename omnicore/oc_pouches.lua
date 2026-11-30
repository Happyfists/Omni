-------------------------------------------------------------------------------
-- Omni Core tool: Happy Pouches - personal copy only.
-- Omni Core's own code (MIT, see LICENSE); rewritten header for 1.1.0 - the code here was always Omni Core's own (vana
-- API); only the idea, using a stack of pouches one after another, came from the Windower addon "Pouches".
--   Opens a whole stack of pouches (Silt Pouch, Bead Pouch, coffers, bags...) one after another: a page with "Open all"
--   per item and the delay between uses; /oc pouches <item> | stop. Stops by itself on a zone, when you rest or fight,
--   or when the game says it can't (inventory full...).
-------------------------------------------------------------------------------

local L = require('oc_look')
local imgui = vana.imgui
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local T = { id = 'pouches', name = 'Pouches', icon = 'box-open', widgets = true }
local W
function T.attach(w) W = w end
local function msg(t) if W then W.note('Pouches: ' .. t) end end

local WORDS = { 'pouch', 'bag', 'box', 'coffer', 'purse', 'quiver', 'case', 'kit', 'chest', 'sack', 'crate', 'cache',
    'packet', 'grab', 'satchel', 'cask', 'pack' }
local st = { running = false, name = nil, id = nil, used = 0, start = 0, next_at = 0, zone = -1, delay = { 3.0 }, show_all = { false } }

local function zone_now() local ok, _, z = pcall(vana.game.self) return (ok and z) or 0 end
local function status_now()
    local ok, r = pcall(function () return { vana.game.self() } end)
    return (ok and r and r[7]) or 0
end
local function bag()
    local out = {}
    pcall(function ()
        local c = vana.game.container(0)
        for i = 1, (c and c.capacity or 81) - 1 do
            local it = c[i]
            if it and it.id and it.id ~= 0 and it.id ~= 65535 then out[#out + 1] = it end
        end
    end)
    return out
end
local function count_of(id)
    local n = 0
    for _, it in ipairs(bag()) do if it.id == id then n = n + (it.count or 1) end end
    return n
end
local function name_of(id)
    local ok, row = pcall(function () return vana.gamedata.items[id] end)
    return ok and row and row.name or nil
end
local function pouch_like(name)
    local low = name:lower()
    for _, w in ipairs(WORDS) do if low:find(w, 1, true) then return true end end
    return false
end
local function list()
    local by, out = {}, {}
    for _, it in ipairs(bag()) do
        local name = name_of(it.id)
        if name and name ~= '' and (st.show_all[1] or pouch_like(name)) then
            local e = by[it.id]
            if not e then e = { name = name, id = it.id, count = 0 } by[it.id] = e out[#out + 1] = e end
            e.count = e.count + (it.count or 1)
        end
    end
    table.sort(out, function (a, b) return a.name:lower() < b.name:lower() end)
    return out
end

local function stop(why)
    if not st.running then return end
    st.running = false
    msg(('stopped - %s. Used %d %s.'):format(why, st.used, st.name or ''))
end
local function start(name, id)
    if not id then
        local low = (name or ''):lower():gsub('^%s+', ''):gsub('%s+$', ''):gsub('^"(.*)"$', '%1')
        for _, e in ipairs(list()) do if e.name:lower() == low or e.name:lower():sub(1, #low) == low then name, id = e.name, e.id break end end
        if not id then
            st.show_all[1] = true
            for _, e in ipairs(list()) do if e.name:lower():sub(1, #low) == low then name, id = e.name, e.id break end end
            st.show_all[1] = false
        end
    end
    if not id then msg('no "' .. tostring(name) .. '" in your bag.') return end
    local n = count_of(id)
    if n == 0 then msg(name .. ' - none in your bag.') return end
    st.running, st.name, st.id, st.used, st.start, st.next_at, st.zone = true, name, id, 0, n, L.t, zone_now()
    msg(('found %d %s - using them. /oc pouches stop to stop.'):format(n, name))
end

function T.tick()
    if not st.running or L.t < st.next_at then return end
    if zone_now() ~= st.zone then stop('you zoned') return end
    if status_now() ~= 0 then stop('you are resting or fighting') return end
    if count_of(st.id) == 0 then st.running = false msg(('done - used %d %s.'):format(st.used, st.name)) return end
    pcall(vana.chat.run, '/item "' .. st.name .. '" <me>')
    st.used = st.used + 1
    st.next_at = L.t + math.max(1.0, tonumber(st.delay[1]) or 3.0)
end

function T.on_text(mode, m)
    if not st.running then return end
    local low = m:lower()
    if low:find('inventory is full', 1, true) or low:find('cannot carry', 1, true) or low:find('cannot use', 1, true)
        or low:find('unable to use', 1, true) or low:find('cannot obtain', 1, true) then
        stop('the game said: ' .. m)
    end
end

T.commands = { pouches = function (rest)
    rest = rest or ''
    if rest:lower() == 'stop' then if st.running then stop('you typed stop') else msg('nothing running.') end
    elseif rest == '' then
        local l = list()
        if #l == 0 then msg('no pouch-type items in your bag.') return end
        for _, it in ipairs(l) do msg(('%s x%d'):format(it.name, it.count)) end
    else start(rest) end
end }

function T.widgets(cfg, w, h)
    local C = function (hex) return L.rgba(hex) end
    if st.running then
        imgui.TextColored(C(P.warn), ('Opening %s: used %d of %d'):format(st.name, st.used, st.start))
        imgui.SameLine(0, S(12))
        if imgui.Button('Stop##ocp_stop') then stop('you pressed Stop') end
    else
        imgui.TextColored(C(P.dim), 'Opens a whole stack, one after another. Stops on a zone, rest, fight or a full bag.')
    end
    imgui.Spacing()
    imgui.PushItemWidth(S(140))
    imgui.SliderFloat('Seconds between uses##ocp_delay', st.delay, 1.0, 10.0, '%.1f')
    imgui.PopItemWidth()
    imgui.SameLine(0, S(16))
    imgui.Checkbox('Show every item##ocp_all', st.show_all)
    imgui.Separator()
    local l = list()
    if #l == 0 then imgui.TextColored(C(P.dim), st.show_all[1] and 'Your bag is empty.' or 'No pouch-type items in your bag.') end
    for i, e in ipairs(l) do
        if imgui.SmallButton('Open all##ocp_o' .. i) and not st.running then start(e.name, e.id) end
        imgui.SameLine()
        imgui.Text(('%s  x%d'):format(e.name, e.count))
    end
end

return T
