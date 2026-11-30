-------------------------------------------------------------------------------
-- Omni Core: the party list - one layout per theme (the nine designs on the party-bar styles canvas)
--   ff7 classic window, atb strips, crystal glass, neon boxes, portrait cards, minimal lines, 16-bit box,
--   sci-fi segments, royal gold. HP, MP and TP only. Bars are animated: values glide, damage leaves a fading
--   "ghost" chunk, a light sweeps along each bar, TP glows from 1000, low HP pulses.
--   The rows are handed to oc_buffs so the buffs sit to the left of each member.
-------------------------------------------------------------------------------

local L = require('oc_look')
local imgui = vana.imgui
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local Y = {}
local st = { rows = {}, rect = nil, drag = nil, pos = nil, anim = {} }
Y.st = st

local ROLE = { PLD = 'tank', NIN = 'tank', RUN = 'tank', WHM = 'heal', SCH = 'heal', BRD = 'sup', COR = 'sup', GEO = 'sup', RDM = 'sup' }
local ROLE_ICON = { tank = 'shield', heal = 'plus', sup = 'music', dps = 'crosshairs' }

-- the job pictures: FFXI's job icons from the HXUI addon already on this PC (its assets\jobs\FFXI), read once each
local ffi = require('ffi')
local OC_RELEASE_T = require('ffi').typeof('unsigned long (__stdcall *)(void*)')   -- (made once: see oc_chat)
pcall(ffi.cdef, 'long __stdcall D3DXCreateTextureFromFileInMemory(void* device, const void* data, uint32_t size, void** texture);')
local jobtex = { tex = {}, holders = {}, failed = {} }
local function job_icon(job)
    if job == nil then return nil end
    local t = jobtex.tex[job]
    if t ~= nil then return t end
    local f = jobtex.failed[job]
    if f and L.t - f < 5 then return nil end
    jobtex.failed[job] = L.t
    pcall(function ()
        local dev = vana.ashita.object('device')
        if dev == nil then return end
        local base = (addon and addon.path or '') .. '\\..\\..\\ashita\\hxui\\assets\\jobs\\'
        local f = io.open(base .. (Y.icon_set or 'FFXI') .. '\\' .. job:lower() .. '.png', 'rb')
        if not f then -- (no HXUI on this PC: the job pictures that come with Omni Core)
            local okA, A = pcall(require, 'oc_ashim')
            if okA and A.omni_dir then f = io.open(A.omni_dir() .. 'assets\\jobs\\' .. job:lower() .. '.png', 'rb') end
        end
        if not f then return end
        local bytes = f:read('*a')
        f:close()
        if not bytes or #bytes == 0 then return end
        local holder = ffi.new('void*[1]')
        if ffi.C.D3DXCreateTextureFromFileInMemory(ffi.cast('void*', dev), bytes, #bytes, holder) == 0 and holder[0] ~= nil then
            jobtex.holders[job], jobtex.tex[job], jobtex.failed[job] = holder, holder[0], nil
        end
    end)
    return jobtex.tex[job]
end
Y.job_icon = job_icon

-- any picture file made into a texture once (Dynamis' place pictures...), kept with the job pictures
function Y.file_tex(path)
    local key = 'file:' .. path
    local t = jobtex.tex[key]
    if t ~= nil then return t end
    local f0 = jobtex.failed[key]
    if f0 and L.t - f0 < 10 then return nil end
    jobtex.failed[key] = L.t
    pcall(function ()
        local dev = vana.ashita.object('device')
        if dev == nil then return end
        local f = io.open(path, 'rb')
        if not f then return end
        local bytes = f:read('*a')
        f:close()
        if not bytes or #bytes == 0 then return end
        local holder = ffi.new('void*[1]')
        if ffi.C.D3DXCreateTextureFromFileInMemory(ffi.cast('void*', dev), bytes, #bytes, holder) == 0 and holder[0] ~= nil then
            jobtex.holders[key], jobtex.tex[key], jobtex.failed[key] = holder, holder[0], nil
        end
    end)
    return jobtex.tex[key]
end

function Y.release()
    for _, holder in pairs(jobtex.holders) do
        if holder[0] ~= nil then
            pcall(function ()
                local vtable = ffi.cast('void***', holder[0])[0]
                ffi.cast(OC_RELEASE_T, vtable[2])(holder[0])
            end)
            holder[0] = nil
        end
    end
    jobtex.tex, jobtex.holders, jobtex.failed = {}, {}, {}
end

local function job_of(m)
    local id = m.main_job or m.job or m.mjob
    local lv = m.main_job_level or m.job_level or m.level
    local j = type(id) == 'number' and L.JOBS[id] or (type(id) == 'string' and id or nil)
    return j, lv
end

-------------------------------------------------------------------------------
-- Animation: each member's shown values glide to the real ones; a drop leaves a ghost that drains after a moment
-------------------------------------------------------------------------------

local function animate(key, hpf, mpf, tp)
    local a = st.anim[key]
    if a == nil then
        a = { hp = hpf, mp = mpf, tp = tp, ghost = hpf, ghost_t = 0, born = L.t }
        st.anim[key] = a
    end
    local k = math.min(1, L.dt * 7)
    if hpf < a.ghost - 0.001 and hpf < a.hp - 0.001 then a.ghost_t = L.t + 0.45 end -- (damage: the ghost waits, then drains)
    a.hp = a.hp + (hpf - a.hp) * k
    a.mp = a.mp + (mpf - a.mp) * k
    a.tp = a.tp + (tp - a.tp) * math.min(1, L.dt * 9)
    if hpf >= a.ghost then a.ghost = hpf
    elseif L.t > a.ghost_t then a.ghost = a.ghost + (hpf - a.ghost) * math.min(1, L.dt * 3) end
    a.seen = L.t
    return a
end

-- a bar: track, ghost, fill (gradient), a light sweeping along it, a bright tip; `pulse` = a glow that breathes
local function bar(dl, x, y, w, h, f, c1, c2, opt)
    opt = opt or {}
    local r = opt.square and 0 or h / 2
    f = math.max(0, math.min(1, f or 0))
    if not opt.notrack then dl:AddRectFilled({ x, y }, { x + w, y + h }, u32(opt.track or P.well, 0.95), r) end
    if opt.tp then dl:AddRect({ x - 1, y - 1 }, { x + w + 1, y + h + 1 }, u32(c1, 0.45), r + 1, 240, 1) end -- (TP: edged, seen even when empty)
    if opt.ghost and opt.ghost > f + 0.002 then
        dl:AddRectFilled({ x + w * f, y }, { x + w * math.min(1, opt.ghost), y + h }, u32('#FFFFFF', 0.55), r)
    end
    if f <= 0 then return end
    local fw = w * f
    if opt.pulse then
        local g = 0.25 + 0.2 * math.sin(L.t * 4)
        dl:AddRectFilled({ x - S(2), y - S(2) }, { x + fw + S(2), y + h + S(2) }, u32(c2, g), r + S(2))
    end
    if opt.glow then dl:AddRectFilled({ x - 1, y - 1 }, { x + fw + 1, y + h + 1 }, u32(c1, 0.3), r + 1) end
    dl:AddRectFilledMultiColor({ x, y }, { x + fw, y + h }, u32(c1, 1), u32(c2, 1), u32(c2, 1), u32(c1, 1))
    -- the sweep: a soft light running left to right over the filled part
    local sw = math.max(S(10), fw * 0.18)
    local p = ((L.t * 0.5 + (opt.phase or 0)) % 1.6) - 0.3
    local sx = x + p * fw
    local x0, x1 = math.max(x, sx - sw), math.min(x + fw, sx + sw)
    if x1 > x0 then
        dl:AddRectFilledMultiColor({ x0, y }, { sx, y + h }, u32('#FFFFFF', 0), u32('#FFFFFF', 0.28), u32('#FFFFFF', 0.28), u32('#FFFFFF', 0))
        if x1 > sx then dl:AddRectFilledMultiColor({ sx, y }, { x1, y + h }, u32('#FFFFFF', 0.28), u32('#FFFFFF', 0), u32('#FFFFFF', 0), u32('#FFFFFF', 0.28)) end
    end
    if h >= S(4) then dl:AddRectFilled({ x, y }, { x + fw, y + math.max(1, h * 0.35) }, u32('#FFFFFF', 0.12), r) end
    dl:AddRectFilled({ x + fw - math.max(1, S(1.5)), y }, { x + fw, y + h }, u32('#FFFFFF', 0.65))
end

-- segments (ATB, 16-bit, sci-fi): `n` cells filled to `f`; skew > 0 slants them
local function segments(dl, x, y, w, h, n, f, c1, c2, gap, skew, opt)
    opt = opt or {}
    gap = gap or S(2)
    local cw = (w - gap * (n - 1)) / n
    for i = 0, n - 1 do
        local cx = x + i * (cw + gap)
        local fill = math.max(0, math.min(1, f * n - i))
        local sk = skew or 0
        dl:AddQuadFilled({ cx + sk, y }, { cx + cw + sk, y }, { cx + cw, y + h }, { cx, y + h }, u32(opt.track or P.well, 0.9))
        if fill > 0 then
            local fx = cx + cw * fill
            local col = L.mix(c1, c2, (i + fill) / n)
            dl:AddQuadFilled({ cx + sk, y }, { fx + sk, y }, { fx, y + h }, { cx, y + h }, u32(col, 1))
            if opt.glow and fill >= 1 then
                local g = 0.25 + 0.2 * math.sin(L.t * 4 + i)
                dl:AddQuad({ cx + sk, y }, { cx + cw + sk, y }, { cx + cw, y + h }, { cx, y + h }, u32(c2, g), S(1.5))
            end
        end
    end
end

-- the job's picture (FFXI's icon), or its role icon + letters
local function emblem(dl, cx, cy, r, job, role, ring, fill, shape)
    shape = shape or 'circle'
    if shape == 'circle' then
        dl:AddCircleFilled({ cx, cy }, r, u32(fill or P.glass2, 1), 28)
        if ring then dl:AddCircle({ cx, cy }, r, u32(ring, 1), 28, S(1.5)) end
    elseif shape == 'square' then
        dl:AddRectFilled({ cx - r, cy - r }, { cx + r, cy + r }, u32(fill or P.glass2, 1), S(5))
        if ring then dl:AddRect({ cx - r, cy - r }, { cx + r, cy + r }, u32(ring, 0.9), S(5), 240, 1) end
    elseif shape == 'diamond' then
        dl:AddQuadFilled({ cx, cy - r }, { cx + r, cy }, { cx, cy + r }, { cx - r, cy }, u32(fill or P.glass2, 1))
        if ring then dl:AddQuad({ cx, cy - r }, { cx + r, cy }, { cx, cy + r }, { cx - r, cy }, u32(ring, 1), S(1.2)) end
    end
    local jt = job_icon(job)
    if jt then
        local q = r * (shape == 'diamond' and 0.62 or 0.78)
        dl:AddImage(jt, { cx - q, cy - q }, { cx + q, cy + q }, { 0, 0 }, { 1, 1 }, u32('#FFFFFF', 1))
    else
        L.icon(dl, cx, cy - r * 0.18, ROLE_ICON[role or 'dps'], P.accent, math.max(8, math.floor(r * 0.6 / L.scale)))
        L.text_center(dl, cx - r, cy + r * 0.45, r * 2, job or '?', P.text, F.semi, math.max(7, math.floor(r * 0.42 / L.scale)))
    end
end

local function short(name, font, size, room)
    if L.measure(name, font, size) <= room then return name end
    while #name > 3 and L.measure(name .. '.', font, size) > room do name = name:sub(1, -2) end
    return name .. '.'
end

local function rtext(dl, right, cy, str, col, font, size, a)
    L.text_mid(dl, right - L.measure(str, font, size), cy, str, col, font, size, a)
end

-- HP and MP as numbers, right-aligned at `right`: HP white (red when low), MP blue, bold, with a dark edge so they
-- read on anything. Returns where they start (the name stops before it). measure_only: just that width.
local function hpmp(dl, right, cy, m, size, measure_only)
    local hp, mp = tostring(m.hp or 0), tostring(m.mp or 0)
    local hw, mw = L.measure(hp, F.semi, size), L.measure(mp, F.semi, size)
    local hx = right - mw - S(10) - hw
    if measure_only then return hx end
    local function put(x, str, col, sz)
        L.text_mid(dl, x + S(1), cy + S(1), str, '#000000', F.semi, sz, 0.75)
        L.text_mid(dl, x, cy, str, col, F.semi, sz)
    end
    put(right - mw, mp, P.mp2, size)
    put(hx, hp, m.low and '#FF6A6A' or '#FFFFFF', size)
    return hx
end

-------------------------------------------------------------------------------
-- The nine layouts: each { w = width, rh = row height, gap, panel = 'box'|nil, pad, draw = fn(dl, x, y, w, rh, m) }
-- m: name, job, lv, hp, mp, tp, hpf, mpf, a (the member's animation), me, targeted, low, phase
-------------------------------------------------------------------------------

local function hpcols(m)
    if m.hpf < 0.25 then return '#FF2A3A', '#FF7A5A' end
    return P.hp1, P.hp2
end

-- 0.19.28: a member's lot on the treasure pool, shown where the TP number was (TP stays as its bar): the number (gold
-- and bright when it's the highest), P for passed; nil when they haven't lotted
local function lotcell(m)
    local lt = m.lot
    if not lt then return nil end
    if lt.best then return tostring(lt.best), lt.top and P.gold2 or L.mix(P.gold, P.dim, 0.45) end
    return 'P', P.dim
end
local function tptext(m) return m.tp .. '', m.tp >= 1000 and P.tp2 or L.mix(P.tp1, P.text2, 0.3) end
-- 1.2.27 (the author: "all the themes have 3 bars and a solid TP counter so its easy to see"): the TP number, bold, with a
-- dark edge, gold once it's 1000+; x is its left edge, or its right edge when align == 'right'. Returns its width.
local function tpnum(dl, x, cy, m, size, align, label)
    local str = (label and 'TP ' or '') .. m.tp
    local tw = L.measure(str, F.semi, size)
    local tx = (align == 'right') and (x - tw) or (align == 'center' and (x - tw / 2) or x)
    local col = m.tp >= 1000 and P.gold2 or '#FFFFFF'
    for _, d in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 }, { 1, 1 } }) do
        L.text_mid(dl, tx + d[1], cy + d[2], str, '#000000', F.semi, size, 0.85)
    end
    L.text_mid(dl, tx, cy, str, col, F.semi, size)
    return tw
end

local LAYOUT = {}

LAYOUT.ff7 = { lot_spot = true, w = 250, rh = 22, gap = 4, panel = 'ff7', pad = 10, draw = function (dl, x, y, w, rh, m)
    local nameW = S(80)
    L.text_mid(dl, x + 1, y + rh / 2 + 1, short(m.name, F.semi, 13, nameW), '#000000', F.semi, 13, 0.8)
    L.text_mid(dl, x, y + rh / 2, short(m.name, F.semi, 13, nameW), m.me and P.gold2 or P.text, F.semi, 13)
    local c1x = x + nameW + S(6)
    local cw = (w - nameW - S(14)) / 2
    L.text_mid(dl, c1x, y + S(6), 'HP', P.accent, F.semi, 10)
    hpmp(dl, c1x + cw, y + S(6), m, 13)
    bar(dl, c1x, y + S(13), cw, S(4), m.a.hp, P.hp1, P.hp2, { square = true, ghost = m.a.ghost, phase = m.phase })
    local c2x = c1x + cw + S(8)
    local ls, lc = lotcell(m)
    L.text_mid(dl, c2x, y + S(6), ls and 'LOT' or 'LIMIT', ls and P.gold or P.tp2, F.semi, 10)
    tpnum(dl, c2x + cw, y + S(6), m, 13, 'right')
    bar(dl, c2x, y + S(13), cw, S(4), math.min(1, m.a.tp / 1000), P.tp1, P.tp2, { square = true, pulse = m.tp >= 1000, phase = m.phase, tp = true })
    bar(dl, c1x, y + S(18), cw, S(2), m.a.mp, P.mp1, P.mp2, { square = true, notrack = true })
end }

LAYOUT.atb = { w = 222, rh = 30, gap = 4, draw = function (dl, x, y, w, rh, m)
    local sl = S(10)
    dl:AddQuadFilled({ x, y }, { x + w, y }, { x + w - sl, y + rh }, { x, y + rh }, u32(P.glass, 0.9))
    dl:AddRectFilled({ x, y }, { x + S(4), y + rh }, u32(m.targeted and P.gold or P.accent, 1))
    local nx = x + S(10)
    local segw = S(56)
    local right = x + w - sl - segw - S(14)
    local hx = hpmp(dl, right, y + S(9), m, 15)
    L.text_mid(dl, nx, y + S(9), short(m.name, F.semi, 13, hx - nx - S(6)), m.me and P.gold2 or P.text, F.semi, 13)
    local c1, c2 = hpcols(m)
    bar(dl, nx, y + S(19), right - nx, S(5), m.a.hp, c1, c2, { square = true, ghost = m.a.ghost, phase = m.phase })
    bar(dl, nx, y + S(25), right - nx, S(2), m.a.mp, P.mp1, P.mp2, { square = true, notrack = true })
    local sx = right + S(10)
    L.text_mid(dl, sx, y + S(8), 'TP', P.tp1, F.semi, 9)
    tpnum(dl, sx + segw, y + S(8), m, 12, 'right')
    segments(dl, sx, y + S(16), segw, S(7), 3, math.min(1, m.a.tp / 3000), P.tp1, P.tp2, S(3), 0, { glow = true })
end }

LAYOUT.crystal = { lot_spot = true, w = 222, rh = 38, gap = 6, panel = 'glass', pad = 10, draw = function (dl, x, y, w, rh, m)
    emblem(dl, x + S(16), y + rh / 2, S(15), m.job, m.role, m.targeted and P.accent or P.edge, P.glass2, 'square')
    local nx = x + S(38)
    local right = x + w - S(42)
    local hx = hpmp(dl, right, y + S(8), m, 14)
    L.text_mid(dl, nx, y + S(8), short(m.name, F.semi, 13, hx - nx - S(6)), m.me and P.gold2 or P.text, F.semi, 13)
    bar(dl, nx, y + S(17), right - nx, S(6), m.a.hp, P.hp1, P.hp2, { ghost = m.a.ghost, phase = m.phase })
    bar(dl, nx, y + S(25), right - nx, S(3), m.a.mp, P.mp1, P.mp2, {})
    bar(dl, nx, y + S(30), right - nx, S(4), math.min(1, m.a.tp / 1000), P.tp1, P.tp2, { pulse = m.tp >= 1000, tp = true })
    local ls, lc = lotcell(m)
    if ls then
        L.text_center(dl, right + S(4), y + S(9), S(38), 'LOT', P.gold, F.text, 9)
        L.text_center(dl, right + S(4), y + S(22), S(38), ls, lc, F.semi, 14)
    else
        L.text_center(dl, right + S(4), y + S(9), S(38), 'TP', P.dim, F.text, 9)
        tpnum(dl, right + S(4) + S(19), y + S(22), m, 14, 'center')
    end
end }

LAYOUT.neon = { lot_spot = true, w = 236, rh = 40, gap = 7, draw = function (dl, x, y, w, rh, m)
    local g = 0.25 + 0.15 * math.sin(L.t * 2 + m.phase * 6)
    for i = 3, 1, -1 do dl:AddRect({ x - S(i), y - S(i) }, { x + w + S(i), y + rh + S(i) }, u32(P.accent, g * 0.25 / i), S(8 + i), 240, S(2)) end
    dl:AddRectFilled({ x, y }, { x + w, y + rh }, u32(P.glass, 0.8), S(8))
    dl:AddRect({ x, y }, { x + w, y + rh }, u32(m.targeted and P.gold or P.accent, 0.55), S(8), 240, 1)
    local nx, right = x + S(10), x + w - S(10)
    -- (0.19.29: the HP number placed after the "HP" label's real width - with the alliance's smaller cards the label is
    -- drawn larger than asked (the smallest text size) and the number sat on top of it)
    local hx = nx + S(78)
    L.text_mid(dl, nx, y + S(11), short(m.name, F.semi, 12, hx - nx - S(6)), P.accent2, F.semi, 12)
    L.text_mid(dl, hx, y + S(11), 'HP', P.accent, F.text, 9)
    local hnx = hx + L.measure('HP', F.text, 9) + S(4)
    L.text_mid(dl, hnx + 1, y + S(11) + 1, m.hp .. '', P.accent, F.semi, 16, 0.5)
    L.text_mid(dl, hnx, y + S(11), m.hp .. '', '#FFFFFF', F.semi, 16)
    tpnum(dl, right, y + S(11), m, 14, 'right')
    rtext(dl, right - S(46), y + S(11), m.mp .. '', P.mp2, F.semi, 15)
    bar(dl, nx, y + S(22), right - nx, S(6), m.a.hp, P.hp1, P.hp2, { glow = true, ghost = m.a.ghost, phase = m.phase })
    local mw = (right - nx) * 0.64
    bar(dl, nx, y + S(31), mw, S(3), m.a.mp, P.mp1, P.mp2, { glow = true })
    bar(dl, nx + mw + S(5), y + S(31), right - nx - mw - S(5), S(3), math.min(1, m.a.tp / 1000), P.tp1, P.tp2, { glow = true, pulse = m.tp >= 1000, tp = true })
end }

LAYOUT.portrait = { lot_spot = true, w = 212, rh = 46, gap = 4, draw = function (dl, x, y, w, rh, m)
    local er = rh / 2
    dl:AddRectFilledMultiColor({ x + er, y }, { x + w, y + rh }, u32(P.glass, 0.95), u32(P.glass, 0.72), u32(P.glass, 0.72), u32(P.glass, 0.95))
    dl:AddCircleFilled({ x + er, y + er }, er, u32(P.glass, 0.95), 32)
    if m.targeted then
        dl:AddRect({ x + er, y }, { x + w, y + rh }, u32(P.accent, 0.9), S(6), 240, S(1.5))
    end
    emblem(dl, x + er, y + er, er - S(4), m.job, m.role, m.me and P.gold or P.edge, P.glass2, 'circle')
    -- (1.1.3: each number inside its own bar - HP in the HP bar, MP and TP in theirs - so it's plain which is which;
    -- the name has the top line to itself, with the lot at its right end when there is one)
    local tx, right = x + rh + S(4), x + w - S(8)
    local ls, lc = lotcell(m)
    local nameroom = right - tx
    if ls then
        local lw = L.measure(ls, F.semi, 12)
        L.text_mid(dl, right - lw, y + S(8), ls, lc, F.semi, 12)
        L.text_mid(dl, right - lw - S(4) - L.measure('LOT', F.text, 9), y + S(8), 'LOT', P.gold, F.text, 9)
        nameroom = nameroom - lw - S(30)
    end
    L.text_mid(dl, tx, y + S(8), short(m.name, F.semi, 12, nameroom), m.me and P.gold2 or P.text, F.semi, 12)
    -- (1.1.5: each number in front of its bar, on the left; TP before MP on the second line)
    local function num(nx_, nw_, cy_, txt, col)
        local tw_ = L.measure(txt, F.semi, 11)
        L.text_mid(dl, nx_ + nw_ - tw_, cy_, txt, col, F.semi, 11)
    end
    local nw = S(30)
    local c1, c2 = hpcols(m)
    num(tx, nw, y + S(20), m.hp .. '', m.low and '#FF6A6A' or '#FFFFFF')
    bar(dl, tx + nw + S(4), y + S(16), right - tx - nw - S(4), S(8), m.a.hp, c1, c2, { ghost = m.a.ghost, phase = m.phase })
    -- (1.2.18: two bars only - HP and MP; TP is just its number, "TP 1250", gold from 1000)
    local tnw = S(30)
    num(tx, nw, y + S(32), m.mp .. '', P.mp2)
    -- (1.2.27: three bars again - HP, MP, TP - and the TP number solid at the right)
    local tpw = L.measure('TP ' .. m.tp, F.semi, 12)
    local tpx = right - tpw
    tpnum(dl, right, y + S(36), m, 12, 'right', true)
    bar(dl, tx + nw + S(4), y + S(29), tpx - S(8) - (tx + nw + S(4)), S(5), m.a.mp, P.mp1, P.mp2, {})
    bar(dl, tx + nw + S(4), y + S(37), tpx - S(8) - (tx + nw + S(4)), S(4), math.min(1, m.a.tp / 1000), P.tp1, P.tp2, { pulse = m.tp >= 1000, tp = true })
end }

-- text with a dark outline all round (easy to read over bright ground)
local function otext(dl, x, cy, str, col, font, size)
    local o = S(1)
    for _, d in ipairs({ { -o, 0 }, { o, 0 }, { 0, -o }, { 0, o }, { o, o } }) do
        L.text_mid(dl, x + d[1], cy + d[2], str, '#000000', font, size, 0.85)
    end
    L.text_mid(dl, x, cy, str, col, font, size)
end

LAYOUT.minimal = { w = 190, rh = 28, gap = 6, draw = function (dl, x, y, w, rh, m)
    local hx = hpmp(dl, x + w, y + S(8), m, 16, true)
    local tpw_ = L.measure(m.tp .. '', F.semi, 14)
    hx = hx - tpw_ - S(10)
    tpnum(dl, hx + tpw_, y + S(8), m, 14, 'right')
    local name = short(m.name, F.semi, 14, hx - x - S(40))
    otext(dl, x, y + S(8), name, m.me and P.gold2 or P.text, F.semi, 14)
    if m.job then otext(dl, x + L.measure(name, F.semi, 14) + S(6), y + S(9), m.job, P.text2, F.semi, 11) end
    hpmp(dl, x + w, y + S(8), m, 16)
    -- bars with a dark edge so they show on any ground
    dl:AddRectFilled({ x - 1, y + S(17) - 1 }, { x + w + 1, y + S(25) + 1 }, u32('#000000', 0.55), S(2))
    bar(dl, x, y + S(17), w, S(4), m.a.hp, P.hp1, P.hp2, { square = true, ghost = m.a.ghost, track = '#3A3F45', phase = m.phase })
    local mw = w * 0.64
    bar(dl, x, y + S(23), mw, S(2), m.a.mp, P.mp1, P.mp2, { square = true, track = '#3A3F45' })
    bar(dl, x + mw + S(3), y + S(23), w - mw - S(3), S(2), math.min(1, m.a.tp / 1000), P.tp1, P.tp2, { square = true, track = '#3A3F45', pulse = m.tp >= 1000, tp = true })
end }

LAYOUT.snes = { w = 196, rh = 25, gap = 4, panel = 'snes', pad = 10, draw = function (dl, x, y, w, rh, m)
    local function sh(tx, ty, str, col, size) L.text_mid(dl, tx + S(1.5), ty + S(1.5), str, '#000000', F.semi, size) L.text_mid(dl, tx, ty, str, col, F.semi, size) end
    -- name and HP on top, a thin HP bar under them; at the right the TP gauge: three blocks, each a thousand, filling up
    local bx = x + w - S(56)
    local hpx = hpmp(dl, bx - S(8), y + S(8), m, 14)
    sh(x, y + S(8), short(m.name, F.semi, 12, hpx - x - S(6)), m.me and P.gold2 or P.text, 12)
    bar(dl, x, y + S(16), bx - S(8) - x, S(3), m.a.hp, P.hp1, P.hp2, { square = true, ghost = m.a.ghost, track = '#000000', phase = m.phase })
    bar(dl, x, y + S(20), bx - S(8) - x, S(2), m.a.mp, P.mp1, P.mp2, { square = true, track = '#000000', phase = m.phase + 0.3 })
    dl:AddRect({ bx, y + S(4) }, { bx + S(56), y + rh - S(4) }, u32('#FFFFFF', 1), 0, 240, S(1.5))
    -- (1.2.18: each block is 1000 TP and only fills when it's whole - 1000 one, 2000 two, 3000 all three; the way to
    -- the next one shows faintly underneath)
    local full = math.min(3, math.floor(m.tp / 1000))
    local part = (full < 3) and ((m.tp % 1000) / 1000) or 0
    local bw_, gap_ = S(50), S(2)
    local cw_ = (bw_ - gap_ * 2) / 3
    segments(dl, bx + S(3), y + S(7), bw_, rh - S(14), 3, full / 3, P.tp1, P.tp2, gap_, 0, { track = '#000000', glow = true })
    if part > 0 then
        local px_ = bx + S(3) + full * (cw_ + gap_)
        dl:AddRectFilled({ px_, y + rh - S(7) - S(2) }, { px_ + cw_ * part, y + rh - S(7) }, u32(P.tp1, 0.55), 0)
    end
    tpnum(dl, bx + S(28), y + rh / 2, m, 12, 'center')
end }

LAYOUT.scifi = { lot_spot = true, w = 230, rh = 40, gap = 6, draw = function (dl, x, y, w, rh, m)
    emblem(dl, x + S(14), y + rh / 2, S(13), m.job, m.role, m.targeted and P.gold or P.accent, P.glass, 'diamond')
    local nx, right = x + S(34), x + w - S(4)
    local room = hpmp(dl, right, y + S(7), m, 14, true) - nx - S(6)
    local nm = short(m.name, F.semi, 11, math.min(S(110), room)) .. '  '
    L.text_mid(dl, nx, y + S(7), nm, P.text, F.semi, 11)
    if m.job and nx + L.measure(nm, F.semi, 11) + L.measure(m.job, F.semi, 10) < nx + room then L.text_mid(dl, nx + L.measure(nm, F.semi, 11), y + S(7), m.job, P.gold, F.semi, 10) end
    hpmp(dl, right, y + S(7), m, 14)
    local sk = S(5)
    local n = 14
    segments(dl, nx, y + S(15), right - nx - sk, S(8), n, m.a.hp, P.hp1, P.hp2, S(2), sk, { track = L.mix(P.glass2, P.accent, 0.12) })
    -- the scanning glint
    local gx = nx + ((L.t * 0.7 + m.phase) % 1.4 - 0.2) * (right - nx)
    if gx > nx and gx < right then dl:AddRectFilled({ gx, y + S(14) }, { gx + S(2), y + S(24) }, u32('#FFFFFF', 0.35)) end
    -- MP: a thin slanted line; TP: three slanted cells (1000 each) with the number beside them
    segments(dl, nx, y + S(26), right - nx - sk, S(3), 1, m.a.mp, P.mp1, P.mp2, 0, sk, { track = L.mix(P.glass2, P.mp1, 0.15) })
    local tps = m.tp .. ''
    local tw = L.measure(tps, F.semi, 12)
    segments(dl, nx, y + S(32), right - nx - sk - tw - S(8), S(5), 3, math.min(1, m.a.tp / 3000), P.tp1, P.tp2, S(3), sk,
        { track = L.mix(P.glass2, P.tp1, 0.15), glow = true })
    tpnum(dl, right, y + S(34), m, 12, 'right')
end }

LAYOUT.royal = { w = 226, rh = 40, gap = 6, panel = 'royal', pad = 10, draw = function (dl, x, y, w, rh, m)
    emblem(dl, x + S(15), y + rh / 2, S(14), m.job, m.role, P.gold, P.glass2, 'circle')
    local nx, right = x + S(36), x + w
    local tpw_ = L.measure(m.tp .. '', F.semi, 14)
    tpnum(dl, right, y + S(8), m, 14, 'right')
    local hx = hpmp(dl, right - tpw_ - S(10), y + S(8), m, 14)
    L.text_mid(dl, nx, y + S(8), short(m.name, F.semi, 13, hx - nx - S(6)), m.me and P.gold2 or P.text, F.semi, 13)
    dl:AddRect({ nx, y + S(16) }, { right, y + S(24) }, u32(P.edge, 1), 0, 240, 1)
    bar(dl, nx + S(1), y + S(17), right - nx - S(2), S(6), m.a.hp, P.hp1, P.hp2, { square = true, ghost = m.a.ghost, phase = m.phase })
    bar(dl, nx, y + S(27), right - nx, S(3), m.a.mp, P.mp1, P.mp2, { square = true })
    bar(dl, nx, y + S(33), right - nx, S(3), math.min(1, m.a.tp / 1000), P.tp1, P.tp2, { square = true, pulse = m.tp >= 1000, tp = true })
end }

-- the panel behind the whole list, for the layouts that have one
local function panel(dl, kind, x, y, w, h)
    if kind == 'ff7' then
        dl:AddRectFilledMultiColor({ x, y }, { x + w, y + h }, u32(P.glass2, 0.97), u32(P.glass2, 0.97), u32(P.well, 0.97), u32(P.well, 0.97))
        dl:AddRect({ x - S(2), y - S(2) }, { x + w + S(2), y + h + S(2) }, u32('#2B2F45', 1), S(7), 240, S(2))
        dl:AddRect({ x, y }, { x + w, y + h }, u32(P.edge, 1), S(6), 240, S(2))
    elseif kind == 'snes' then
        dl:AddRectFilledMultiColor({ x, y }, { x + w, y + h }, u32(P.glass2, 1), u32(P.glass2, 1), u32(P.glass, 1), u32(P.glass, 1))
        dl:AddRect({ x, y }, { x + w, y + h }, u32(P.edge, 1), S(3), 240, S(2))
        dl:AddRect({ x + S(4), y + S(4) }, { x + w - S(4), y + h - S(4) }, u32(P.edge, 1), S(2), 240, S(1.5))
    elseif kind == 'royal' then
        dl:AddRectFilledMultiColor({ x, y }, { x + w, y + h }, u32(P.glass2, 0.97), u32(P.glass2, 0.97), u32(P.well, 0.97), u32(P.well, 0.97))
        dl:AddRect({ x, y }, { x + w, y + h }, u32(P.edge, 1), S(5), 240, 1)
        dl:AddRectFilled({ x + S(6), y }, { x + w - S(6), y + 1 }, u32(P.accent, 0.8))
    else -- glass
        dl:AddRectFilled({ x, y }, { x + w, y + h }, u32(P.glass, 0.88), S(10))
        dl:AddRect({ x, y }, { x + w, y + h }, u32(P.line, 1), S(10), 240, 1)
        local mid = x + w / 2
        dl:AddRectFilledMultiColor({ x + S(10), y }, { mid, y + 1 }, u32(P.accent, 0), u32(P.accent, 0.8), u32(P.accent, 0.8), u32(P.accent, 0))
        dl:AddRectFilledMultiColor({ mid, y }, { x + w - S(10), y + 1 }, u32(P.accent, 0.8), u32(P.accent2, 0), u32(P.accent2, 0), u32(P.accent, 0.8))
    end
end

-- one member's row, drawn at the current L.scale
local function draw_row(dl, Lo, x, top, cw, ch, m, me, i, tidx)
    local job, lv = job_of(m)
    local hpf, mpf = (m.hpp or 0) / 100, (m.mpp or 0) / 100
    local a = animate(m.id or m.name, hpf, mpf, m.tp or 0)
    local born = math.min(1, (L.t - a.born) * 4)
    local rx = x + (1 - born) * S(30)
    local mm = {
        name = m.name, job = job, lv = lv, role = (job and ROLE[job]) or 'dps',
        hp = m.hp or 0, mp = m.mp or 0, tp = m.tp or 0, hpf = hpf, mpf = mpf, a = a,
        me = me, targeted = tidx and m.id and tidx == m.id, low = hpf < 0.25, phase = i * 0.17,
    }
    local lt = nil
    if Y.lots and Y.cfg and Y.cfg.party_lots == true then   -- (1.2.27: off unless asked for - the author: "get rid of LOT")
        local okl, r = pcall(Y.lots.for_member, m.name)
        if okl then lt = r end
    end
    mm.lot = lt
    if mm.low and hpf > 0 then
        dl:AddRectFilled({ rx - S(3), top - S(2) }, { rx + cw + S(3), top + ch + S(2) }, u32('#FF2A3A', 0.10 + 0.08 * math.sin(L.t * 6)), S(6))
    end
    Lo.draw(dl, rx, top, cw, ch, mm)
    -- 1.2.18: who leads the party (a crown) and whose level the party is synced to (SYNC), over the card's top-left
    -- corner. From the game's party flags (0x04 party leader, 0x08 alliance leader, 0x100 level sync) and the
    -- party's leader ids.
    pcall(function ()
        local bit = bit or require('bit')
        local fl = tonumber(m.flags) or 0
        local leader = bit.band(fl, 0x04) ~= 0
        local ally = bit.band(fl, 0x08) ~= 0
        local sync = bit.band(fl, 0x100) ~= 0
        if not leader and m.id then
            local pa = Y.party_now
            if pa and pa.party_leaders then for _, lid in pairs(pa.party_leaders) do if lid == m.id then leader = true end end end
            if pa and pa.leader == m.id then ally = true end
        end
        if not (leader or ally or sync) then return end
        -- (1.2.20: neater - the crown sits on top of the job emblem, centred, with a soft shadow and no disc behind
        -- it; on styles with no emblem it sits over the start of the name. SYNC is a small tag beside it.)
        local EMB = { crystal = 16, portrait = ch / 2, scifi = 14, royal = 15 }
        local cxo = EMB[Y.style_now or ''] or S(10)
        if EMB[Y.style_now or ''] and Y.style_now ~= 'portrait' then cxo = S(cxo) end
        local cx = rx + cxo
        local cy = top + S(1)
        local mx, my = imgui.GetMousePos()
        if leader or ally then
            local col = ally and '#FFE58A' or P.gold
            L.icon(dl, cx + S(1), cy + S(1), 'crown', '#000000', 11, 0.7)
            L.icon(dl, cx, cy, 'crown', col, 11)
            if mx >= cx - S(7) and mx <= cx + S(7) and my >= cy - S(7) and my <= cy + S(6) then
                L.tooltip(m.name .. ': ' .. (ally and 'alliance leader' or 'party leader'))
            end
        end
        if sync then
            local t = 'SYNC'
            local tw = L.measure(t, F.semi, 8) + S(6)
            local bx = (leader or ally) and (cx + S(9)) or (cx - tw / 2)
            local by = cy - S(6)
            dl:AddRectFilled({ bx, by }, { bx + tw, by + S(11) }, u32('#4A3390', 0.92), S(3))
            L.text_mid(dl, bx + S(3), by + S(5.5), t, '#E6DBFF', F.semi, 8)
            if mx >= bx and mx <= bx + tw and my >= by and my <= by + S(11) then
                L.tooltip(m.name .. ': the party is level synced to them' .. ((m.main_job_level and (' (level ' .. m.main_job_level .. ')')) or ''))
            end
        end
    end)
    -- 0.19.27: their lot on what's in the treasure pool - a badge over the card's bottom-left corner (gold: the
    -- highest; P: passed); hover for every item
    do
        if lt and Lo.lot_spot then
            -- (the lot sits where the TP number was: hover the card's right end for every item)
            local mx, my = imgui.GetMousePos()
            if mx >= rx + cw * 0.7 and mx <= rx + cw and my >= top and my <= top + ch then
                L.tooltip(m.name .. "'s lots\n" .. table.concat(lt.lines, '\n'))
            end
        elseif lt then
            local txt = lt.best and tostring(lt.best) or 'P'
            local fs = 11
            local tw = L.measure(txt, F.semi, fs)
            local bw, bh = tw + S(10), S(14)
            local bx, by = rx + S(1), top + ch - bh - S(1)
            local fill = lt.best and (lt.top and P.gold or L.mix(P.glass2, P.gold, 0.35)) or P.glass2
            dl:AddRectFilled({ bx, by }, { bx + bw, by + bh }, u32(fill, 0.95), S(7))
            dl:AddRect({ bx, by }, { bx + bw, by + bh }, u32(lt.best and P.gold2 or P.dim, 0.9), S(7), 0, S(1))
            L.text_center(dl, bx, by + bh / 2, bw, txt, (lt.best and lt.top) and P.ink or P.text, F.semi, fs)
            local mx, my = imgui.GetMousePos()
            if mx >= bx and mx <= bx + bw and my >= by and my <= by + bh then
                L.tooltip(m.name .. "'s lots\n" .. table.concat(lt.lines, '\n'))
            end
        end
    end
end

-- Your party, and the alliance's other two parties above it in the same design (smaller), the game's alliance
-- lists hidden. Rows sit closer together than the designs' own gaps, so a full alliance stays tidy.
function Y.draw(cfg)
    Y.cfg = cfg
    st.rows = {}
    if cfg.party_list == false then return false end
    local okp, party = pcall(vana.game.party)
    Y.party_now = okp and party or nil -- (1.2.18: for the leader / sync markers)
    if not okp or not party or not party.members then return false end
    local function group(from, to)
        local g = {}
        for i = from, to do
            local m = party.members[i]
            if m and m.active and m.active ~= 0 and m.name and m.name ~= '' then g[#g + 1] = m end
        end
        return g
    end
    local mine = group(1, 6)
    local others = {}
    if cfg.party_alliance ~= false then
        for _, g in ipairs({ group(7, 12), group(13, 18) }) do if #g > 0 then others[#others + 1] = g end end
    end
    if #mine == 0 or (#mine == 1 and #others == 0 and not cfg.party_solo) then return false end
    local tidx = nil
    pcall(function () local t = vana.game.target() tidx = t and t.id end)

    local Lo = LAYOUT[cfg.party_style or L.theme] or LAYOUT.portrait
    Y.style_now = LAYOUT[cfg.party_style or L.theme] and (cfg.party_style or L.theme) or 'portrait'
    local sw, sh = vana.ui.screen()
    if not sw or sw <= 0 then sw, sh = 1920, 1080 end
    local base = L.scale
    -- sizes: your party a touch smaller in an alliance, the other parties smaller still; gaps about half the design's
    local k_mine = (#others > 0) and (cfg.party_k_alliance or 0.84) or (cfg.party_k or 1.0)
    local k_ally = cfg.party_k_others or 0.62
    local function dims(k)
        local pad = Lo.pad and math.max(4, Lo.pad * 0.7) or 0
        return base * k * Lo.w, base * k * Lo.rh, base * k * math.max(2, math.floor(Lo.gap * 0.5)), base * k * pad
    end
    local cwM, chM, gapM, padM = dims(k_mine)
    local cwA, chA, gapA, padA = dims(k_ally)
    local sep = S(5)
    local grip = S(10)
    local w = math.max(cwM + padM * 2, #others > 0 and (cwA + padA * 2) or 0)
    local ally_h = 0
    for _, g in ipairs(others) do ally_h = ally_h + padA * 2 + #g * chA + (#g - 1) * gapA + sep end
    local mine_h = padM * 2 + #mine * chM + (#mine - 1) * gapM
    local h = grip + ally_h + mine_h
    local moved = false
    -- cfg.party_x / party_y: where your own party's block starts; the alliance grows upward from it
    if st.pos then
        imgui.SetNextWindowPos(st.pos, 1)
        st.pos = nil
    else
        local x = (cfg.party_x or -1) >= 0 and S(cfg.party_x) or (sw - w - S(14))
        local y = (cfg.party_y or -1) >= 0 and (S(cfg.party_y) - ally_h) or (sh - h - S(14))
        imgui.SetNextWindowPos({ math.max(0, math.min(sw - w, x)), math.max(0, math.min(sh - h, y)) }, 1)
    end
    imgui.SetNextWindowSize({ w + S(8), h + S(8) }, 1)
    if imgui.Begin('##omnicore_party', nil, 1 + 2 + 8 + 16 + 32 + 128 + 256 + 65536) then
        local dl = imgui.GetWindowDrawList()
        local x, y = imgui.GetWindowPos()
        st.rect = { x, y, w, h }
        local ok, err = pcall(function ()
            imgui.SetCursorScreenPos({ x, y })
            imgui.InvisibleButton('##oc_party_grip', { w, grip })
            local ghv = imgui.IsItemHovered() or imgui.IsItemActive()
            local mx, my = imgui.GetMousePos()
            if imgui.IsItemActive() and not cfg.party_locked then
                if st.drag == nil then st.drag = { mx = mx, my = my, x = x, y = y } end
                st.pos = { st.drag.x + mx - st.drag.mx, st.drag.y + my - st.drag.my }
            end
            if imgui.IsItemDeactivated() and st.drag then
                cfg.party_x = math.floor((st.drag.x + mx - st.drag.mx) / L.scale)
                cfg.party_y = math.floor((st.drag.y + my - st.drag.my + ally_h) / L.scale)
                st.drag = nil
                moved = true
            end
            if ghv then
                for i = -1, 1 do dl:AddCircleFilled({ x + w / 2 + i * S(6), y + grip / 2 }, S(1.5), u32(P.accent, 1), 8) end
            end
            local cy = y + grip
            -- the alliance's parties, smaller, right-aligned with yours
            for gi, g in ipairs(others) do
                local gh = padA * 2 + #g * chA + (#g - 1) * gapA
                local gx = x + w - (cwA + padA * 2)
                L.scale = base * k_ally
                L.text_min = base * (cfg.party_text_min or 12)
                local ok2, e2 = pcall(function ()
                    if Lo.panel then panel(dl, Lo.panel, gx, cy, cwA + padA * 2, gh) end
                    for i, m in ipairs(g) do
                        draw_row(dl, Lo, gx + padA, cy + padA + (i - 1) * (chA + gapA), cwA, chA, m, false, gi * 6 + i, tidx)
                    end
                end)
                L.scale = base
                L.text_min = nil
                if not ok2 then error(e2) end
                cy = cy + gh + sep
            end
            -- your party
            local gx = x + w - (cwM + padM * 2)
            L.scale = base * k_mine
            L.text_min = base * (cfg.party_text_min or 12)
            local ok3, e3 = pcall(function ()
                if Lo.panel then panel(dl, Lo.panel, gx, cy, cwM + padM * 2, mine_h) end
                for i, m in ipairs(mine) do
                    local top = cy + padM + (i - 1) * (chM + gapM)
                    draw_row(dl, Lo, gx + padM, top, cwM, chM, m, i == 1, i, tidx)
                    st.rows[#st.rows + 1] = { y = top, h = chM, pitch = chM + gapM, m = { name = m.name, id = m.id, me = i == 1 }, x = gx }
                end
            end)
            L.scale = base
            L.text_min = nil
            if not ok3 then error(e3) end
        end)
        L.scale = base
        L.text_min = nil
        if not ok then
            st.err = st.err or -100
            if L.t - st.err > 10 then st.err = L.t print('[Omni Core] party error: ' .. tostring(err)) end
        end
    end
    imgui.End()
    return moved
end

Y.LAYOUTS = LAYOUT
return Y
