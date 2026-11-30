-------------------------------------------------------------------------------
-- Omni Core: Sneak / Invisible buttons on the main bar (ported from omni's omni_stealth.lua)
--   Whatever you can use right now, best first: magic (WHM / RDM: Sneak 20, Invisible 25), ninjutsu (NIN: Monomi:
--   Ichi, Tonko: Ni / Ichi), Dancer (DNC 25: Spectral Jig, both at once), items in your bag (Silent Oil, Prism Powder).
--   Nothing usable: no buttons. A button glows green while that effect is on you.
-------------------------------------------------------------------------------

local L = require('oc_look')
local imgui = vana.imgui
local P, F, S, u32 = L.P, L.F, L.S, L.u32

local T = { id = 'stealth', name = 'Sneak / Invisible', icon = 'eye', hidden = true }
local BUFF_SNEAK, BUFF_INVIS = 71, 69
local WHM, RDM, NIN, DNC = 3, 5, 13, 19
local SPELLS = {
    ['Sneak'] = { lv = 20, jobs = { WHM, RDM } }, ['Invisible'] = { lv = 25, jobs = { WHM, RDM } },
    ['Monomi: Ichi'] = { lv = 88, jobs = { NIN } }, ['Tonko: Ni'] = { lv = 34, jobs = { NIN } }, ['Tonko: Ichi'] = { lv = 9, jobs = { NIN } },
}

local function job_level(pl, job)
    local lv = 0
    if pl.main_job == job then lv = pl.main_job_level or 0 end
    if pl.sub_job == job then lv = math.max(lv, pl.sub_job_level or 0) end
    return lv
end
local function can_cast(pl, name)
    local sp = SPELLS[name]
    for _, j in ipairs(sp.jobs) do if job_level(pl, j) >= sp.lv then return true end end
    return false
end
local function item_count(name)
    local n = 0
    pcall(function ()
        local c = vana.game.container(0)
        if not c then return end
        for i = 1, (c.capacity or 81) - 1 do
            local it = c[i]
            if it and it.id and it.id ~= 0 and it.id ~= 65535 then
                local row = vana.gamedata.items[it.id]
                if row and row.name == name then n = n + (it.count or 1) end
            end
        end
    end)
    return n
end

local plan, plan_at = {}, -9
local function make_plan()
    local pl = vana.game.player() or {}
    local p = {}
    local jig = job_level(pl, DNC) >= 25
    if can_cast(pl, 'Sneak') then p.sneak = { cmd = '/ma "Sneak" <me>', tip = 'Sneak (magic)' }
    elseif can_cast(pl, 'Monomi: Ichi') then p.sneak = { cmd = '/ma "Monomi: Ichi" <me>', tip = 'Monomi: Ichi (ninjutsu)' }
    elseif jig then p.sneak = { cmd = '/ja "Spectral Jig" <me>', tip = 'Spectral Jig (sneak + invisible)', jig = true }
    else
        local n = item_count('Silent Oil')
        if n > 0 then p.sneak = { cmd = '/item "Silent Oil" <me>', tip = 'Silent Oil x' .. n } end
    end
    if can_cast(pl, 'Invisible') then p.invis = { cmd = '/ma "Invisible" <me>', tip = 'Invisible (magic)' }
    elseif can_cast(pl, 'Tonko: Ni') then p.invis = { cmd = '/ma "Tonko: Ni" <me>', tip = 'Tonko: Ni (ninjutsu)' }
    elseif can_cast(pl, 'Tonko: Ichi') then p.invis = { cmd = '/ma "Tonko: Ichi" <me>', tip = 'Tonko: Ichi (ninjutsu)' }
    elseif jig then p.invis = { cmd = '/ja "Spectral Jig" <me>', tip = 'Spectral Jig (sneak + invisible)', jig = true }
    else
        local n = item_count('Prism Powder')
        if n > 0 then p.invis = { cmd = '/item "Prism Powder" <me>', tip = 'Prism Powder x' .. n } end
    end
    if p.sneak and p.invis and p.sneak.jig and p.invis.jig then p.both, p.sneak, p.invis = p.sneak, nil, nil end
    return p
end

local function has_buff(id)
    local ok, pl = pcall(vana.game.player)
    if not ok or not pl or type(pl.buffs) ~= 'table' then return false end
    for i = 0, 32 do if pl.buffs[i] == id then return true end end
    return false
end

-- the buttons, at the bar's right end (omni's place for them): drawn leftwards from `right`; the width they took
local function buttons_now()
    if L.t - plan_at > 1 then
        local ok, p = pcall(make_plan)
        plan, plan_at = ok and p or {}, L.t
    end
    local buttons = {}
    if plan.both then buttons[#buttons + 1] = { 'S+I', plan.both, has_buff(BUFF_SNEAK) and has_buff(BUFF_INVIS) } end
    if plan.sneak then buttons[#buttons + 1] = { 'SNK', plan.sneak, has_buff(BUFF_SNEAK) } end
    if plan.invis then buttons[#buttons + 1] = { 'INV', plan.invis, has_buff(BUFF_INVIS) } end
    return buttons
end
function T.bar_right(dl, right, y, h, cy)
    local buttons = buttons_now()
    if #buttons == 0 then return 0 end
    local total = 0
    for _, b in ipairs(buttons) do total = total + L.measure(b[1], F.semi, 12) + S(16) + S(4) end
    total = total - S(4)
    local bx = right - total
    for i, b in ipairs(buttons) do
        local bw, bh = L.measure(b[1], F.semi, 12) + S(16), S(24)
        local pressed, hov, hv = L.hit('##oc_stealth' .. i, bx, cy - bh / 2, bw, bh)
        local on = b[3]
        if on then dl:AddRectFilled({ bx - S(2), cy - bh / 2 - S(2) }, { bx + bw + S(2), cy + bh / 2 + S(2) }, u32(P.ok, 0.18 + 0.1 * math.sin(L.t * 3)), S(7)) end
        dl:AddRectFilled({ bx, cy - bh / 2 }, { bx + bw, cy + bh / 2 }, u32(on and L.mix(P.glass2, P.ok, 0.35) or P.glass2, 0.95), S(5))
        dl:AddRect({ bx, cy - bh / 2 }, { bx + bw, cy + bh / 2 }, u32(on and P.ok or L.mix(P.edge, P.accent, hv), 0.9), S(5), 240, 1)
        L.text_center(dl, bx, cy, bw, b[1], on and '#FFFFFF' or L.mix(P.text2, P.accent2, hv), F.semi, 12)
        if hov then L.tooltip(b[2].tip .. (on and '  -  on you now' or '') .. '\nClick to use it on yourself') end
        if pressed then pcall(vana.chat.run, b[2].cmd) end
        bx = bx + bw + S(4)
    end
    return total
end

return T
