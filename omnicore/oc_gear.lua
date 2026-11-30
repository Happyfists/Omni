--[[
Omni Core - oc_gear.lua: the Gear & Bags panel (replaces parts 7 + 8 of the author's screen).

  (0.8.9: one compact panel - the grid, gil and the inventory as dots; every bag on hover)
  +------------------------------------------------------------+
  | GEAR & BAGS                                     (drag here)|
  | [main][sub ][rng ][ammo]   (coin) 1,579,102                |
  | [head][neck][ear1][ear2]   +12,340 this session  4.1k/h    |
  | [body][hand][rng1][rng2]   Inventory  ======----  14/60    |
  | [back][wst ][legs][feet]   Satchel    ==--------   8/80 ...|
  +------------------------------------------------------------+

  - Gear: the game's 4x4 layout with the item icons. Hover = name; click a slot = a list of every item in your
    inventory and wardrobes that fits that slot for your main job and level; click one to /equip it, or Remove.
  - Gil tracker: gil now, how much was gained/lost since login (or the last reset) and the rate per hour.
  - Bag bars: every bag you have (inventory, satchel, sack, case, wardrobes), filling cyan -> amber -> red.
--]]

local L = require('oc_look')
local imgui = vana.imgui
local ffi = require('ffi')
local OC_RELEASE_T = require('ffi').typeof('unsigned long (__stdcall *)(void*)')   -- (made once: see oc_chat)
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local G = {}

-------------------------------------------------------------------------------
-- The game's equipment slots, in the Equipment window's 4x4 order
-------------------------------------------------------------------------------

-- slot id (vana.game.equipment index, item.slots bit), /equip name, short label
local SLOT = {
    [0] = { 'main', 'Main' }, [1] = { 'sub', 'Sub' }, [2] = { 'range', 'Range' }, [3] = { 'ammo', 'Ammo' },
    [4] = { 'head', 'Head' }, [5] = { 'body', 'Body' }, [6] = { 'hands', 'Hands' }, [7] = { 'legs', 'Legs' },
    [8] = { 'feet', 'Feet' }, [9] = { 'neck', 'Neck' }, [10] = { 'waist', 'Waist' }, [11] = { 'ear1', 'Ear 1' },
    [12] = { 'ear2', 'Ear 2' }, [13] = { 'ring1', 'Ring 1' }, [14] = { 'ring2', 'Ring 2' }, [15] = { 'back', 'Back' },
}
local GRID = { 0, 1, 2, 3, 4, 9, 11, 12, 5, 6, 13, 14, 15, 10, 7, 8 }

-- bags you can /equip from (inventory + wardrobes), and every bag that gets a bar
local EQUIP_BAGS = { 0, 8, 10, 11, 12, 13, 14, 15, 16 }
local BAGS = {
    { 0, 'Inventory' }, { 5, 'Satchel' }, { 6, 'Sack' }, { 7, 'Case' },
    { 8, 'Wardrobe' }, { 10, 'Wardrobe 2' }, { 11, 'Wardrobe 3' }, { 12, 'Wardrobe 4' },
    { 13, 'Wardrobe 5' }, { 14, 'Wardrobe 6' }, { 15, 'Wardrobe 7' }, { 16, 'Wardrobe 8' },
}

local function commas(n)
    local neg = n < 0
    local s = tostring(math.floor(math.abs(n)))
    local out = s:reverse():gsub('(%d%d%d)', '%1,'):reverse()
    if out:sub(1, 1) == ',' then out = out:sub(2) end
    return (neg and '-' or '') .. out
end

local function short(n)
    local a = math.abs(n)
    local s
    if a >= 1e6 then s = string.format('%.1fm', a / 1e6)
    elseif a >= 1e4 then s = string.format('%.0fk', a / 1e3)
    elseif a >= 1e3 then s = string.format('%.1fk', a / 1e3)
    else s = tostring(math.floor(a)) end
    return (n < 0 and '-' or '+') .. s
end

-------------------------------------------------------------------------------
-- Item icons (the game's own, from its DATs) as textures, made once per item id
-------------------------------------------------------------------------------

pcall(ffi.cdef, 'long __stdcall D3DXCreateTextureFromFileInMemory(void* device, const void* data, uint32_t size, void** texture);')
local icons = { tex = {}, holders = {}, failed = {}, device = nil }

local function icon_tex(id)
    if id == nil or id == 0 or id == 65535 then return nil end
    local t = icons.tex[id]
    if t ~= nil or icons.failed[id] then return t end
    icons.failed[id] = true -- (until it's made: one try per item)
    if icons.device == nil then
        local ok, dev = pcall(function (...) return vana.ashita.object(...) end, 'device')
        icons.device = ok and dev or nil
        if icons.device == nil then icons.failed[id] = nil return nil end
    end
    local ok, bytes = pcall(function (...) return vana.ashita.item_icon(...) end, id)
    if not ok or bytes == nil or #bytes == 0 then return nil end
    local holder = ffi.new('void*[1]')
    local made, hr = pcall(function ()
        return ffi.C.D3DXCreateTextureFromFileInMemory(ffi.cast('void*', icons.device), bytes, #bytes, holder)
    end)
    if made and hr == 0 and holder[0] ~= nil then
        icons.holders[id] = holder
        icons.tex[id] = holder[0]
        icons.failed[id] = nil
        return holder[0]
    end
    return nil
end

function G.release()
    for id, holder in pairs(icons.holders) do
        if holder[0] ~= nil then
            pcall(function ()
                local vtable = ffi.cast('void***', holder[0])[0]
                ffi.cast(OC_RELEASE_T, vtable[2])(holder[0])
            end)
            holder[0] = nil
        end
    end
    icons.tex, icons.holders, icons.failed = {}, {}, {}
end

-------------------------------------------------------------------------------
-- Reading the game (twice a second)
-------------------------------------------------------------------------------

local st = {
    next_read = 0,
    equipped = {},      -- [slot] = item id or nil
    bags = {},          -- { { name, used, max }, ... } for the bags you have
    gil = nil,
    gil_start = nil, gil_start_t = nil,
    pos = nil, drag = nil, rect = nil,
    swap = nil,         -- { slot, x, y, items, scroll } while the swap list is open
}
G.st = st

local function item_row(id)
    if id == nil or id == 0 then return nil end
    local ok, row = pcall(function () return vana.gamedata.items[id] end)
    return ok and row or nil
end

local function bag(id)
    local ok, c = pcall(vana.game.container, id)
    if ok and c and c.capacity and c.capacity > 1 then return c end
    return nil
end

local function read()
    -- equipped gear
    local eq = {}
    local ok, e = pcall(vana.game.equipment)
    if ok and e then
        for slot = 0, 15 do
            local s = e[slot]
            if s and s.index and s.index ~= 0 then
                local c = bag(s.container or 0)
                local it = c and c[s.index]
                if it and it.id and it.id ~= 0 and it.id ~= 65535 then eq[slot] = it.id end
            end
        end
    end
    st.equipped = eq
    -- bags
    local list = {}
    for _, b in ipairs(BAGS) do
        local c = bag(b[1])
        if c then
            local used = 0
            for i = 1, c.capacity - 1 do
                local it = c[i]
                if it and it.id and it.id ~= 0 and it.id ~= 65535 then used = used + 1 end
            end
            list[#list + 1] = { b[2], used, c.capacity - 1 }
        end
    end
    st.bags = list
    -- gil
    local pok, p = pcall(vana.game.player)
    if pok and p and p.gil then
        st.gil = p.gil
        if st.gil_start == nil then st.gil_start, st.gil_start_t = p.gil, os.time() end
    end
end

function G.reset_gil()
    st.gil_start, st.gil_start_t = st.gil, os.time()
end

-------------------------------------------------------------------------------
-- The swap list: items in the equip bags that fit this slot for the main job and level
-------------------------------------------------------------------------------

local function fits(row, slot, job, level)
    if row == nil or row.slots == nil or row.slots == 0 then return false end
    if math.floor(row.slots / (2 ^ slot)) % 2 == 0 then return false end
    if level and row.level and row.level > level then return false end
    if job and row.job_ids then
        local any = false
        for _, j in ipairs(row.job_ids) do
            if j == job then any = true break end
        end
        if not any and #row.job_ids > 0 then return false end
    end
    return true
end

local function build_list(slot)
    local pok, p = pcall(vana.game.player)
    local job = pok and p and p.main_job or nil
    local level = pok and p and p.main_job_level or nil
    local seen, items = {}, {}
    for _, b in ipairs(EQUIP_BAGS) do
        local c = bag(b)
        if c then
            for i = 1, c.capacity - 1 do
                local it = c[i]
                if it and it.id and it.id ~= 0 and it.id ~= 65535 and not seen[it.id] then
                    local row = item_row(it.id)
                    if fits(row, slot, job, level) then
                        seen[it.id] = true
                        items[#items + 1] = { id = it.id, name = row.name, level = row.level or 0, worn = st.equipped[slot] == it.id }
                    end
                end
            end
        end
    end
    table.sort(items, function (a, b)
        if a.worn ~= b.worn then return a.worn end
        if a.level ~= b.level then return a.level > b.level end
        return a.name < b.name
    end)
    return items
end

local function equip(slot, name)
    local line = name and string.format('/equip %s "%s"', SLOT[slot][1], name) or ('/equip ' .. SLOT[slot][1])
    local ok, err = pcall(vana.chat.run, vana.encoding and vana.encoding.to_shift_jis and vana.encoding.to_shift_jis(line) or line)
    if not ok then vana.log('omnicore equip: ' .. tostring(err)) end
    st.next_read = 0 -- read again soon
end

-------------------------------------------------------------------------------
-- Drawing
-------------------------------------------------------------------------------

local function slot_cell(dl, x, y, cs, slot)
    local id = st.equipped[slot]
    local key = '##oc_slot' .. slot
    local pressed, hovered, hv = L.hit(key, x, y, cs, cs)
    local open = st.swap and st.swap.slot == slot
    local r = S(6)
    dl:AddRectFilled({ x, y }, { x + cs, y + cs }, u32(P.well, 0.9), r)
    if open then
        dl:AddRectFilled({ x, y }, { x + cs, y + cs }, u32(P.accent, 0.18), r)
    elseif hv > 0.01 then
        dl:AddRectFilled({ x, y }, { x + cs, y + cs }, u32(P.accent, 0.10 * hv), r)
    end
    local tex = icon_tex(id)
    if tex then
        local pad = S(4)
        dl:AddImage(tex, { x + pad, y + pad }, { x + cs - pad, y + cs - pad }, { 0, 0 }, { 1, 1 }, u32('#FFFFFF', 1))
    elseif id then
        local row = item_row(id)
        L.text_center(dl, x, y + cs / 2, cs, (row and row.name or '?'):sub(1, 4), P.text2, F.text, 11)
    else
        L.text_center(dl, x, y + cs / 2, cs, SLOT[slot][2], P.faint, F.text, 11)
    end
    dl:AddRect({ x, y }, { x + cs, y + cs }, u32(open and P.accent or L.mix(P.line, P.accent, hv), open and 0.9 or 1), r, 240, 1)
    if hovered and not open then
        local row = item_row(id)
        L.tooltip(SLOT[slot][2] .. ': ' .. (row and row.name or 'empty') .. '\nClick to swap')
    end
    return pressed
end

local function bag_bar(dl, x, y, w, name, used, max)
    local h = S(18)
    local frac = max > 0 and used / max or 0
    local c1, c2 = P.accent, P.accent2
    if used >= max then c1, c2 = P.danger, '#FF8A9A'
    elseif frac >= 0.75 then c1, c2 = P.warn, P.gold2 end
    local nw = S(84)
    L.text_mid(dl, x, y + h / 2, name, P.text2, F.text, 13)
    local cnt = used .. '/' .. max
    local cw = S(46)
    local bx, bw = x + nw, w - nw - cw - S(6)
    L.track(dl, bx, y + h / 2 - S(4), bw, S(8), frac, c1, c2)
    local tw = L.measure(cnt, F.semi, 13)
    L.text_mid(dl, x + w - tw, y + h / 2, cnt, used >= max and P.danger or P.text, F.semi, 13)
    return h
end

local function draw_swap(cfg)
    local sw = st.swap
    if sw == nil then return end
    local rows = sw.items
    local row_h = S(30)
    local shown = math.min(10, #rows + 1)
    local w = S(300)
    local h = S(40) + shown * row_h + S(10)
    local sw_, sh_ = vana.ui.screen()
    local x = math.max(S(4), math.min(sw_ - w - S(4), sw.x - w - S(8)))
    local y = math.max(S(4), math.min(sh_ - h - S(4), sw.y - h / 2))
    imgui.SetNextWindowPos({ x, y }, 1)
    imgui.SetNextWindowSize({ w, h }, 1)
    if imgui.Begin('##omnicore_swap', nil, 1 + 2 + 8 + 16 + 32 + 128 + 256) then
        local dl = imgui.GetWindowDrawList()
        local m = S(16)
        dl:PushClipRect({ x - m, y - m }, { x + w + m, y + h + m }, false)
        local ok, err = pcall(function ()
            sw.hovered = imgui.IsWindowHovered()
            L.shadow(dl, x, y, w, h, S(10), 1.4)
            L.panel(dl, x, y, w, h, S(10), 0.6)
            L.text(dl, x + S(14), y + S(10), SLOT[sw.slot][2]:upper(), P.accent, F.semi, 15)
            local n = #rows .. (#rows == 1 and ' item' or ' items')
            L.text(dl, x + w - S(14) - L.measure(n, F.text, 13), y + S(12), n, P.dim, F.text, 13)
            -- the mouse wheel scrolls the list
            local io = imgui.GetIO()
            if sw.hovered and io and io.MouseWheel and io.MouseWheel ~= 0 then
                sw.scroll = math.max(0, math.min(math.max(0, #rows + 1 - shown), sw.scroll - (io.MouseWheel > 0 and 1 or -1)))
            end
            local yy = y + S(38)
            for i = 1, shown do
                local k = sw.scroll + i -- 1..#rows = items, #rows + 1 = Remove
                local it = rows[k]
                if k > #rows + 1 then break end
                local rx, rw = x + S(8), w - S(16)
                local pressed, _, hv = L.hit('##oc_sw' .. i, rx, yy, rw, row_h - S(2))
                if hv > 0.01 then dl:AddRectFilled({ rx, yy }, { rx + rw, yy + row_h - S(2) }, u32(P.accent, 0.12 * hv), S(5)) end
                if it then
                    local tex = icon_tex(it.id)
                    local is = row_h - S(6)
                    if tex then dl:AddImage(tex, { rx + S(3), yy + S(2) }, { rx + S(3) + is, yy + S(2) + is }, { 0, 0 }, { 1, 1 }, u32('#FFFFFF', 1)) end
                    L.text_mid(dl, rx + is + S(10), yy + (row_h - S(2)) / 2, it.name, it.worn and P.accent or P.text, it.worn and F.semi or F.text, 14)
                    local lv = 'Lv' .. it.level
                    L.text_mid(dl, rx + rw - S(6) - L.measure(lv, F.text, 12), yy + (row_h - S(2)) / 2, lv, P.dim, F.text, 12)
                    if pressed then
                        if not it.worn then equip(sw.slot, it.name) end
                        st.swap = nil
                    end
                else
                    L.text_mid(dl, rx + S(10), yy + (row_h - S(2)) / 2, 'Remove (leave the slot empty)', P.danger, F.text, 14)
                    if pressed then
                        equip(sw.slot, nil)
                        st.swap = nil
                    end
                end
                yy = yy + row_h
            end
            if #rows == 0 then
                L.text(dl, x + S(14), y + h - S(20), 'Nothing else fits this slot for your job.', P.dim, F.text, 12)
            end
        end)
        dl:PopClipRect()
        if not ok then vana.log('omnicore swap: ' .. tostring(err)) end
    end
    imgui.End()
    -- a click anywhere else, or Escape, closes it
    if st.swap and st.swap.opened_at ~= L.t then
        if (imgui.IsMouseClicked(0) and not st.swap.hovered) or imgui.IsKeyPressed(526) then
            st.just_closed = { slot = st.swap.slot, t = L.t }
            st.swap = nil
        end
    end
end

-- returns true when the panel was moved (the caller saves)
function G.draw(cfg)
    if L.t >= st.next_read then
        st.next_read = L.t + 0.5
        read()
    end
    local sw, sh = vana.ui.screen()
    if not sw or sw <= 0 then sw, sh = 1920, 1080 end

    -- one compact panel: the gear grid on the left; gil, the inventory count and its slots as dots on the right
    -- docked: the chat windows' height, beside the chat (G.anchor = the chat's x, y, w, h); else its own size
    local A = cfg.gear_dock ~= false and G.anchor or nil
    local pad = S(8)
    local grip = S(12)            -- a slim strip at the top to drag it by
    local gap = S(3)
    local total_h = A and A[4] or (S(12) + S(38) * 4 + S(9) + S(10))
    local inner = total_h - grip - pad
    local cs = math.floor((inner - gap * 3) / 4) -- a gear cell
    local grid_w = cs * 4 + gap * 3
    local grid_h = cs * 4 + gap * 3
    local inv = st.bags[1]
    local cap = inv and inv[3] or 80
    local cols, rows = 5, 8
    local dgap = S(2)
    local dot = math.max(S(5), math.floor((inner - S(40) - dgap * (rows - 1)) / rows)) -- the inventory squares
    local blocks = math.max(1, math.ceil(cap / (cols * rows)))
    local block_w = cols * dot + (cols - 1) * dgap
    local dots_w = blocks * block_w + (blocks - 1) * S(10)
    local dots_h = rows * dot + (rows - 1) * dgap
    local side_w = math.max(dots_w, S(120))
    local top_h = S(40)           -- gil + count above the squares
    local w = pad + grid_w + S(14) + side_w + pad
    local h = A and total_h or (grip + math.max(grid_h, top_h + dots_h) + pad)
    local moved = false

    if st.pos then
        imgui.SetNextWindowPos(st.pos, 1)
        st.pos = nil
    elseif A then
        imgui.SetNextWindowPos({ math.min(sw - w, A[1] + A[3] + S(8)), A[2] }, 1)
    else
        local x = cfg.gear_x >= 0 and cfg.gear_x or (sw - w - S(20))
        local y = cfg.gear_y >= 0 and cfg.gear_y or (sh - h - S(70))
        imgui.SetNextWindowPos({ math.max(0, math.min(sw - w, x)), math.max(0, math.min(sh - h, y)) }, 1)
    end
    imgui.SetNextWindowSize({ w, h }, 1)
    if imgui.Begin('##omnicore_gear', nil, 1 + 2 + 8 + 16 + 32 + 128 + 256 + 65536) then
        local dl = imgui.GetWindowDrawList()
        local x, y = imgui.GetWindowPos()
        st.rect = { x, y, w, h }
        local m = S(16)
        dl:PushClipRect({ x - m, y - m }, { x + w + m, y + h + m }, false)
        local ok, err = pcall(function ()
            -- the same glass as the chat windows: see-through at the top, darker at the bottom, brighter under the mouse
            local hov = imgui.IsWindowHovered()
            st.hv = L.lerp(st.hv or 0, hov and 1 or 0, math.min(1, L.dt * 8))
            local lit = st.hv
            local base = (cfg.chat_panel or 80) / 100
            local a_top, a_bot = base * (0.25 + 0.45 * lit), base * (0.75 + 0.25 * lit)
            local r = S(8)
            dl:AddRectFilled({ x, y }, { x + w, y + h }, u32(P.glass, a_top), r)
            dl:AddRectFilledMultiColor({ x, y + r }, { x + w, y + h - r }, u32(P.glass, 0), u32(P.glass, 0),
                u32(P.glass, a_bot - a_top), u32(P.glass, a_bot - a_top))
            dl:AddRect({ x, y }, { x + w, y + h }, u32(P.edge, 0.25 + 0.6 * lit), r, 240, 1)

            -- the grip: a slim strip with three dots in the middle (drag to move unless locked)
            imgui.SetCursorScreenPos({ x, y })
            imgui.InvisibleButton('##oc_gear_grip', { w, grip })
            local ghv = imgui.IsItemHovered() or imgui.IsItemActive()
            local gact = imgui.IsItemActive()
            local mx, my = imgui.GetMousePos()
            if gact and not cfg.gear_locked then
                if st.drag == nil then st.drag = { mx = mx, my = my, x = x, y = y } end
                local d = st.drag
                st.pos = { math.max(0, math.min(sw - w, d.x + mx - d.mx)), math.max(0, math.min(sh - h, d.y + my - d.my)) }
            end
            if imgui.IsItemDeactivated() and st.drag then
                cfg.gear_dock = false -- (moved by hand: it stays where it's put)
                cfg.gear_x = math.floor(math.max(0, math.min(sw - w, st.drag.x + mx - st.drag.mx)))
                cfg.gear_y = math.floor(math.max(0, math.min(sh - h, st.drag.y + my - st.drag.my)))
                st.drag = nil
                moved = true
            end
            for i = -1, 1 do
                dl:AddCircleFilled({ x + w / 2 + i * S(6), y + grip / 2 + S(1) }, S(1.5), u32(ghv and P.accent or P.faint, 1), 8)
            end

            -- gear grid
            local gx, gy = x + pad, y + grip
            for i, slot in ipairs(GRID) do
                local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
                local cx, cy = gx + col * (cs + gap), gy + row * (cs + gap)
                if slot_cell(dl, cx, cy, cs, slot) then
                    local jc = st.just_closed
                    if st.swap and st.swap.slot == slot then
                        st.swap = nil
                    elseif jc and jc.slot == slot and L.t - jc.t < 0.6 then
                        st.just_closed = nil -- (the press closed this slot's list: the click was to close it)
                    else
                        st.swap = { slot = slot, x = x, y = cy + cs / 2, items = build_list(slot), scroll = 0, opened_at = L.t }
                    end
                end
            end

            -- right side
            local sx = gx + grid_w + S(14)
            local sy = gy
            local right = sx + side_w
            -- gil: the amount right-aligned with a coin; the session's change under it (click to start counting again)
            if cfg.show_giltrack ~= false and st.gil then
                local gs = commas(st.gil)
                local gw = L.measure(gs, F.semi, 17)
                L.text_mid(dl, right - gw - S(20), sy + S(9), gs, P.gold2, F.semi, 17)
                L.icon(dl, right - S(8), sy + S(9), 'coins', P.gold, 13)
                local delta = st.gil - (st.gil_start or st.gil)
                local secs = os.time() - (st.gil_start_t or os.time())
                if delta ~= 0 then
                    local col = delta > 0 and P.ok or P.danger
                    local line = short(delta) .. (secs >= 60 and ('  ' .. short(delta / (secs / 3600)) .. '/h') or '')
                    local lw = L.measure(line, F.text, 11)
                    L.text_mid(dl, right - lw, sy + S(24), line, col, F.text, 11)
                end
                imgui.SetCursorScreenPos({ sx, sy })
                if imgui.InvisibleButton('##oc_gil_reset', { side_w, S(30) }) then G.reset_gil() end
                if imgui.IsItemHovered() then
                    local mins = math.floor(secs / 60)
                    L.tooltip(string.format('Gil: %s\n%s since %s (%dh %02dm)\nClick to start counting again', gs,
                        delta >= 0 and ('+' .. commas(delta)) or ('-' .. commas(-delta)),
                        os.date('%H:%M', st.gil_start_t or os.time()), math.floor(mins / 60), mins % 60))
                end
            end
            -- the inventory: used / max over the dots
            local used = inv and inv[2] or 0
            local frac = cap > 0 and used / cap or 0
            local ccol = used >= cap and P.danger or (frac >= 0.9 and P.warn or P.text)
            local cnt = used .. '/' .. cap
            local cw = L.measure(cnt, F.semi, 15)
            local dy0 = y + h - pad - dots_h
            L.text_mid(dl, right - cw, dy0 - S(10), cnt, ccol, F.semi, 15)
            L.icon(dl, right - cw - S(12), dy0 - S(10), 'box-open', P.dim, 11)
            -- the squares: one per slot, filled cyan where something is (amber / red as it fills up)
            local fill = used >= cap and P.danger or (frac >= 0.9 and P.warn or P.accent)
            local dx0 = right - dots_w
            for i = 0, cap - 1 do
                local blk = math.floor(i / (cols * rows))
                local k = i % (cols * rows)
                local r, c = math.floor(k / cols), k % cols
                local px = dx0 + blk * (block_w + S(10)) + c * (dot + dgap) + dot / 2
                local py = dy0 + r * (dot + dgap) + dot / 2
                -- (squares, the author: not circles)
                local h2 = dot / 2
                local q0, q1 = { px - h2, py - h2 }, { px + h2, py + h2 }
                if i < used then
                    dl:AddRectFilled(q0, q1, u32(fill, 0.95), S(1.5))
                    dl:AddRectFilled(q0, { px + h2, py - h2 + dot * 0.35 }, u32('#FFFFFF', 0.18), S(1.5)) -- (a sheen on top)
                else
                    dl:AddRectFilled(q0, q1, u32(P.well, 0.9), S(1.5))
                    dl:AddRect(q0, q1, u32(P.line, 1), S(1.5), 240, 1)
                end
            end
            -- hovering the dots: every bag
            imgui.SetCursorScreenPos({ dx0, dy0 - S(18) })
            imgui.InvisibleButton('##oc_bags_tip', { dots_w, dots_h + S(18) })
            if imgui.IsItemHovered() then
                local t = {}
                for _, b in ipairs(st.bags) do t[#t + 1] = string.format('%-11s %d/%d', b[1], b[2], b[3]) end
                L.tooltip(table.concat(t, '\n'))
            end
        end)
        dl:PopClipRect()
        if not ok then
            st.err = st.err or -100
            if L.t - st.err > 10 then
                st.err = L.t
                vana.log('omnicore gear: ' .. tostring(err))
                print('[Omni Core] gear error: ' .. tostring(err))
            end
        end
    end
    imgui.End()
    draw_swap(cfg)
    return moved
end

return G
