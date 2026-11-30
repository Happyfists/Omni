-------------------------------------------------------------------------------
-- Omni Core tool: Jailers (ported from omni's omni_jailers.lua) - the Sea NM pop chain
--   For every Jailer, Ix'aern and Absolute Virtue: what to trade, where the ??? is, where each pop item comes from and
--   what it drops. Pop items you hold (any bag) show green with the count (hover: which bag).
--   Sources: retail-era Sea data (HorizonXI wiki, Allakhazam) plus the CatsEyeXI changes on bg-wiki "CatsEyeXI
--   Content/Sea". Lines marked (check) weren't confirmed by any source.
-------------------------------------------------------------------------------

local L = require('oc_look')
local imgui = vana.imgui
local P, S = L.P, L.S

local T = { id = 'jailers', name = 'Jailers', icon = 'skull', widgets = true }

local NMS = {
    { group = 'Step 1 - the first three Virtues' },
    { name = 'Jailer of Temperance', zone = "Grand Palace of Hu'Xzoi",
      where = "Kill the Eo'zdei placeholders in the small alcove rooms, upper (entrance) level: H-4, C-8, L-8, J-13, F-13. It pops 3-5 sec after the right one dies. The placeholder changes about every 15 min.",
      pop = {}, from = {},
      drops = 'First Virtue (100%), Temperance Axe (100%), Temperance Torque (~10%)' },
    { name = 'Jailer of Fortitude', zone = "The Garden of Ru'Hmet",
      where = "??? in the small room on the outer edge of the ground floor of one of the five towers. Comes back 5 min after it dies, in a random tower.",
      pop = { { 'Ghrah M Chip', 12 } }, from = { "Aw'ghrah (Garden of Ru'Hmet)" },
      drops = 'Second Virtue (100%), Fortitude Axe (100%), Fortitude Torque (~16%)' },
    { name = 'Jailer of Faith', zone = "The Garden of Ru'Hmet",
      where = "??? on the 2nd floor of one of the five towers, in the small Aw'euvhi room on the side facing the middle of the map. Moves every 15-30 min back 3 min after a kill.",
      pop = { { 'High-Quality Euvhi Organ', 1 } }, from = { "Aw'euvhi (Garden of Ru'Hmet)" },
      drops = 'Third Virtue (100%), Faith Baghnakhs (100%), Faith Torque (~20%)' },

    { group = "Step 2 - the Deeds (Ix'aern)" },
    { name = "Ix'aern (DRK)", zone = "The Garden of Ru'Hmet",
      where = "??? on the ground floor at F-8, J-8, F-10 or J-10 (moves every 30 min). Kill the aerns in the room next to it until someone gets \"enveloped in sheer animosity\", then that player checks the ??? within 10 min. Two Qn'aern come with it.",
      pop = {}, from = {},
      drops = 'Deed of Moderation  or  Vice of Avarice (Altruistic Cape)', cats = 'CatsEyeXI: 60% chance to reraise.' },
    { name = "Ix'aern (DRG)", zone = "The Garden of Ru'Hmet",
      where = "Trade 1-3 organs to the ??? (check: basement, G-7 or I-7). More organs = more Qn'aern helpers but a better drop chance (1 = 33%, 2 = 66%, 3 = 100%).",
      pop = { { 'Aern Organ', 3 } }, from = { "Aw'aern (Garden of Ru'Hmet)" },
      drops = 'Deed of Sensibility  or  Vice of Aspersion' },
    { name = "Ix'aern (MNK)", zone = "Grand Palace of Hu'Xzoi",
      where = "Trade 1-3 organs to the ??? at G-6 or I-6, first floor. More organs = more helpers but a better drop chance.",
      pop = { { 'High-Quality Aern Organ', 3 } }, from = { "Aerns in Hu'Xzoi (check)" },
      drops = 'Deed of Placidity  or  Vice of Antipathy' },

    { group = "Step 3 - Al'Taieu Jailers" },
    { name = 'Jailer of Hope', zone = "Al'Taieu",
      where = '??? at D-9.',
      pop = { { 'First Virtue', 1 }, { 'Deed of Placidity', 1 }, { 'High-Quality Phuabo Organ', 1 } },
      from = { 'Jailer of Temperance', "Ix'aern (MNK)", "Phuabo NMs in Al'Taieu (check)" },
      drops = 'Fifth Virtue (100%), Hope Staff (100%), Hope Torque (~15-23%)',
      cats = 'CatsEyeXI: also Galateia, H.Q. Phuabo Organ. Lv92 WAR, Mighty Strikes every 90s from 95%.' },
    { name = 'Jailer of Justice', zone = "Al'Taieu",
      where = '??? at F-11.',
      pop = { { 'Second Virtue', 1 }, { 'Deed of Moderation', 1 }, { 'High-Quality Xzomit Organ', 1 } },
      from = { 'Jailer of Fortitude', "Ix'aern (DRK)", "Xzomit NMs in Al'Taieu (check)" },
      drops = 'Fourth Virtue (100%), Justice Sword (100%), Justice Torque (~15-18%)',
      cats = "CatsEyeXI: also Kunwu Iron, H.Q. Xzomit Organ. 30 min rage, charm every 4 min, a Qn'xzomit every 30s (max 6)." },
    { name = 'Jailer of Prudence', zone = "Al'Taieu",
      where = '??? at L-8. Two of them pop.',
      pop = { { 'Third Virtue', 1 }, { 'Deed of Sensibility', 1 }, { 'High-Quality Hpemde Organ', 1 } },
      from = { 'Jailer of Faith', "Ix'aern (DRG)", "Hpemde NMs in Al'Taieu (check)" },
      drops = 'Sixth Virtue (100%), Prudence Rod (100%), Prudence Torque (~15-22%)',
      cats = "CatsEyeXI: also Mercurial Kris, Toreador's Ring, Beech Log, H.Q. Hpemde Organ. Kill one, let it DESPAWN, then kill the other - both dying together = no loot." },

    { group = 'Step 4 - Love and Absolute Virtue' },
    { name = 'Jailer of Love', zone = "Al'Taieu",
      where = '??? at K-12. Despawns 2 hours after it pops.',
      pop = { { 'Fourth Virtue', 1 }, { 'Fifth Virtue', 1 }, { 'Sixth Virtue', 1 } },
      from = { 'Jailer of Justice', 'Jailer of Hope', 'Jailer of Prudence' },
      drops = 'Love Torque, Love Halberd, Aura of Adulation / Aura of Voracity',
      cats = "CatsEyeXI: Suspended Virtue (pops AV), Kejusu Satin, Yovra Organ, one of 10 weapons (10% each). Unkillable until 9 Qn'xzomit + 9 Qn'hpemde die. 80 min rage." },
    { name = 'Absolute Virtue', zone = "Al'Taieu",
      where = 'CatsEyeXI: trade Suspended Virtue to the ??? at K-12 (the Love spot).',
      pop = { { 'Suspended Virtue', 1 } }, from = { 'Jailer of Love (CatsEyeXI)' },
      drops = 'Virtue Ring, Virtue Sash, Virtue Torque (Synergy), Shining Memory',
      cats = 'CatsEyeXI: Shining Memory trades at the ??? for any Jailer of Love weapon. The AV tab has the 2-hour helper.' },
}

local BAGS = { [0] = 'Inventory', 'Mog Safe', 'Storage', 'Temporary', 'Mog Locker', 'Mog Satchel', 'Mog Sack', 'Mog Case',
    'Wardrobe', 'Mog Safe 2', 'Wardrobe 2', 'Wardrobe 3', 'Wardrobe 4', 'Wardrobe 5', 'Wardrobe 6', 'Wardrobe 7', 'Wardrobe 8' }
local held, where_held, held_at, ids = {}, {}, -100, {}

local function norm(n) return (n:lower():gsub('high%-quality ', 'h.q. '):gsub('hq ', 'h.q. ')) end
local wanted = {}
for _, nm in ipairs(NMS) do for _, p in ipairs(nm.pop or {}) do wanted[norm(p[1])] = p[1]:lower() end end
local function match_pop(game_name)
    local g = norm(game_name)
    if wanted[g] then return wanted[g] end
    if g:sub(-1) == '.' then
        local stem = g:sub(1, -2)
        for full, key in pairs(wanted) do if #stem >= 6 and full:sub(1, #stem) == stem then return key end end
    end
    return nil
end

local function scan(force)
    if not force and L.t - held_at < 3 then return end
    held_at = L.t
    local found, at = {}, {}
    for bag = 0, 16 do
        local ok, c = pcall(vana.game.container, bag)
        if ok and c then
            for slot = 0, 80 do
                local it = c[slot]
                if it and it.id and it.id ~= 0 and it.id ~= 65535 then
                    local n = ids[it.id]
                    if n == nil then
                        local okr, row = pcall(function () return vana.gamedata.items[it.id] end)
                        if okr and row then
                            n = (row.name and match_pop(row.name))
                                or (row.log_name and match_pop(row.log_name))
                                or (row.log_name_singular and match_pop(row.log_name_singular)) or false
                        else n = false end
                        ids[it.id] = n
                    end
                    if n then
                        local cnt = (it.count and it.count > 0) and it.count or 1
                        found[n] = (found[n] or 0) + cnt
                        at[n] = at[n] or {}
                        local bn = BAGS[bag] or ('bag ' .. bag)
                        at[n][bn] = (at[n][bn] or 0) + cnt
                    end
                end
            end
        end
    end
    held, where_held = found, at
end

local function ready(nm)
    if #nm.pop == 0 then return nil end
    for _, p in ipairs(nm.pop) do if (held[p[1]:lower()] or 0) < (p[2] == 3 and 1 or p[2]) then return false end end
    return true
end
local function C(hex) return L.rgba(hex) end
local function wrap(col, text)
    imgui.PushTextWrapPos(0)
    imgui.TextColored(C(col), (text:gsub('%%', '%%%%')))
    imgui.PopTextWrapPos()
end

function T.widgets(cfg, w, h)
    scan()
    if imgui.Button('Rescan bags##ocj_rescan') then scan(true) end
    if imgui.IsItemHovered() then imgui.SetTooltip('Look through every bag again (it also checks by itself every 3 sec).') end
    imgui.Spacing()
    wrap(P.dim, "Temperance, Fortitude, Faith -> 1st/2nd/3rd Virtue.  Ix'aern -> Deeds.  Hope, Justice, Prudence -> 5th/4th/6th Virtue.  Love -> Suspended Virtue -> AV.")
    local col = S(70)
    for _, nm in ipairs(NMS) do
        if nm.group then
            imgui.Spacing()
            imgui.TextColored(C(P.gold2), nm.group)
            imgui.Separator()
        else
            local r = ready(nm)
            local label = nm.name .. '  -  ' .. nm.zone .. ((r == true) and '   - ready to pop' or '') .. '##ocj_' .. nm.name
            if imgui.CollapsingHeader(label) then
                imgui.Indent(S(12))
                imgui.TextColored(C(P.gold2), 'Where')
                imgui.SameLine(col)
                wrap(P.text, nm.where)
                if #nm.pop > 0 then
                    imgui.TextColored(C(P.gold2), 'Trade')
                    for i, p in ipairs(nm.pop) do
                        local have = held[p[1]:lower()] or 0
                        local want = (p[2] == 3) and 1 or p[2]
                        local okc = have >= want and P.ok or P.danger
                        if i == 1 then imgui.SameLine(col) else imgui.SetCursorPosX(col) end
                        imgui.TextColored(C(okc), p[1])
                        imgui.SameLine(0, S(8))
                        imgui.TextColored(C(okc), ('%d/%d'):format(have, want) .. ((p[2] == 3) and ' (up to 3)' or ''))
                        if imgui.IsItemHovered() and where_held[p[1]:lower()] then
                            local t = {}
                            for bn, c in pairs(where_held[p[1]:lower()]) do t[#t + 1] = ('%s: %d'):format(bn, c) end
                            imgui.SetTooltip(table.concat(t, '\n'))
                        end
                        imgui.SetCursorPosX(col + S(18))
                        imgui.TextColored(C(P.dim), 'from ' .. (nm.from[i] or '?'))
                    end
                end
                imgui.TextColored(C(P.gold2), 'Drops')
                imgui.SameLine(col)
                wrap(P.text, nm.drops)
                if nm.cats then imgui.SetCursorPosX(col) wrap('#8CBFFF', nm.cats) end
                imgui.Unindent(S(12))
                imgui.Spacing()
            end
        end
    end
    imgui.Spacing()
    wrap(P.dim, 'Green = you have it (any bag). Grids are the in-game map grid. (check) = not confirmed for CatsEyeXI.')
end

return T
