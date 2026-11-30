-------------------------------------------------------------------------------
-- Omni Core: the Tools panel - omni's features, ported one by one, each a page here
--   Laid out like omni's: drops down under the bar, headings in two rows, each heading's pages as sub-tabs.
--   Each tool: { id, name, icon, draw(dl, x, y, w, h, cfg), on_packet(id, data)?, seed()? }
-------------------------------------------------------------------------------

local L = require('oc_look')
local imgui = vana.imgui
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local W = { list = {}, open = false, anim = 0 }
local st = { drag = nil, pos = nil }
W.st = st

function W.add(tool)
    W.list[#W.list + 1] = tool
    if tool.seed then pcall(tool.seed) end
end

function W.find(id)
    local low = tostring(id):lower()
    for _, t in ipairs(W.list) do if t.id == id or t.name:lower() == low then return t end end
    for _, t in ipairs(W.list) do
        for _, sname in ipairs(t.subs or {}) do if sname:lower() == low then return t, sname end end
    end
end

-- (1.2.1: every tool's error kept for /oc report)
local function noted(t, what, err)
    local Hh = package.loaded['oc_health']
    if Hh then Hh.note((t.name or t.id or '?') .. (what and (' (' .. what .. ')') or ''), err) end
end
W.noted = noted

function W.on_packet(id, data)
    local block = false
    for _, t in ipairs(W.list) do
        if t.on_packet then
            local ok, b = pcall(t.on_packet, id, data)
            if ok and b == true then block = true end
            if not ok then noted(t, 'reading a packet', b) end
        end
    end
    return block
end

-- (raw: the line as the game sent it, for tools that read the game's own symbols; true back = keep it out of chat)
function W.on_text(mode, text, raw)
    local block = false
    for _, t in ipairs(W.list) do
        if t.on_text then
            local ok, b = pcall(t.on_text, mode, text, raw)
            if ok and b == true then block = true end
            if not ok then local Hh = package.loaded['oc_health'] if Hh then Hh.note((t.name or t.id or '?') .. ' (reading the chat)', b) end end
        end
    end
    return block
end

-- party chat lines go out one at a time, 1.5 s apart (two /p at once and the game drops the second)
local say_q, say_at = {}, 0
function W.party(line, keep_spaces)
    line = tostring(line or ''):gsub('^%s+', '')
    if not keep_spaces then line = line:gsub('%s+', ' ') end -- (the damage post keeps its columns' spaces)
    if line ~= '' then say_q[#say_q + 1] = line end
end
function W.note(line) pcall(vana.chat.write, '[Omni Core] ' .. tostring(line), 207) end

function W.on_packet_out(id, data)
    for _, t in ipairs(W.list) do
        if t.on_packet_out then pcall(t.on_packet_out, id, data) end
    end
end

-- a /command a tool owns (/rolls ...): true if one took it
function W.command(word, rest)
    for _, t in ipairs(W.list) do
        if t.commands and t.commands[word] then
            local ok, err = pcall(t.commands[word], rest)
            if not ok then W.note('error: ' .. tostring(err)) end
            return true
        end
    end
    return false
end

-- every frame, open or not (tools with timers: announcements, cooldowns); true if a tool changed a setting
function W.tick(cfg)
    if #say_q > 0 and L.t >= say_at then
        pcall(vana.chat.run, '/p ' .. table.remove(say_q, 1))
        say_at = L.t + 1.5
    end
    local dirty = false
    for _, t in ipairs(W.list) do
        if t.tick then
            local ok, err = pcall(t.tick, cfg)
            if not ok then local Hh = package.loaded['oc_health'] if Hh then Hh.note((t.name or t.id or '?'), err) end end
        end
        if t.dirty then t.dirty = nil dirty = true end
    end
    return dirty
end

-- the ImGui style colours / sizes for widget pages, from the theme
local COL = { Text = 0, TextDisabled = 1, ChildBg = 3, PopupBg = 4, Border = 5, FrameBg = 7, FrameBgHovered = 8,
    FrameBgActive = 9, ScrollbarBg = 14, ScrollbarGrab = 15, ScrollbarGrabHovered = 16, ScrollbarGrabActive = 17,
    CheckMark = 18, Button = 21, ButtonHovered = 22, ButtonActive = 23, Header = 24, HeaderHovered = 25,
    HeaderActive = 26, Separator = 27,
    -- 0.19.16: the rest (ImGui 1.92's numbers, as VanaCore has it): tabs, tables, sliders, grips - unset, they showed
    -- the base style's red (the Automaton page's rows and tabs)
    SliderGrab = 19, SliderGrabActive = 20, SeparatorHovered = 28, SeparatorActive = 29, ResizeGrip = 30,
    ResizeGripHovered = 31, ResizeGripActive = 32, TabHovered = 34, Tab = 35, TabSelected = 36, TabSelectedOverline = 37,
    TabDimmed = 38, TabDimmedSelected = 39, TabDimmedSelectedOverline = 40, PlotLines = 43, PlotLinesHovered = 44,
    PlotHistogram = 45, PlotHistogramHovered = 46, TableHeaderBg = 47, TableBorderStrong = 48, TableBorderLight = 49,
    TableRowBg = 50, TableRowBgAlt = 51, TextLink = 52, TextSelectedBg = 53, NavCursor = 56 }
W.COL = COL
W.page_h = {}
function W.widget_page(t, x, y, w, h, cfg, sub)
    local list = {
        { COL.Text, P.text }, { COL.TextDisabled, P.dim }, { COL.ChildBg, P.glass, 0 }, { COL.PopupBg, P.glass, 0.97 },
        { COL.Border, P.line }, { COL.FrameBg, P.well }, { COL.FrameBgHovered, P.glass2 }, { COL.FrameBgActive, P.glass2 },
        { COL.ScrollbarBg, P.glass, 0.35 }, { COL.ScrollbarGrab, P.accent, 0.45 }, { COL.ScrollbarGrabHovered, P.accent, 0.6 },
        { COL.ScrollbarGrabActive, P.accent }, { COL.CheckMark, P.accent }, { COL.Button, P.glass2 },
        { COL.ButtonHovered, L.mix(P.glass2, P.accent, 0.3) }, { COL.ButtonActive, L.mix(P.glass2, P.accent, 0.5) },
        { COL.Header, P.accent, 0.18 }, { COL.HeaderHovered, P.accent, 0.28 }, { COL.HeaderActive, P.accent, 0.38 },
        { COL.Separator, P.line },
        { COL.SliderGrab, P.accent, 0.8 }, { COL.SliderGrabActive, P.accent }, { COL.SeparatorHovered, P.accent, 0.5 },
        { COL.SeparatorActive, P.accent }, { COL.ResizeGrip, P.accent, 0.15 }, { COL.ResizeGripHovered, P.accent, 0.5 },
        { COL.ResizeGripActive, P.accent, 0.8 },
        { COL.TabHovered, L.mix(P.glass2, P.accent, 0.35) }, { COL.Tab, P.glass2 }, { COL.TabSelected, L.mix(P.glass2, P.accent, 0.45) },
        { COL.TabSelectedOverline, P.accent }, { COL.TabDimmed, P.glass2 }, { COL.TabDimmedSelected, L.mix(P.glass2, P.accent, 0.3) },
        { COL.TabDimmedSelectedOverline, P.accent, 0.6 }, { COL.PlotLines, P.accent }, { COL.PlotLinesHovered, P.accent2 },
        { COL.PlotHistogram, P.accent }, { COL.PlotHistogramHovered, P.accent2 },
        { COL.TableHeaderBg, P.glass2 }, { COL.TableBorderStrong, P.edge }, { COL.TableBorderLight, P.line },
        { COL.TableRowBg, P.glass, 0 }, { COL.TableRowBgAlt, P.glass2, 0.55 }, { COL.TextLink, P.accent },
        { COL.TextSelectedBg, P.accent, 0.3 }, { COL.NavCursor, P.accent },
    }
    for _, c in ipairs(list) do imgui.PushStyleColor(c[1], L.rgba(c[2], c[3])) end
    imgui.PushStyleVar(12, S(4)) -- FrameRounding
    imgui.SetCursorScreenPos({ x, y })
    local ok, err = true, nil
    if imgui.BeginChild('##oc_tool_' .. t.id, { w, h }, false, 0) then
        pcall(imgui.PushFont, F.text, S(14))
        ok, err = pcall(t.widgets, cfg, w, h, sub)
        pcall(imgui.PopFont)
        -- 1.2.13: how tall the page really is (scrolled part included), so the panel can grow or shrink to fit it
        pcall(function ()
            local cy = imgui.GetCursorPosY() + imgui.GetScrollY()
            if cy and cy > 0 then W.page_h[t.id .. '|' .. tostring(sub or '')] = cy end
        end)
    end
    imgui.EndChild()
    imgui.PopStyleVar(1)
    imgui.PopStyleColor(#list)
    if not ok then error(err) end
end

-- the tools' bits on the main bar, left to right: each t.bar(dl, x, y, h, cy) returns the width it took
function W.bar(dl, x, y, h, cy)
    local total = 0
    for _, t in ipairs(W.list) do
        if t.bar then
            local ok, wx = pcall(t.bar, dl, x + total, y, h, cy)
            if ok and type(wx) == 'number' and wx > 0 then total = total + wx + S(6) end
            if not ok then noted(t, 'on the bar', wx) end
        end
    end
    return total
end

-- the tools' bits at the bar's right end (Sneak / Invisible): each t.bar_right(dl, right, y, h, cy) draws leftwards
function W.bar_right(dl, right, y, h, cy)
    local total = 0
    for _, t in ipairs(W.list) do
        if t.bar_right then
            local ok, wx = pcall(t.bar_right, dl, right - total, y, h, cy)
            if ok and type(wx) == 'number' and wx > 0 then total = total + wx + S(6) end
            if not ok then noted(t, 'on the bar', wx) end
        end
    end
    return total
end

-- each frame: tools that draw their own small windows (the mob info strip under the target window...)
function W.overlays(cfg)
    for _, t in ipairs(W.list) do
        if t.overlay then
            local ok, err = pcall(t.overlay, cfg)
            if not ok then noted(t, 'its window', err) end
        end
    end
end

-- omni's layout: a panel that drops down under the bar, its headings in two rows (places and content on top; you,
-- your gear and tools under), each heading's pages as sub-tabs, then the chosen page. Headings with nothing in them
-- yet stay hidden.
W.ROWS = {
    { 'Abyssea', 'Sea', 'Sky', 'Dynamis', 'HNMs', 'Ventures', 'Dailies', 'RoE', 'Codex', 'Quests' },
    { 'Character', 'Gear', 'Currency', 'Items', 'Combat', 'Tools', 'Options' },
}
-- where each tool sits: heading, order in it (a tool can say t.group / t.order itself)
W.PLACE = {
    currency = { 'Currency', 1 }, sparks = { 'Currency', 3 },
    sell = { 'Items', 1 }, loot = { 'Items', 2 }, pouches = { 'Items', 3 },
    damage = { 'Combat', 1 }, th = { 'Combat', 2 },
    jailers = { 'Sea', 2 }, sky = { 'Sky', 1 },
    pops = { 'HNMs', 1 }, abypops = { 'HNMs', 2 }, general = { 'Options', 1 },
    ventures = { 'Ventures', 1 }, vbattle = { 'Ventures', 2 },
    healer = { 'Tools', 1 }, multisend = { 'Tools', 2 }, translate = { 'Tools', 3 }, rolls = { 'Tools', 4 },
    talks = { 'Options', 2 }, jachat = { 'Options', 3 },
    quests = { 'Quests', 1 },
    trove_dailies = { 'Dailies', 1 }, adeptus = { 'Dailies', 2 }, trove_codex = { 'Codex', 1 }, trove_sea = { 'Sea', 1 },
    trove_profile = { 'Character', 1 }, trove_magic = { 'Character', 2 }, trove_points = { 'Currency', 2 },
    trove_vnm = { 'Ventures', 1.5 },
    abyssea = { 'Abyssea', 1 }, av = { 'Sea', 3 },
    craftbook = { 'Character', 3 },
    schbar = { 'Options', 4 }, fx = { 'Options', 5 },
    ultimates = { 'Gear', 1 }, pup = { 'Gear', 2 }, blu = { 'Gear', 3 },
}
local function place(t)
    local p = W.PLACE[t.id]
    return t.group or (p and p[1]) or 'Tools', t.order or (p and p[2]) or 50
end
-- the pages under each heading: { label, tool, sub }
local function pages_of(group)
    local list = {}
    for i, t in ipairs(W.list) do
        if not t.hidden then
            local g, o = place(t)
            if g == group then
                if t.subs then
                    for j, sname in ipairs(t.subs) do list[#list + 1] = { label = sname, tool = t, sub = sname, o = o + j / 100, i = i } end
                else
                    list[#list + 1] = { label = t.name, tool = t, o = o, i = i }
                end
            end
        end
    end
    table.sort(list, function (a, b) if a.o ~= b.o then return a.o < b.o end return a.i < b.i end)
    return list
end
-- find a tool's heading / page (for /oc tools <name>)
function W.goto_tool(cfg, t, sub)
    local g = place(t)
    cfg.tool_group = g
    cfg.tool_sub = cfg.tool_sub or {}
    cfg.tool_sub[g] = sub or (t.subs and t.subs[1]) or t.name
    cfg.tool = t.id
end

local function tab(dl, key, x, cy, label, on, font, size, bright)
    local tw = L.measure(label, font, size)
    local pad = S(8)
    local h = S(26)
    local pressed, _, hv = L.hit(key, x, cy - h / 2, tw + pad * 2, h)
    local col = on and P.accent or L.mix(bright and P.text or P.text2, P.text, hv)
    if hv > 0.01 and not on then dl:AddRectFilled({ x, cy - h / 2 }, { x + tw + pad * 2, cy + h / 2 }, u32(P.accent, 0.08 * hv), S(5)) end
    L.text_mid(dl, x + pad, cy, label, col, font, size)
    if on then
        local y2 = cy + h / 2 - S(1)
        dl:AddRectFilled({ x + 2, y2 - S(4) }, { x + tw + pad * 2 - 2, y2 + 1 }, u32(P.accent, 0.10))
        dl:AddLine({ x + pad - 2, y2 }, { x + pad + tw + 2, y2 }, u32(P.accent, 1), S(2))
        local mx = x + pad + tw / 2
        dl:AddQuadFilled({ mx, y2 - S(3) }, { mx + S(3), y2 }, { mx, y2 + S(3) }, { mx - S(3), y2 }, u32('#FFFFFF', 0.9))
    end
    return pressed, tw + pad * 2
end

function W.draw(cfg)
    W.anim = L.lerp(W.anim, W.open and 1 or 0, math.min(1, L.dt * 12))
    if W.anim < 0.02 then W.anim = 0 return false end
    local sw, sh = vana.ui.screen()
    if not sw or sw <= 0 then sw, sh = 1920, 1080 end
    local changed = false

    -- the headings that have pages
    local rows = {}
    for r, names in ipairs(W.ROWS) do
        rows[r] = {}
        for _, n in ipairs(names) do if #pages_of(n) > 0 then rows[r][#rows[r] + 1] = n end end
    end
    -- any heading a tool asked for that isn't in the rows: second row
    local known = {}
    for _, r in ipairs(W.ROWS) do for _, n in ipairs(r) do known[n] = true end end
    for _, t in ipairs(W.list) do
        local g = place(t)
        if not t.hidden and not known[g] then known[g] = true table.insert(rows[2], g) end
    end
    local group = cfg.tool_group
    local ok_group = false
    for _, r in ipairs(rows) do for _, n in ipairs(r) do if n == group then ok_group = true end end end
    if not ok_group then group = rows[2][1] or rows[1][1] cfg.tool_group = group end
    if not group then return false end

    -- under the bar, at its left
    local br = W.anchor
    local y0 = (br and (br[2] + br[4]) or S(36)) + S(6)
    local w = math.min(sw - S(16), S(cfg.tools_w or 860))
    -- centred under the bar's middle (else the screen's)
    local ccx = W.center_x or sw / 2
    local x0 = math.floor(math.max(S(8), math.min(sw - w - S(8), ccx - w / 2)))
    local full_h = math.min(sh - y0 - S(12), S(cfg.tools_h or 780))   -- 0.19.13: 780 (was 600) so Profile's 22 jobs fit without scrolling
    -- 1.2.13: as tall as the open page needs (learnt as it's drawn), up to the bottom of the screen - nothing cut off;
    -- a page taller than the screen scrolls
    do
        local cur_key = W.cur_key
        local need = cur_key and W.page_h[cur_key]
        -- (a page that fills whatever room it's given - a list in a child that takes the rest - measures as exactly that
        -- room: it keeps the usual size rather than growing a little every frame)
        if need and W.cur_bh and math.abs(need - W.cur_bh) <= S(8) then need = nil end
        if need then
            local want = (W.cur_top or S(116)) + need + S(26)
            local target = math.min(sh - y0 - S(12), math.max(S(260), want))
            -- (eased, so it doesn't jump while a page settles)
            W.fit_h = W.fit_h and (W.fit_h + (target - W.fit_h) * 0.35) or target
            if math.abs(W.fit_h - target) < 1 then W.fit_h = target end
            full_h = W.fit_h
        end
    end
    local e = 1 - (1 - W.anim) ^ 3
    local h = math.max(S(20), full_h * e)
    imgui.SetNextWindowPos({ x0, y0 }, 1)
    imgui.SetNextWindowSize({ w, h }, 1)
    local saved = L.alpha
    L.alpha = W.anim
    if imgui.Begin('##omnicore_tools', nil, 1 + 2 + 8 + 16 + 32 + 128 + 256 + 65536) then
        local dl = imgui.GetWindowDrawList()
        local x, y = imgui.GetWindowPos()
        dl:PushClipRect({ x - S(16), y - S(16) }, { x + w + S(16), y + h + S(16) }, false)
        local ok, err = pcall(function ()
            L.shadow(dl, x, y, w, h, S(10), 1.2)
            L.panel(dl, x, y, w, h, S(10), 0.6)
            if e < 0.6 then return end
            -- row 1: OMNI and the place headings; X at the right
            local cy1 = y + S(22)
            L.text_mid(dl, x + S(16), cy1, 'O M N I', P.accent, F.semi, 15)
            local tx = x + S(16) + L.measure('O M N I', F.semi, 15) + S(18)
            for _, n in ipairs(rows[1]) do
                local pressed, tw = tab(dl, '##oct_g1' .. n, tx, cy1, n, n == group, F.semi, 14, true)
                if pressed then cfg.tool_group = n group = n changed = true end
                tx = tx + tw + S(4)
            end
            local b = S(22)
            local cp, _, chv = L.hit('##oc_tools_close', x + w - S(12) - b, cy1 - b / 2, b, b)
            L.icon(dl, x + w - S(12) - b / 2, cy1, 'xmark', L.mix(P.dim, P.danger, chv), 13)
            if cp then W.open = false end
            -- a thin line, then row 2: you, your gear, tools
            dl:AddRectFilled({ x + S(14), y + S(40) }, { x + w - S(14), y + S(41) }, u32(P.accent, 0.18))
            local cy2 = y + S(56)
            tx = x + S(12)
            for _, n in ipairs(rows[2]) do
                local pressed, tw = tab(dl, '##oct_g2' .. n, tx, cy2, n, n == group, F.semi, 14, false)
                if pressed then cfg.tool_group = n group = n changed = true end
                tx = tx + tw + S(4)
            end
            dl:AddRectFilled({ x + S(14), y + S(72) }, { x + w - S(14), y + S(73) }, u32(P.accent, 0.40))

            -- the heading's pages as sub-tabs
            local pages = pages_of(group)
            cfg.tool_sub = cfg.tool_sub or {}
            local cur = nil
            for _, pg in ipairs(pages) do if pg.label == cfg.tool_sub[group] then cur = pg end end
            cur = cur or pages[1]
            local top = y + S(80)
            if #pages > 1 then
                local cy3 = y + S(94)
                tx = x + S(16)
                for _, pg in ipairs(pages) do
                    local pressed, tw = tab(dl, '##oct_s' .. group .. pg.label, tx, cy3, pg.label, pg == cur, F.text, 13, false)
                    if pressed then cfg.tool_sub[group] = pg.label cur = pg changed = true end
                    tx = tx + tw + S(2)
                end
                dl:AddRectFilled({ x + S(16), y + S(108) }, { x + w - S(16), y + S(109) }, u32(P.line, 1))
                top = y + S(116)
            end
            if not cur then return end
            cfg.tool = cur.tool.id
            if cur.tool.widgets then
                local key = cur.tool.id .. '|' .. tostring(cur.sub or '')
                if W.cur_key ~= key then W.cur_key = key W.fit_h = nil end
                W.cur_top = top - y
            else
                W.cur_key = nil W.fit_h = nil
            end
            local bx, by = x + S(16), top
            local bw, bh = w - S(32), y + h - S(12) - top
            local okd, e2
            W.cur_bh = bh
            if cur.tool.widgets then
                okd, e2 = pcall(W.widget_page, cur.tool, bx, by, bw, bh, cfg, cur.sub)
            else
                okd, e2 = pcall(cur.tool.draw, dl, bx, by, bw, bh, cfg, cur.sub)
            end
            if not okd then
                L.text(dl, bx, by + S(8), 'This page hit an error: ' .. tostring(e2), P.danger, F.text, 12)
                noted(cur.tool, 'its page', e2)
            end
        end)
        dl:PopClipRect()
        if not ok then vana.log('omnicore tools: ' .. tostring(err)) end
    end
    imgui.End()
    L.alpha = saved
    return changed
end

return W
