-------------------------------------------------------------------------------
-- Omni Core: what the spell / ability / weapon skill under the menu's cursor does (Omni Core's own code, MIT).
--   While the Magic, Abilities or Weapon Skills list is open, the row the cursor is on is read from the game's own
--   window (vana.gameui.window: its cursor row and the text drawn on it), looked up in the game's data, and its
--   description shown in a bar of its own - just left of the mob info strip under the Target window (where that
--   strip sits even when it isn't showing). /oc desc on | off
-------------------------------------------------------------------------------

local L = require('oc_look')
local P, F, S, u32 = L.P, L.F, L.S, L.u32
local imgui = vana.imgui

local T = { id = 'desc', name = 'Descriptions', hidden = true }
local st = { at = -1, last_rect = nil }
T.st = st

local function clock() local ok, t = pcall(vana.time.clock) return ok and t or os.clock() end

-- every spell, ability and weapon skill by its name (lower case), once
local INDEX, INDEX_N, INDEX_AT = nil, 0, -100
local function index()
    -- (built once; again a little later if the game's data wasn't there yet)
    if INDEX and (INDEX_N > 0 or clock() - INDEX_AT < 5) then return INDEX end
    INDEX, INDEX_N, INDEX_AT = {}, 0, clock()
    local function add(tbl, kind)
        pcall(function ()
            for _, r in pairs(vana.gamedata[tbl]) do
                if type(r) == 'table' and r.name and r.name ~= '' and r.description and r.description ~= '' then
                    local k = r.name:lower()
                    if not INDEX[k] then INDEX[k] = { name = r.name, desc = r.description, kind = kind, row = r } INDEX_N = INDEX_N + 1 end
                end
            end
        end)
    end
    add('spells', 'spell')
    add('abilities', 'ability')
    add('weapon_skills', 'ws')
    return INDEX
end

local function clean(s)
    s = tostring(s or '')
    pcall(function () if s:find('[\128-\255]') then s = vana.encoding.from_shift_jis(s) end end)
    return (s:gsub('[%c]', ''):gsub('^%s+', ''):gsub('%s+$', ''))
end

-- the name on the focused window's cursor row, if it's a spell / ability / weapon skill
local function under_cursor()
    local okw, names = pcall(function () return vana.gameui.windows() end)
    if not okw or type(names) ~= 'table' then return nil end
    local idx = index()
    for _, name in ipairs(names) do
        local ok, w = pcall(function () return vana.gameui.window(name) end)
        if ok and type(w) == 'table' and w.focused and not w.closing and w.cursor and type(w.lines) == 'table' and #w.lines > 0 then
            local row
            for _, r in ipairs(w.rows or {}) do if r.id == w.cursor then row = r break end end
            if row and row.h and row.h > 0 then
                -- the text drawn on the cursor's row (a list's rows have no label of their own)
                local cy = row.y + row.h / 2
                local best
                for _, ln in ipairs(w.lines) do
                    if ln.y and ln.h and cy >= ln.y - 2 and cy <= ln.y + ln.h + 2 then
                        local t = clean(ln.text)
                        local hit = idx[t:lower()]
                        if not hit then
                            -- "Cure II  12" / "Cure II (12)": the name before the numbers
                            local nm = t:gsub('%s*%(?%d+%)?%s*$', ''):gsub('%s+$', '')
                            hit = idx[nm:lower()]
                        end
                        if hit and (not best or (ln.x or 0) < (best.x or 0)) then best = { x = ln.x, hit = hit } end
                    end
                end
                if best then return best.hit end
            end
        end
    end
    return nil
end

function T.tick(cfg)
    T.cfg = cfg
    if cfg.desc_bar == false then st.hit = nil return end
    local now = clock()
    if now - st.at < 0.08 then return end
    st.at = now
    local ok, hit = pcall(under_cursor)
    st.hit = ok and hit or nil
end

-- wrap a description to the bar's width (up to 3 lines)
local function wrap(text, width, size)
    local lines, cur = {}, ''
    for word in text:gsub('\r', ''):gsub('\n', ' '):gmatch('%S+') do
        local try = (cur == '') and word or (cur .. ' ' .. word)
        if L.measure(try, F.text, size) > width and cur ~= '' then
            lines[#lines + 1] = cur
            cur = word
        else cur = try end
    end
    if cur ~= '' then lines[#lines + 1] = cur end
    if #lines > 3 then
        lines = { lines[1], lines[2], lines[3] }
        local l3 = lines[3]
        while #l3 > 3 and L.measure(l3 .. '...', F.text, size) > width do l3 = l3:sub(1, -2) end
        lines[3] = l3 .. '...'
    end
    return lines
end

local KIND = { spell = 'Magic', ability = 'Ability', ws = 'Weapon skill' }
function T.overlay(cfg)
    -- (1.2.19: while it's unlocked in Move & Lock it shows a sample so it can be dragged anywhere)
    local moving = cfg.desc_locked == false
    if cfg.desc_bar == false or (not st.hit and not moving) then return end
    local sw, sh = vana.ui.screen()
    -- where the mob info strip sits: under the Target window, as wide as it (at least 300)
    local okr, l, t, r_, b = pcall(function () return vana.gameui.rect('target_window') end)
    local right, bottom
    if okr and l and b and r_ > l then
        local w = math.max(r_ - l, S(300))
        local x = math.max(0, math.min(sw - w, l + (r_ - l - w) / 2))
        right, bottom = x - S(6), b + S(2) + S(20)
        st.last_rect = { right, bottom }
    elseif st.last_rect then
        right, bottom = st.last_rect[1], st.last_rect[2]
    else
        right, bottom = sw - S(330), sh - S(260)
    end
    local hit = st.hit or { name = 'Cure', kind = 'spell', desc = 'Restores HP. (Drag me where you want me, then lock.)', row = {} }
    local size = 12
    local w = math.min(S(540), right - S(8))
    if (cfg.desc_x or -1) >= 0 then w = S(540) end
    if w < S(160) then return end
    local head = hit.name .. '  -  ' .. (KIND[hit.kind] or '')
    local extra = ''
    local r = hit.row or {}
    if hit.kind == 'spell' then
        local bits = {}
        if r.mp and r.mp > 0 then bits[#bits + 1] = r.mp .. ' MP' end
        if r.cast_time then bits[#bits + 1] = ('cast %ss'):format(r.cast_time) end
        if r.recast then bits[#bits + 1] = ('recast %ss'):format(r.recast) end
        extra = table.concat(bits, '  ')
    elseif hit.kind == 'ability' then
        if r.recast and r.recast > 0 then extra = ('recast %s'):format(r.recast >= 60 and (math.floor(r.recast / 60) .. 'm' .. (r.recast % 60 > 0 and (r.recast % 60 .. 's') or '')) or (r.recast .. 's')) end
        if r.tp and r.tp > 0 and r.tp < 65535 then extra = extra .. (extra ~= '' and '  ' or '') .. r.tp .. ' TP' end -- (65535 = none)
    elseif hit.kind == 'ws' then
        local sc = r.skillchains and table.concat(r.skillchains, ' / ') or ''
        if sc ~= '' then extra = 'skillchain: ' .. sc end
    end
    local lines = wrap(clean(hit.desc), w - S(16), size)
    local lh = S(15)
    local h = S(6) + lh + #lines * lh + S(6)
    local x, y = right - w, bottom - h
    -- (placed by hand: its top-left corner stays where you put it, and it grows downwards)
    if (cfg.desc_x or -1) >= 0 and (cfg.desc_y or -1) >= 0 then x, y = S(cfg.desc_x), S(cfg.desc_y) end
    imgui.SetNextWindowPos({ x, y }, 1)
    imgui.SetNextWindowSize({ w, h }, 1)
    if imgui.Begin('##omnicore_desc', nil, 1 + 2 + 8 + 16 + 32 + 128 + 256 + 4096 + 65536) then
        local dl = imgui.GetWindowDrawList()
        dl:AddRectFilled({ x, y }, { x + w, y + h }, u32(P.glass, 0.88), S(5))
        dl:AddRect({ x, y }, { x + w, y + h }, u32(P.line, 1), S(5), 240, 1)
        L.text_mid(dl, x + S(8), y + S(6) + lh / 2, head, P.gold2, F.semi, 12)
        if extra ~= '' then L.text_mid(dl, x + w - S(8) - L.measure(extra, F.text, 11), y + S(6) + lh / 2, extra, P.text2, F.text, 11) end
        for i, ln in ipairs(lines) do L.text_mid(dl, x + S(8), y + S(6) + lh * i + lh / 2, ln, P.text, F.text, size) end
        if L.mover(dl, 'desc', x, y, w, h, cfg, 'desc_x', 'desc_y', 'desc_locked') then T.moved = true T.dirty = true end
    end
    imgui.End()
end

T.commands = { desc = function (rest)
    local cfg = T.cfg
    if not cfg then return end
    rest = (rest or ''):lower()
    cfg.desc_bar = rest ~= 'off'
    T.dirty = true
    pcall(vana.chat.write, '[Omni Core] Spell / ability descriptions: ' .. (cfg.desc_bar and 'on' or 'off'), 207)
end }

return T
