-------------------------------------------------------------------------------
-- Omni Core tool: Happy Pops (HNMs > Happy Pops) - omni's own omni_pops.lua, unchanged, run through oc_ashim
--   HNM / NM pop timers: type in a ToD and every window is worked out, with warnings (2 min, 1 min, 30 s, 10 s, OPEN,
--   closed) and forced pops (the public version starts nothing by itself); ToDs shared with omni (config\addons\omni\pops.txt, tods\) and each
--   warning posted once whichever of your characters / addons sees it first (omni's lock files).
--   /oc pops [add <hnm> [time] | kill <hnm> | del <hnm> | list [party] | history <hnm> ...] - omni's /pops words.
-------------------------------------------------------------------------------

local A = require('oc_ashim')

local T = { id = 'pops', name = 'Happy Pops', icon = 'hourglass', widgets = true }
local W, mod, ev, err = nil, nil, nil, nil
function T.attach(w) W = w end

function T.seed()
    local note = function (t) if W then W.note(t) end end
    mod, ev, err = A.load((addon and addon.path or '.'):gsub('[\\/]+$', '') .. '\\omni_pops.lua', note)
    if mod and type(mod) == 'table' then
        mod.open_panel = function () if W then W.open = true W.goto_tool(T.cfg or {}, T) end end
        A.fire(ev, 'load', {})
    end
end

function T.widgets(cfg, w, h)
    if not mod then vana.imgui.TextColored({ 1, 0.5, 0.5, 1 }, 'Happy Pops did not load: ' .. tostring(err)) return end
    mod.render()
end
function T.tick(cfg)
    T.cfg = cfg
    if ev then A.fire(ev, 'd3d_present', {}) end
end
function T.on_text(mode, msg, raw)
    if ev then return A.fire(ev, 'text_in', { mode = mode, message = raw or msg, injected = false }) end
end
T.commands = { pops = function (rest) if ev then A.fire(ev, 'command', { command = '/pops ' .. (rest or ''), blocked = false }) end end }

return T
