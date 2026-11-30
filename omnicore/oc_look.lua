--[[
Omni Core - oc_look.lua: the look. One palette, one font family, and the small drawing helpers every piece of
Omni Core uses (panels, text, icons, hit areas, switches, steppers). Written for Omni Core; no code copied from
other addons.

The look ("Crystal"): near-black slate glass, a crystal-cyan accent with a warm gold second accent, thin glowing
lines, Bahnschrift (Windows' own DIN-style face) everywhere.
--]]

local imgui = vana.imgui
local L = {}

-------------------------------------------------------------------------------
-- Palette
-------------------------------------------------------------------------------

L.P = {
    glass    = '#0B0F14', -- the bar's body
    glass2   = '#111821', -- a raised part of it
    well     = '#06090D', -- a sunken track (the XP bar's trough)
    line     = '#1E2A36', -- hairlines
    edge     = '#2A3A4A', -- the outline
    text     = '#E6EEF5',
    text2    = '#AFC0CF',
    dim      = '#6F8294',
    faint    = '#3C4A58',
    accent   = '#59E3D0', -- crystal cyan
    accent2  = '#8FF5C8', -- mint, the far end of the cyan gradient
    gold     = '#F2C46D',
    gold2    = '#FFE2A3',
    warn     = '#F2A65A',
    danger   = '#F2566B',
    ok       = '#7FE08A',
    ink      = '#04110F', -- text on the accent
}
local P = L.P

-------------------------------------------------------------------------------
-- Themes: the nine party-bar styles' colours for everything Omni Core draws (panels, pop-outs, pop-ups, bars, the
-- game windows' glass). L.set_theme(name) changes L.P in place, so every part picks it up on its next frame.
-------------------------------------------------------------------------------

local BASE = {}
for k, v in pairs(P) do BASE[k] = v end
BASE.hp1, BASE.hp2, BASE.mp1, BASE.mp2, BASE.tp1, BASE.tp2 = '#E9505A', '#FF9F7A', '#3C7BFF', '#8EC5FF', '#C9962E', '#FFD86B'

local function th(t) return t end
L.THEMES = {
    { id = 'ff7', name = 'FF7 classic', c = th{ glass = '#18237A', glass2 = '#2A3A9A', well = '#0A1048', line = '#4F5CA8', edge = '#E9ECF5',
        text = '#F4F6FF', text2 = '#C9D0F0', dim = '#8F99C8', faint = '#4A55A0', accent = '#8FD3FF', accent2 = '#B9E4FF',
        gold = '#FFD36B', gold2 = '#FFE9A8', ink = '#0A1048',
        hp1 = '#4F7BFF', hp2 = '#B9E4FF', mp1 = '#9F7BFF', mp2 = '#D5C4FF', tp1 = '#FF4F6A', tp2 = '#FFD36B' } },
    { id = 'atb', name = 'Remake ATB', c = th{ glass = '#080E1C', glass2 = '#101A30', well = '#04070E', line = '#1C2A44', edge = '#2E5C80',
        text = '#EEF4FF', text2 = '#B6C6E0', dim = '#8AA0C0', faint = '#3A4A66', accent = '#49C6FF', accent2 = '#9BE3FF',
        gold = '#FFCF5A', gold2 = '#FFE39A', ink = '#04070E',
        hp1 = '#2FD27A', hp2 = '#B6FF8A', mp1 = '#3C8BFF', mp2 = '#9EC8FF', tp1 = '#FFCF5A', tp2 = '#FFE39A' } },
    { id = 'crystal', name = 'Omni Core crystal', c = th{ hp1 = '#59E3D0', hp2 = '#8FF5C8', mp1 = '#4C7BFF', mp2 = '#7FA8FF', tp1 = '#C9962E', tp2 = '#F2C46D' } },
    { id = 'neon', name = 'Neon', c = th{ glass = '#08040F', glass2 = '#140A24', well = '#050208', line = '#3A1A4A', edge = '#7A2A6A',
        text = '#FFFFFF', text2 = '#E4D5FF', dim = '#A07AB8', faint = '#4A2A5A', accent = '#FF3FB4', accent2 = '#B79BFF',
        gold = '#FFE046', gold2 = '#FFF3B0', ink = '#050208',
        hp1 = '#FF2D95', hp2 = '#FF7AD1', mp1 = '#7B4DFF', mp2 = '#B79BFF', tp1 = '#FFE046', tp2 = '#FFF3B0' } },
    { id = 'portrait', name = 'Portrait cards', c = th{ glass = '#141A24', glass2 = '#1C2433', well = '#0A0D13', line = '#263044', edge = '#46536A',
        text = '#F1F4F8', text2 = '#C0CCDC', dim = '#9FB0C8', faint = '#46536A', accent = '#8EC5FF', accent2 = '#C9D4E6',
        ink = '#0A0D13' } },
    { id = 'minimal', name = 'Minimal lines', c = th{ glass = '#101214', glass2 = '#181B1E', well = '#08090A', line = '#2A2E33', edge = '#4A5058',
        text = '#FFFFFF', text2 = '#D6DDE6', dim = '#8C949E', faint = '#3C4148', accent = '#FFFFFF', accent2 = '#D6DDE6',
        gold = '#E8D9A8', gold2 = '#F4ECD0', ink = '#101214',
        hp1 = '#FFFFFF', hp2 = '#FFFFFF', mp1 = '#9FC4FF', mp2 = '#9FC4FF', tp1 = '#E8D9A8', tp2 = '#E8D9A8' } },
    { id = 'snes', name = '16-bit', c = th{ glass = '#102878', glass2 = '#2050C8', well = '#000000', line = '#5070D8', edge = '#FFFFFF',
        text = '#FFFFFF', text2 = '#D8E0FF', dim = '#A0B0E8', faint = '#4060B0', accent = '#FFD800', accent2 = '#FFF08A',
        gold = '#FFD800', gold2 = '#FFF08A', ink = '#102878',
        hp1 = '#3CE05C', hp2 = '#A8FF8A', mp1 = '#4AA8FF', mp2 = '#9AD0FF', tp1 = '#FFD800', tp2 = '#FFF08A' } },
    { id = 'scifi', name = 'Sci-fi segments', c = th{ glass = '#050B10', glass2 = '#0D1C24', well = '#020507', line = '#0E3A48', edge = '#1E6A80',
        text = '#DFFCFF', text2 = '#A8E8F2', dim = '#5A9AAA', faint = '#1E4A58', accent = '#39E1FF', accent2 = '#9CF3FF',
        gold = '#FF9D3C', gold2 = '#FFC890', ink = '#020507',
        hp1 = '#39E1FF', hp2 = '#9CF3FF', mp1 = '#6F7BFF', mp2 = '#A9B2FF', tp1 = '#FF9D3C', tp2 = '#FFC890' } },
    { id = 'royal', name = 'Royal gold', c = th{ glass = '#17140F', glass2 = '#241D14', well = '#0D0B08', line = '#3A2E1C', edge = '#8A6A2C',
        text = '#F3E6C6', text2 = '#D8C9A4', dim = '#A88A52', faint = '#5A4A2E', accent = '#E9C77A', accent2 = '#FFE2A3',
        gold = '#E9C77A', gold2 = '#FFE9B8', ink = '#17140F',
        hp1 = '#8F1D18', hp2 = '#E2554A', mp1 = '#4C79D8', mp2 = '#9FBDF2', tp1 = '#B8862E', tp2 = '#F2D27A' } },
}
L.theme = 'crystal'
function L.set_theme(id)
    local t
    for _, x in ipairs(L.THEMES) do if x.id == id then t = x end end
    t = t or L.THEMES[3]
    for k, v in pairs(BASE) do P[k] = v end
    for k, v in pairs(t.c) do P[k] = v end
    L.theme = t.id
    return t
end
function L.theme_name(id)
    for _, x in ipairs(L.THEMES) do if x.id == id then return x.name end end
    return id
end
function L.next_theme(id, d)
    local n = #L.THEMES
    for i, x in ipairs(L.THEMES) do
        if x.id == id then return L.THEMES[(i - 1 + (d or 1)) % n + 1].id end
    end
    return 'crystal'
end
L.set_theme('crystal')

-- the eight days' elements
L.DAYS = {
    { 'Firesday', '#FF6A45' }, { 'Earthsday', '#D9A441' }, { 'Watersday', '#4AA8FF' }, { 'Windsday', '#5CD67A' },
    { 'Iceday', '#A6ECFF' }, { 'Lightningday', '#C78BFF' }, { 'Lightsday', '#FFF1BA' }, { 'Darksday', '#9384B8' },
}

L.JOBS = { 'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG', 'SMN',
    'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN' }

-------------------------------------------------------------------------------
-- Colours
-------------------------------------------------------------------------------

local function rgba(hex)
    return tonumber(hex:sub(2, 3), 16) / 255, tonumber(hex:sub(4, 5), 16) / 255, tonumber(hex:sub(6, 7), 16) / 255,
        #hex >= 9 and tonumber(hex:sub(8, 9), 16) / 255 or 1
end

L.alpha = 1 -- the whole bar's opacity (set each frame)

-- ImGui's packed colour (ABGR) from '#RRGGBB[AA]' and an alpha
local function u32(hex, a)
    local r, g, b, al = rgba(hex)
    al = al * (a or 1) * L.alpha
    local function q(v) return math.floor(math.max(0, math.min(1, v)) * 255 + 0.5) end
    return q(al) * 16777216 + q(b) * 65536 + q(g) * 256 + q(r)
end
L.u32 = u32
-- an ImGui style colour { r, g, b, a } from '#RRGGBB'
function L.rgba(hex, a)
    local r, g, b = rgba(hex)
    return { r, g, b, (a or 1) * L.alpha }
end

function L.mix(a, b, t)
    local r1, g1, b1 = rgba(a)
    local r2, g2, b2 = rgba(b)
    local function h(v) return string.format('%02X', math.floor(math.max(0, math.min(1, v)) * 255 + 0.5)) end
    return '#' .. h(r1 + (r2 - r1) * t) .. h(g1 + (g2 - g1) * t) .. h(b1 + (b2 - b1) * t)
end

function L.lerp(a, b, t) return a + (b - a) * t end

-------------------------------------------------------------------------------
-- Scale and timing (set each frame by L.frame)
-------------------------------------------------------------------------------

L.scale, L.dt, L.t = 1, 0.016, 0
local function S(n) return n * L.scale end
L.S = S

-------------------------------------------------------------------------------
-- Fonts: Bahnschrift (regular + semibold) from Windows, Segoe UI if it's missing; the icons are Font Awesome from
-- VanaCore's own default font
-------------------------------------------------------------------------------

L.F = { loaded = false }
local F = L.F

local function load_fonts()
    local win = 'C:\\Windows\\Fonts\\'
    F.icons = imgui.GetFont()
    local function try(file, size)
        if not vana.fs.exists(win .. file) then return nil end
        local ok, font = pcall(imgui.AddFontFromFileTTF, win .. file, size)
        return ok and font or nil
    end
    F.text = try('bahnschrift.ttf', 18) or try('segoeui.ttf', 18) or F.icons
    F.semi = try('seguisb.ttf', 18) or F.text
    -- Japanese lines in the chat (kana / kanji): Meiryo, else Yu Gothic / MS Gothic
    F.jp = try('meiryo.ttc', 18) or try('YuGothM.ttc', 18) or try('msgothic.ttc', 18)
    F.loaded = true
end

-- the first frame loads the fonts (they're ready from the next): true when drawing can go ahead
function L.frame(scale)
    L.scale = scale
    local io = imgui.GetIO()
    L.dt = math.max(0.001, math.min(0.1, (io and io.DeltaTime) or 0.016))
    L.t = imgui.GetTime()
    if not F.loaded then
        load_fonts()
        return false
    end
    return true
end

-------------------------------------------------------------------------------
-- Text and icons
-------------------------------------------------------------------------------

local mcache, mcount, mscale = {}, 0, nil
-- (L.text_min: a smallest size in pixels, while the party list draws the alliance's smaller rows)
local function px(size) local v = S(size) if L.text_min and v < L.text_min then v = L.text_min end return v end
L.px = px
function L.measure(str, font, size)
    font = font or F.text
    if mscale ~= L.scale or mcount > 3000 then mcache, mcount, mscale = {}, 0, L.scale end
    local key = tostring(font) .. '|' .. size .. '|' .. (L.text_min or 0) .. '|' .. str
    local m = mcache[key]
    if m == nil then
        imgui.PushFont(font, px(size))
        local ok, w, h = pcall(imgui.CalcTextSize, str)
        imgui.PopFont()
        if not ok then w, h = 0, S(size) end
        m = { w, h }
        mcache[key] = m
        mcount = mcount + 1
    end
    return m[1], m[2]
end

function L.text(dl, x, y, str, color, font, size, a)
    dl:AddText(font or F.text, px(size), { x, y }, u32(color, a), str)
end

-- text with its left edge at x and its middle at cy
function L.text_mid(dl, x, cy, str, color, font, size, a)
    local _, h = L.measure(str, font, size)
    L.text(dl, x, cy - h / 2, str, color, font, size, a)
end

-- text centred in [x, x + w] about cy
function L.text_center(dl, x, cy, w, str, color, font, size, a)
    local tw, th = L.measure(str, font, size)
    L.text(dl, x + (w - tw) / 2, cy - th / 2, str, color, font, size, a)
end

-- Font Awesome code points (the free solid set VanaCore's default font carries)
local FA = {
    gear = 0xF013, clock = 0xF017, coins = 0xF51E, ['box-open'] = 0xF49E, star = 0xF005, gem = 0xF3A5,
    compass = 0xF14E, sliders = 0xF1DE, xmark = 0xF00D, ['arrows-rotate'] = 0xF021, check = 0xF00C,
    ['chart-line'] = 0xF201, ['circle-info'] = 0xF05A, plus = 0xF067, minus = 0xF068,
    wifi = 0xF1EB, ['arrow-up'] = 0xF062, ['arrow-down'] = 0xF063, gauge = 0xF625,
    sun = 0xF185, cloud = 0xF0C2, smog = 0xF75F, fire = 0xF06D, ['cloud-rain'] = 0xF73D, wind = 0xF72E,
    snowflake = 0xF2DC, bolt = 0xF0E7, moon = 0xF186, ['cloud-sun'] = 0xF6C4, eye = 0xF06E,
    shield = 0xF132, music = 0xF001, crosshairs = 0xF05B, lock = 0xF023, ['lock-open'] = 0xF3C1, toolbox = 0xF552,
    crown = 0xF521, ['up-down-left-right'] = 0xF0B2,
}
local glyphs = {}
local function glyph(name)
    local s = glyphs[name]
    if s == nil then
        local c = FA[name] or FA['circle-info']
        s = string.char(224 + math.floor(c / 4096), 128 + math.floor(c / 64) % 64, 128 + c % 64)
        glyphs[name] = s
    end
    return s
end

-- an icon centred on cx, cy
function L.icon(dl, cx, cy, name, color, size, a)
    local s = glyph(name)
    local w, h = L.measure(s, F.icons, size)
    L.text(dl, cx - w / 2, cy - h / 2, s, color, F.icons, size, a)
end

-------------------------------------------------------------------------------
-- Shapes
-------------------------------------------------------------------------------

function L.shadow(dl, x, y, w, h, r, strength)
    strength = strength or 1
    for i = 4, 1, -1 do
        dl:AddRectFilled({ x - S(i), y + S(i) }, { x + w + S(i), y + h + S(i) * 1.6 }, u32('#000000', 0.08 * strength), r + S(i))
    end
end

-- the glass panel: soft outer glow in the accent, the body, an outline, and a thin light line along the top
function L.panel(dl, x, y, w, h, r, glow)
    if glow and glow > 0 then
        for k = 6, 1, -1 do
            local t = k / 6
            dl:AddRect({ x - S(k), y - S(k) }, { x + w + S(k), y + h + S(k) }, u32(P.accent, 0.09 * (1 - t) * (1 - t) * glow), r + S(k), 240, S(2))
        end
    end
    dl:AddRectFilled({ x, y }, { x + w, y + h }, u32(P.glass, 0.92), r)
    dl:AddRectFilledMultiColor({ x, y }, { x + w, y + h / 2 }, u32('#FFFFFF', 0.035), u32('#FFFFFF', 0.035), u32('#FFFFFF', 0), u32('#FFFFFF', 0))
    dl:AddRect({ x, y }, { x + w, y + h }, u32(P.edge, 0.9), r, 240, 1)
    -- the crystal line: brightest in the middle of the top edge, fading to nothing at the corners
    local mid = x + w / 2
    dl:AddRectFilledMultiColor({ x + r, y }, { mid, y + S(1.5) }, u32(P.accent, 0), u32(P.accent, 0.8), u32(P.accent, 0.8), u32(P.accent, 0))
    dl:AddRectFilledMultiColor({ mid, y }, { x + w - r, y + S(1.5) }, u32(P.accent, 0.8), u32(P.accent2, 0), u32(P.accent2, 0), u32(P.accent, 0.8))
end

-- a thin vertical divider
function L.divider(dl, x, y, h)
    dl:AddRectFilledMultiColor({ x, y }, { x + 1, y + h / 2 }, u32(P.line, 0), u32(P.line, 0), u32(P.edge, 1), u32(P.edge, 1))
    dl:AddRectFilledMultiColor({ x, y + h / 2 }, { x + 1, y + h }, u32(P.edge, 1), u32(P.edge, 1), u32(P.line, 0), u32(P.line, 0))
end

-- a progress track: trough, a gradient fill from c1 to c2 and a bright tip
function L.track(dl, x, y, w, h, t, c1, c2, bg, edge)
    t = math.max(0, math.min(1, t or 0))
    local r = h / 2
    dl:AddRectFilled({ x, y }, { x + w, y + h }, u32(bg or P.well, 0.95), r)
    dl:AddRect({ x, y }, { x + w, y + h }, u32(edge or P.line, 1), r, 240, 1)
    if t > 0 then
        local fw = math.max(h, w * t)
        dl:AddRectFilledMultiColor({ x + 1, y + 1 }, { x + fw - 1, y + h - 1 }, u32(c1, 0.85), u32(c2, 0.95), u32(c2, 0.75), u32(c1, 0.65))
        -- a soft light sweeping along the fill
        local sw_ = math.max(S(12), fw * 0.15)
        local sx_ = x + (((L.t * 0.35) % 1.5) - 0.25) * fw
        local a0, a1 = math.max(x + 1, sx_ - sw_), math.min(x + fw - 1, sx_ + sw_)
        if a1 > a0 then
            local m_ = math.max(a0, math.min(a1, sx_))
            if m_ > a0 then dl:AddRectFilledMultiColor({ a0, y + 1 }, { m_, y + h - 1 }, u32('#FFFFFF', 0), u32('#FFFFFF', 0.22), u32('#FFFFFF', 0.22), u32('#FFFFFF', 0)) end
            if a1 > m_ then dl:AddRectFilledMultiColor({ m_, y + 1 }, { a1, y + h - 1 }, u32('#FFFFFF', 0.22), u32('#FFFFFF', 0), u32('#FFFFFF', 0), u32('#FFFFFF', 0.22)) end
        end
        dl:AddRectFilled({ x + fw - S(2), y }, { x + fw, y + h }, u32('#FFFFFF', 0.7), S(1))
        dl:AddCircleFilled({ x + fw - S(1), y + h / 2 }, h * (1.0 + 0.25 * math.sin(L.t * 3)), u32(c2, 0.18), 16)
    end
end

-------------------------------------------------------------------------------
-- Input helpers (inside an ImGui window)
-------------------------------------------------------------------------------

L.hover = {}

-- an invisible hit area at x, y; returns pressed, hovered, the eased hover (0..1), active (held)
function L.hit(key, x, y, w, h)
    imgui.SetCursorScreenPos({ x, y })
    local pressed = imgui.InvisibleButton(key, { math.max(1, w), math.max(1, h) })
    local hovered = imgui.IsItemHovered()
    local active = imgui.IsItemActive()
    local v = L.lerp(L.hover[key] or 0, (hovered or active) and 1 or 0, math.min(1, L.dt * 14))
    L.hover[key] = v
    return pressed, hovered, v, active
end

function L.tooltip(str)
    imgui.PushFont(F.text, S(14))
    imgui.SetTooltip(str)
    imgui.PopFont()
end

-- an on/off switch row: label at the left, the switch at the right of [x, x + w]; returns the new value, changed
function L.switch_row(dl, key, x, y, w, label, value)
    local h = S(26)
    local pressed, _, hv = L.hit(key, x, y, w, h)
    if hv > 0.01 then dl:AddRectFilled({ x - S(6), y }, { x + w + S(6), y + h }, u32(P.glass2, hv), S(6)) end
    L.text_mid(dl, x, y + h / 2, label, P.text2, F.text, 15)
    if pressed then value = not value end
    local sw, sh = S(34), S(16)
    local sx, sy = x + w - sw, y + (h - sh) / 2
    local k = L.hover[key .. '#k'] or (value and 1 or 0)
    k = L.lerp(k, value and 1 or 0, math.min(1, L.dt * 16))
    L.hover[key .. '#k'] = k
    dl:AddRectFilled({ sx, sy }, { sx + sw, sy + sh }, u32(L.mix(P.faint, P.accent, k), 0.35 + 0.5 * k), sh / 2)
    dl:AddCircleFilled({ sx + sh / 2 + (sw - sh) * k, sy + sh / 2 }, sh / 2 - S(2), u32(L.mix(P.dim, '#FFFFFF', k), 1), 20)
    return value, pressed
end

-- a stepper row: label, then [-] value [+]; returns delta (-1, 0 or 1)
function L.stepper_row(dl, key, x, y, w, label, shown)
    local h = S(26)
    L.text_mid(dl, x, y + h / 2, label, P.text2, F.text, 15)
    local b = S(22)
    local bx2 = x + w - b
    local vw = S(54)
    local bx1 = bx2 - vw - b
    local delta = 0
    for i, spec in ipairs({ { bx1, 'minus', -1 }, { bx2, 'plus', 1 } }) do
        local pressed, _, hv = L.hit(key .. i, spec[1], y + (h - b) / 2, b, b)
        dl:AddRectFilled({ spec[1], y + (h - b) / 2 }, { spec[1] + b, y + (h + b) / 2 }, u32(L.mix(P.glass2, P.edge, hv), 1), S(5))
        L.icon(dl, spec[1] + b / 2, y + h / 2, spec[2], L.mix(P.text2, P.accent, hv), 11)
        if pressed then delta = spec[3] end
    end
    L.text_center(dl, bx1 + b, y + h / 2, vw, shown, P.text, F.semi, 15)
    return delta
end

-- a small text button; returns pressed
function L.button(dl, key, x, y, w, h, label, color)
    local pressed, _, hv = L.hit(key, x, y, w, h)
    color = color or P.accent
    dl:AddRectFilled({ x, y }, { x + w, y + h }, u32(color, 0.08 + 0.14 * hv), S(6))
    dl:AddRect({ x, y }, { x + w, y + h }, u32(color, 0.35 + 0.45 * hv), S(6), 240, 1)
    L.text_center(dl, x, y + h / 2, w, label, L.mix(color, '#FFFFFF', 0.3 * hv), F.semi, 14)
    return pressed
end

-- 0.19.40: a box that can be moved: while unlocked, an outline round it and a grip at its top right to drag it by
-- (the grip only, so the box's own buttons still work). Inside the box's ImGui window, after Begin. Writes the new
-- place (the interface's pixels, unscaled) to cfg[kx], cfg[ky]; true when it was let go (save then).
local mv = {}
function L.mover(dl, id, x, y, w, h, cfg, kx, ky, klock)
    if cfg[klock] then mv[id] = nil return false end
    local imgui = vana.imgui
    local pulse = 0.55 + 0.35 * math.sin(L.t * 3)
    dl:AddRect({ x - S(1), y - S(1) }, { x + w + S(1), y + h + S(1) }, u32(P.accent, pulse), S(8), 240, S(1.5))
    local g = S(16)
    local gx, gy = x + w - g - S(2), y + S(2)
    imgui.SetCursorScreenPos({ gx, gy })
    imgui.InvisibleButton('##mv_' .. id, { g, g })
    local act, hov = imgui.IsItemActive(), imgui.IsItemHovered()
    dl:AddRectFilled({ gx, gy }, { gx + g, gy + g }, u32(P.accent, (act or hov) and 0.55 or 0.3), S(4))
    L.icon(dl, gx + g / 2, gy + g / 2, 'up-down-left-right', P.ink, 10)
    if hov and not act then L.tooltip('Drag to move - lock it in Omni Core settings (Move & Lock)') end
    local mx, my = imgui.GetMousePos()
    if act then
        if not mv[id] then mv[id] = { mx = mx, my = my, x = x, y = y } end
        local d = mv[id]
        cfg[kx] = math.floor((d.x + mx - d.mx) / L.scale)
        cfg[ky] = math.floor((d.y + my - d.my) / L.scale)
        return false
    elseif mv[id] then
        mv[id] = nil
        return true
    end
    return false
end

return L
