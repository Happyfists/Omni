--[[
Omni Core - oc_compass.lua: the fancy compass (replaces part 4's compass ring). the author: "change the compass to a fancy
compass and float it on top of the map so they occupy the same space".

A crystal ring drawn over the minimap (right edge, middle, where the author's map is): the map shows through its middle.
  - N (gold, with a diamond), E / S / W and the corners, 72 ticks round the ring.
  - A soft cyan cone from the middle: where your camera is looking.
  - A cyan chevron on the ring: the way you are facing.
  - Party members as dots (inside the range), or as small marks on the ring's edge when they are further away.
  - Your target: a pink diamond on the ring's edge pointing at it, with its distance.
  - North-up by default (to match the map); "turns with the camera" spins the ring instead, like the game's compass.
It takes no clicks (the map under it keeps working); /oc compass edit lets you drag it, its size is in /oc.
The game's own compass is hidden while it's on (VanaCore's compass.hide, put back after).
--]]

local L = require('oc_look')
local imgui = vana.imgui
local ffi = require('ffi')
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local K = {}
local atan2 = math.atan2 or function (y, x) return math.atan(y, x) end

-------------------------------------------------------------------------------
-- The camera's direction, from the game's view matrix (Direct3D 8 GetTransform, vtable slot 38)
-------------------------------------------------------------------------------

pcall(ffi.cdef, [[
    typedef struct { float m[16]; } oc_matrix;
    typedef long (__stdcall *oc_gettransform)(void*, int, oc_matrix*);
]])
local VIEW = { ok = false }
pcall(function () VIEW.V = ffi.new('oc_matrix') end)

-- the camera's looking direction on the map plane as an angle (radians, 0 = east, pi/2 = north), or nil
local function camera_angle()
    if VIEW.V == nil then return nil end
    local ok, ang = pcall(function ()
        local dev = vana.ashita.object('device')
        if dev == nil then return nil end
        local vt = ffi.cast('void***', dev)[0]
        local get = ffi.cast('oc_gettransform', vt[38])
        if get(dev, 2, VIEW.V) ~= 0 then return nil end
        local m = VIEW.V.m
        -- the view's forward axis in the world (x = the map's east, z = the map's north)
        local fx, fz = m[2], m[10]
        if math.abs(fx) + math.abs(fz) < 1e-4 then return nil end
        return atan2(fz, fx)
    end)
    return ok and ang or nil
end

-------------------------------------------------------------------------------
-- Who is where (party members found by id among the player entities, every 2 s)
-------------------------------------------------------------------------------

local st = { next_scan = 0, index_of = {}, edit = false, drag = nil, pos = nil }
K.st = st

local function entity(i)
    local ok, e = pcall(vana.game.entity, i)
    return ok and e or nil
end

-- monsters near you: the NPC range (0 - 0x3FF) looked through 128 at a time, the living monsters kept
local mobs = { list = {}, next = {}, at = 0 }
local function scan_mobs()
    local from = mobs.at
    for i = from, math.min(from + 127, 0x3FF) do
        local e = entity(i)
        if e and e.is_monster and (e.hpp or 0) > 0 and e.x and (e.render_flags == nil or e.render_flags ~= 0) then
            mobs.next[#mobs.next + 1] = i
        end
    end
    mobs.at = from + 128
    if mobs.at > 0x3FF then
        mobs.list, mobs.next, mobs.at = mobs.next, {}, 0
    end
end
K.mobs = mobs

local function scan(party)
    local want = {}
    for i = 1, 18 do
        local m = party.members[i]
        if m and m.active and m.id and m.id ~= 0 then want[m.id] = true end
    end
    local found = {}
    for i = 0x400, 0x8FF do
        local e = entity(i)
        if e and e.id and want[e.id] then found[e.id] = i end
    end
    st.index_of = found
end

-------------------------------------------------------------------------------
-- Drawing
-------------------------------------------------------------------------------

local NAMES = { { 'N', 90 }, { 'E', 0 }, { 'S', -90 }, { 'W', 180 } }

-- the ring's angle on screen for a world bearing (radians, 0 = east, pi/2 = north), with `up` the bearing drawn at the top
local function screen_pos(cx, cy, r, bearing, up)
    local a = bearing - up + math.pi / 2 -- (up drawn at 12 o'clock)
    return cx + math.cos(a) * r, cy - math.sin(a) * r
end

function K.draw(cfg)
    local sw, sh = vana.ui.screen()
    if not sw or sw <= 0 then sw, sh = 1920, 1080 end
    local k = L.scale
    local R = S(cfg.compass_size / 2)
    local band = S(14)
    local size = R * 2 + S(50) -- (1.2.1: room under the ring for the map square)
    local cx = cfg.compass_x >= 0 and S(cfg.compass_x) or (sw - S(106))
    local cy = cfg.compass_y >= 0 and S(cfg.compass_y) or S(531)
    -- docked: above the left chat window (the battle log), in the screen's left corner
    if cfg.compass_left and K.anchor and cfg.compass_x < 0 then
        cx = K.anchor[1] + R + S(14)
        cy = K.anchor[2] - R - S(16)
    end
    if st.pos then cx, cy = st.pos[1], st.pos[2] end
    local moved = false

    -- what we need: me, the camera, the party, the target
    local party = nil
    pcall(function () party = vana.game.party() end)
    if party and L.t >= st.next_scan then
        st.next_scan = L.t + 2
        pcall(scan, party)
    end
    local me_id = party and party.members and party.members[1] and party.members[1].id
    local me = me_id and st.index_of[me_id] and entity(st.index_of[me_id]) or nil
    K.me_pos = (me and me.x) and { x = me.x, y = me.y } or nil
    local cam = camera_angle()
    local facing = me and me.heading and -me.heading or nil -- (the game's heading turns clockwise from east)
    local up = math.pi / 2 -- north at the top
    if cfg.compass_turn and cam then up = cam end

    local flags = 1 + 2 + 8 + 16 + 32 + 128 + 256 + 4096 + 65536
    if not st.edit then flags = flags + 512 end -- NoMouseInputs: clicks go through to the map
    imgui.SetNextWindowPos({ cx - size / 2, cy - size / 2 }, 1)
    imgui.SetNextWindowSize({ size, size }, 1)
    if imgui.Begin('##omnicore_compass', nil, flags) then
        local dl = imgui.GetWindowDrawList()
        local ok, err = pcall(function ()
            -- edit mode: the whole thing can be dragged
            if st.edit then
                imgui.SetCursorScreenPos({ cx - size / 2, cy - size / 2 })
                imgui.InvisibleButton('##oc_compass_drag', { size, size })
                local mx, my = imgui.GetMousePos()
                if imgui.IsItemActive() then
                    if st.drag == nil then st.drag = { mx = mx, my = my, x = cx, y = cy } end
                    st.pos = { st.drag.x + mx - st.drag.mx, st.drag.y + my - st.drag.my }
                end
                if imgui.IsItemDeactivated() and st.drag then
                    cfg.compass_x = math.floor((st.drag.x + mx - st.drag.mx) / k)
                    cfg.compass_y = math.floor((st.drag.y + my - st.drag.my) / k)
                    st.drag, st.pos, moved = nil, nil, true
                end
                dl:AddRect({ cx - size / 2, cy - size / 2 }, { cx + size / 2, cy + size / 2 }, u32(P.gold, 0.4 + 0.3 * math.sin(L.t * 4)), S(6), 240, S(1.5))
                L.text_center(dl, cx - size / 2, cy + size / 2 - S(10), size, 'drag me  -  /oc compass edit when done', P.gold, F.text, 12)
            end

            local seg = 96
            -- the band: a dark glass ring so the letters read over any map, a glow outside it
            for i = 5, 1, -1 do
                dl:AddCircle({ cx, cy }, R + S(i * 1.3), u32(P.accent, 0.05 * (6 - i) / 5), seg, S(2))
            end
            dl:PathClear()
            dl:PathArcTo({ cx, cy }, R - band / 2, 0, math.pi * 2, seg)
            dl:PathStroke(u32(P.glass, 0.78), 0, band)
            dl:AddCircle({ cx, cy }, R, u32(P.accent, 0.85), seg, S(1.5))
            dl:AddCircle({ cx, cy }, R - band, u32(P.edge, 0.9), seg, 1)

            -- ticks every 5 degrees (longer every 45)
            for d = 0, 355, 5 do
                local b = math.rad(d)
                local long = d % 45 == 0
                local r1 = R - S(2)
                local r2 = R - (long and S(7) or S(4))
                local x1, y1 = screen_pos(cx, cy, r1, b, up)
                local x2, y2 = screen_pos(cx, cy, r2, b, up)
                dl:AddLine({ x1, y1 }, { x2, y2 }, u32(long and P.text2 or P.dim, long and 0.9 or 0.55), long and S(1.5) or 1)
            end

            -- the camera's cone (where you're looking)
            if cam then
                local half = math.rad(32)
                dl:PathClear()
                dl:PathLineTo({ cx, cy })
                local steps = 14
                for i = 0, steps do
                    local b = cam - half + (half * 2) * i / steps
                    local px, py = screen_pos(cx, cy, R - band, b, up)
                    dl:PathLineTo({ px, py })
                end
                dl:PathFillConvex(u32(P.accent, 0.10))
                local ex, ey = screen_pos(cx, cy, R - band - S(1), cam, up)
                dl:AddLine({ cx, cy }, { ex, ey }, u32(P.accent, 0.35), 1)
            end

            -- the letters
            for _, n in ipairs(NAMES) do
                local b = math.rad(n[2])
                local px, py = screen_pos(cx, cy, R - band / 2, b, up)
                if n[1] == 'N' then
                    dl:AddCircleFilled({ px, py }, S(9), u32(P.glass, 0.95), 20)
                    dl:AddCircle({ px, py }, S(9), u32(P.gold, 0.9), 20, S(1.2))
                    L.text_center(dl, px - S(10), py, S(20), 'N', P.gold2, F.semi, 14)
                    -- a small diamond outside the ring above the N
                    local dx, dy = screen_pos(cx, cy, R + S(7), b, up)
                    local d = S(4)
                    dl:AddQuadFilled({ dx, dy - d }, { dx + d, dy }, { dx, dy + d }, { dx - d, dy }, u32(P.gold, 0.95))
                else
                    L.text_center(dl, px - S(10), py, S(20), n[1], P.text, F.semi, 12)
                end
            end
            -- the corners as small dots
            for _, d in ipairs({ 45, 135, 225, 315 }) do
                local px, py = screen_pos(cx, cy, R - band / 2, math.rad(d), up)
                dl:AddCircleFilled({ px, py }, S(1.8), u32(P.accent2, 0.8), 8)
            end

            -- facing: a chevron on the ring
            if facing then
                local tx, ty = screen_pos(cx, cy, R + S(2), facing, up)
                local lx, ly = screen_pos(cx, cy, R - S(9), facing - 0.09, up)
                local rx2, ry2 = screen_pos(cx, cy, R - S(9), facing + 0.09, up)
                dl:AddTriangleFilled({ tx, ty }, { lx, ly }, { rx2, ry2 }, u32(P.accent, 1))
            end

            -- monsters: red dots (claimed by someone: darker), only those inside the range
            if cfg.compass_mobs ~= false and me and me.x then
                pcall(scan_mobs)
                local range = cfg.compass_range
                for _, idx in ipairs(mobs.list) do
                    local e = entity(idx)
                    if e and e.is_monster and (e.hpp or 0) > 0 and e.x then
                        local dx, dy = e.x - me.x, e.y - me.y
                        local dist = math.sqrt(dx * dx + dy * dy)
                        if dist <= range then
                            local rr = (R - band) * dist / range
                            local px, py = screen_pos(cx, cy, rr, atan2(dy, dx), up)
                            local col = (e.claimed or (e.claim_id or 0) ~= 0) and '#C0392B' or '#FF4D4D'
                            dl:AddCircleFilled({ px, py }, S(3.5), u32('#000000', 0.55), 12)
                            dl:AddCircleFilled({ px, py }, S(2.5), u32(col, 1), 12)
                        end
                    end
                end
            end

            -- party members
            if cfg.compass_marks and party and me then
                local range = cfg.compass_range
                for i = 2, 18 do
                    local m = party.members[i]
                    local idx = m and m.active and st.index_of[m.id]
                    local e = idx and entity(idx)
                    if e and e.x and me.x then
                        local dx, dy = e.x - me.x, e.y - me.y
                        local dist = math.sqrt(dx * dx + dy * dy)
                        local b = atan2(dy, dx)
                        local col = i <= 6 and '#7FD6FF' or '#B8F28E' -- (your party / the alliance)
                        if dist <= range then
                            local rr = (R - band) * dist / range
                            local px, py = screen_pos(cx, cy, rr, b, up)
                            dl:AddCircleFilled({ px, py }, S(4), u32('#000000', 0.5), 12)
                            dl:AddCircleFilled({ px, py }, S(3), u32(col, 1), 12)
                        else
                            local px, py = screen_pos(cx, cy, R - band - S(3), b, up)
                            dl:AddCircleFilled({ px, py }, S(2.5), u32(col, 0.8), 10)
                        end
                    end
                end
            end

            -- the target: a diamond on the ring pointing at it, and its distance
            if cfg.compass_marks and me then
                local t = nil
                pcall(function () t = vana.game.target() end)
                local te = t and t.index and t.index ~= 0 and entity(t.index) or nil
                if te and te.x and te.index ~= (me and me.index) then
                    local dx, dy = te.x - me.x, te.y - me.y
                    local b = atan2(dy, dx)
                    local dist = math.sqrt(dx * dx + dy * dy)
                    local px, py = screen_pos(cx, cy, R - band / 2, b, up)
                    local d = S(6)
                    local pulse = 0.8 + 0.2 * math.sin(L.t * 5)
                    dl:AddQuadFilled({ px, py - d }, { px + d, py }, { px, py + d }, { px - d, py }, u32('#FF6FA8', pulse))
                    dl:AddQuad({ px, py - d - 1 }, { px + d + 1, py }, { px, py + d + 1 }, { px - d - 1, py }, u32('#FFFFFF', 0.6), 1)
                    local label = string.format('%.1f', dist)
                    local ox, oy = screen_pos(cx, cy, R + S(14), b, up)
                    L.text_center(dl, ox - S(20), oy, S(40), label, '#FFB3D1', F.semi, 12)
                end
            end

            -- 1.2.1: the map square you're in ("F-7"), in a small pill under the ring
            -- 1.2.23 (the author: "need the coords on all the themes"): your X / Y always in the pill, the square in front
            -- of them when the game has told us it - so there's always something there, whatever the theme or zone
            local G = package.loaded['oc_grid']
            local sq = cfg.compass_grid ~= false and G and G.now
            local xy = (cfg.compass_coords ~= false and me and me.x) and string.format('%d, %d', math.floor(me.x + 0.5), math.floor(me.y + 0.5)) or nil
            if sq or xy then
                local f = 13
                local w1 = sq and L.measure(sq, F.semi, f) or 0
                local w2 = xy and L.measure(xy, F.semi, f - 1) or 0
                local gap = (sq and xy) and S(10) or 0
                local tw = w1 + gap + w2 + S(16)
                local py = cy + R + S(12)
                local x0 = cx - tw / 2
                dl:AddRectFilled({ x0, py - S(9) }, { x0 + tw, py + S(9) }, u32(P.glass, 0.85), S(9))
                dl:AddRect({ x0, py - S(9) }, { x0 + tw, py + S(9) }, u32(P.gold, 0.7), S(9), 0, 1)
                local x = x0 + S(8)
                if sq then
                    L.text_center(dl, x, py, w1, sq, P.gold2, F.semi, f)
                    x = x + w1 + gap
                    if xy then dl:AddLine({ x - gap / 2, py - S(5) }, { x - gap / 2, py + S(5) }, u32(P.gold, 0.45), 1) end
                end
                if xy then L.text_center(dl, x, py, w2, xy, P.text, F.semi, f - 1) end
            end
        end)
        if not ok then
            st.err = st.err or -100
            if L.t - st.err > 10 then st.err = L.t vana.log('omnicore compass: ' .. tostring(err)) end
        end
    end
    imgui.End()
    return moved
end

return K
