-------------------------------------------------------------------------------
-- Omni Core tool: Damage (ported from omni's omni_damage.lua - the Advanced page of omni's Damage tab)
--   Reads every action packet (0x028) and keeps a record for you, your party and alliance, and your pets: melee (main
--   hand, off hand, kicks), ranged, each weapon skill, spell and job ability, skillchains, added effects, pet damage,
--   healing done, and the damage you take (with evades, parries and shadows). Everyone on the left (click a name),
--   their breakdown on the right. Layout ideas from the "metrics" addon. /oc damage reset
-------------------------------------------------------------------------------

local L = require('oc_look')
local A = require('oc_action')
local imgui = vana.imgui
local P, F, S = L.P, L.F, L.S

local T = { id = 'damage', name = 'Damage', icon = 'chart-column', widgets = true }
local function C(hex) return L.rgba(hex) end

local function set(list) local t = {}; for _, v in ipairs(list) do t[v] = true; end return t; end

local MELEE_HIT    = set { 1 };
local MELEE_CRIT   = set { 67 };
local MELEE_MISS   = set { 15, 63 };
local PARRIED      = set { 70 };
local SHADOWS      = set { 31 };
local RANGED_HIT   = set { 352, 576, 577, 157 };
local RANGED_CRIT  = set { 353 };
local RANGED_MISS  = set { 354 };
local WS_HIT       = set { 185, 197 };
local WS_MISS      = set { 188 };
local SPELL_DMG    = set { 2, 264 };
local SPELL_BURST  = set { 252 };
local SPELL_RESIST = set { 85, 284 };
local JA_DMG       = set { 110, 317, 77 };
local HEAL         = set { 7, 263, 102, 103, 306, 318 };
local ADD_EFFECT   = set { 163, 229 };
local SKILLCHAIN   = set {
    288, 289, 290, 291, 292, 293, 294, 295, 296, 297, 298, 299, 300, 301, 302,
    385, 386, 387, 388, 389, 390, 391, 392, 393, 394, 395, 396, 397, 398,
    732, 767, 768, 769, 770,
};

local IDLE = 8;   -- seconds without damage before the fight clock pauses

----------------------------------------------------------------------------------------------------
-- Records
----------------------------------------------------------------------------------------------------
local data = { people = {}, active = 0, last = nil };
local roster, pets, roster_at = {}, {}, -10;
local pets_scan_at, pets_cache = nil, nil;
local selected = nil;

local function stat() return { n = 0, dmg = 0, min = nil, max = 0 }; end
local function add_stat(t, v)
    t.n = t.n + 1;
    t.dmg = t.dmg + v;
    if t.min == nil or v < t.min then t.min = v; end
    if v > t.max then t.max = v; end
end

local function person(name)
    local p = data.people[name];
    if p == nil then
        p = {
            name = name, total = 0,
            melee = { hits = 0, crits = 0, miss = 0, dmg = 0, min = nil, max = 0, crit_max = 0,
                      rounds = 0, swings = 0, main = 0, off = 0, kick = 0 },
            ranged = { hits = 0, crits = 0, miss = 0, dmg = 0, min = nil, max = 0 },
            ws = {}, magic = {}, ja = {}, pet = { dmg = 0, moves = {} },
            sc = stat(), add = 0, heal = { total = 0, n = 0 },
            taken = { dmg = 0, hits = 0, evaded = 0, parried = 0, shadows = 0, spells = 0, tp = 0 },
            resists = 0,
        };
        data.people[name] = p;
    end
    return p;
end

local function named(list, name) list[name] = list[name] or { n = 0, dmg = 0, min = nil, max = 0, miss = 0, burst = 0 }; return list[name]; end


-- Who is in the party / alliance, and whose pet is whose (looked at every few seconds).
local function refresh_roster()
    if L.t - roster_at < 2 then return end
    roster_at = L.t
    roster, pets = {}, {}
    local ok, pt = pcall(vana.game.party)
    if not ok or not pt or not pt.members then return end
    local want = 0
    for _, m in pairs(pt.members) do
        if m and m.id and m.id ~= 0 and m.name and m.name ~= '' and m.active ~= false and m.active ~= 0 then
            roster[m.id] = m.name
            want = want + 1
        end
    end
    -- pets: the party's entities and their pet_index
    if L.t - (pets_scan_at or -100) < 6 then pets = pets_cache or {} return end
    pets_scan_at = L.t
    pets_cache = {}
    for i = 0, 2303 do
        local oke, e = pcall(vana.game.entity, i)
        if oke and e and e.id and roster[e.id] and e.pet_index and e.pet_index > 0 then
            local okp, pe = pcall(vana.game.entity, e.pet_index)
            if okp and pe and pe.id and pe.id ~= 0 then pets_cache[pe.id] = roster[e.id] end
        end
    end
    pets = pets_cache
end

local res_cache = {}
local function res_name(kind, id)
    local key = kind .. id
    if res_cache[key] then return res_cache[key] end
    local function row(tbl, k) local ok, r = pcall(function () return vana.gamedata[tbl][k] end) return ok and r and (r.name or r.en) or nil end
    local name
    if kind == 'spell' then name = row('spells', id)
    elseif kind == 'ws' then name = row('weapon_skills', id) or row('abilities', id)
    elseif kind == 'ja' then name = row('abilities', id + 512) or row('abilities', id)
    elseif kind == 'abil' then name = row('abilities', id) end
    if name == nil or name == '' then name = ({ spell = 'Spell #', ws = 'Weapon skill #', ja = 'Ability #', abil = 'Move #' })[kind] .. id end
    res_cache[key] = name
    return name
end

local function tick_clock()
    local now = os.time();
    if data.last ~= nil then
        local gap = now - data.last;
        if gap > 0 and gap <= IDLE then data.active = data.active + gap; end
    end
    data.last = now;
end

-- Every action packet, already parsed by omni_action.parse.
-- 1.2.9: hate (enmity) - an ESTIMATE per monster: the server keeps the real numbers. Damage, cures and the
-- abilities / spells known for their hate (Provoke, Flash ...) are added as "cumulative" (stays) and "volatile"
-- (fades 60 a second) hate, the game's two kinds; who the monster is actually hitting is read from the monster
-- itself (its target), so that part is never a guess.
local hate = {}   -- [monster id] = { name, at, [person] = { ce, ve, at } }
local HATE_JA = { -- name -> { cumulative, volatile }
    ['Provoke'] = { 1, 1800 }, ['Flash'] = { 180, 1280 }, ['Stun'] = { 180, 1280 }, ['Animated Flourish'] = { 1000, 1000 },
    ['Shield Bash'] = { 450, 900 }, ['Sentinel'] = { 1, 1800 }, ['Jettatura'] = { 180, 1280 }, ['Divine Emblem'] = { 1, 1000 },
    ['Weapon Bash'] = { 450, 900 }, ['Chi Blast'] = { 300, 600 }, ['Feint'] = { 0, 0 }, ['Souleater'] = { 0, 0 },
    ['Cocoon'] = { 0, 0 }, ['Holy Circle'] = { 1, 300 }, ['Rampart'] = { 320, 320 }, ['Invincible'] = { 1, 7200 },
    ['Blank Gaze'] = { 180, 1280 }, ['Geist Wall'] = { 320, 320 }, ['Sheep Song'] = { 320, 320 }, ['Poison Breath'] = { 1, 320 },
    ['Fold'] = { 0, 0 }, ['Swordplay'] = { 0, 0 }, ['Foil'] = { 1, 600 }, ['Valiance'] = { 1, 450 }, ['Vallation'] = { 1, 450 },
    ['Gambit'] = { 1, 900 }, ['Pflug'] = { 1, 450 }, ['Embolden'] = { 1, 450 }, ['One for All'] = { 1, 450 },
}
local function hate_add(mob_id, who, ce, ve)
    if not mob_id or mob_id == 0 or not who then return end
    local m = hate[mob_id]
    if not m then m = { people = {}, at = os.time() } hate[mob_id] = m end
    local pp = m.people[who] or { ce = 0, ve = 0, at = os.clock() }
    -- (volatile hate fades 60 a second, to nothing)
    pp.ve = math.max(0, pp.ve - (os.clock() - pp.at) * 60)
    pp.at = os.clock()
    pp.ce, pp.ve = pp.ce + ce, pp.ve + ve
    m.people[who], m.at = pp, os.time()
end
local function hate_all(who, ce, ve) -- cures: on every monster you're fighting (seen in the last minute)
    for id, m in pairs(hate) do if os.time() - m.at < 60 then hate_add(id, who, ce, ve) end end
end
T.hate = hate

local function on_action(act)
    refresh_roster();
    local cat = act.category;
    local me = roster[act.actor_id];
    local owner = pets[act.actor_id];
    local dealt = false;

    if me ~= nil then
        local p = person(me);
        for _, t in ipairs(act.targets) do
            local swings = 0;
            for _, a in ipairs(t.actions) do
                local m, v = a.message, a.param or 0;
                if cat == 1 then
                    if MELEE_HIT[m] or MELEE_CRIT[m] then
                        local ml = p.melee;
                        ml.hits = ml.hits + 1; ml.dmg = ml.dmg + v; swings = swings + 1;
                        if MELEE_CRIT[m] then ml.crits = ml.crits + 1; if v > ml.crit_max then ml.crit_max = v; end
                        else
                            if ml.min == nil or v < ml.min then ml.min = v; end
                            if v > ml.max then ml.max = v; end
                        end
                        local anim = a.animation or 0;
                        if anim == 1 then ml.off = ml.off + v; elseif anim == 2 or anim == 3 then ml.kick = ml.kick + v; else ml.main = ml.main + v; end
                        p.total = p.total + v; dealt = true;
                    elseif MELEE_MISS[m] or PARRIED[m] or SHADOWS[m] then
                        p.melee.miss = p.melee.miss + 1; swings = swings + 1; dealt = true;
                    end
                elseif cat == 2 then
                    local r = p.ranged;
                    if RANGED_HIT[m] or RANGED_CRIT[m] then
                        r.hits = r.hits + 1; r.dmg = r.dmg + v;
                        if RANGED_CRIT[m] then r.crits = r.crits + 1; end
                        if r.min == nil or v < r.min then r.min = v; end
                        if v > r.max then r.max = v; end
                        p.total = p.total + v; dealt = true;
                    elseif RANGED_MISS[m] or SHADOWS[m] then
                        r.miss = r.miss + 1; dealt = true;
                    end
                elseif cat == 3 then
                    local w = named(p.ws, res_name('ws', act.param));
                    if WS_HIT[m] then add_stat(w, v); p.total = p.total + v; dealt = true;
                    elseif WS_MISS[m] or SHADOWS[m] then w.miss = w.miss + 1; dealt = true; end
                elseif cat == 4 then
                    local sname = res_name('spell', act.param);
                    if SPELL_DMG[m] or SPELL_BURST[m] then
                        local s = named(p.magic, sname);
                        add_stat(s, v);
                        if SPELL_BURST[m] then s.burst = s.burst + 1; end
                        p.total = p.total + v; dealt = true;
                    elseif HEAL[m] then
                        p.heal.total = p.heal.total + v; p.heal.n = p.heal.n + 1;
                    elseif SPELL_RESIST[m] then
                        p.resists = p.resists + 1;
                    end
                elseif cat == 6 or cat == 14 or cat == 15 then
                    if JA_DMG[m] then
                        add_stat(named(p.ja, res_name('ja', act.param)), v);
                        p.total = p.total + v; dealt = true;
                    elseif HEAL[m] then
                        p.heal.total = p.heal.total + v; p.heal.n = p.heal.n + 1;
                    end
                end
                -- Skillchains and added effects ride on the same hit.
                if a.add ~= nil then
                    local am, av = a.add.message, a.add.param or 0;
                    if SKILLCHAIN[am] then add_stat(p.sc, av); p.total = p.total + av; dealt = true;
                    elseif ADD_EFFECT[am] then p.add = p.add + av; p.total = p.total + av; dealt = true; end
                end
            end
            if cat == 1 and swings > 0 then
                p.melee.rounds = p.melee.rounds + 1;
                p.melee.swings = p.melee.swings + swings;
            end
            -- hate from this target's actions: damage (a quarter stays, the rest fades), cures (on every monster)
            pcall(function ()
                for _, a in ipairs(t.actions) do
                    local m, v = a.message, a.param or 0
                    local dmg = MELEE_HIT[m] or MELEE_CRIT[m] or RANGED_HIT[m] or RANGED_CRIT[m] or WS_HIT[m] or SPELL_DMG[m] or SPELL_BURST[m] or JA_DMG[m]
                    if dmg and not roster[t.id] then hate_add(t.id, me, v * 0.25, v * 0.75) end
                    if HEAL[m] and roster[t.id] then hate_all(me, v / 7, v * 6 / 7) end
                end
            end)
        end
        -- abilities / spells known for their hate
        pcall(function ()
            local nm = (cat == 4 and res_name('spell', act.param)) or ((cat == 6 or cat == 14 or cat == 15) and res_name('ja', act.param)) or nil
            local hj = nm and HATE_JA[nm]
            if hj and (hj[1] > 0 or hj[2] > 0) then
                for _, t in ipairs(act.targets) do if not roster[t.id] then hate_add(t.id, me, hj[1], hj[2]) end end
            end
        end)
    elseif owner ~= nil then
        -- A pet's damage counts towards its owner.
        local p = person(owner);
        for _, t in ipairs(act.targets) do
            for _, a in ipairs(t.actions) do
                local m, v = a.message, a.param or 0;
                local hit = MELEE_HIT[m] or MELEE_CRIT[m] or WS_HIT[m] or JA_DMG[m] or SPELL_DMG[m] or SPELL_BURST[m];
                if hit then
                    p.pet.dmg = p.pet.dmg + v;
                    p.total = p.total + v;
                    dealt = true;
                    if cat ~= 1 then
                        local mv = (cat == 4) and res_name('spell', act.param) or res_name('abil', act.param);
                        add_stat(named(p.pet.moves, mv), v);
                    end
                end
            end
        end
    else
        -- Something else acting on us: count it as damage taken.
        for _, t in ipairs(act.targets) do
            local victim = roster[t.id];
            if victim ~= nil then
                local p = person(victim);
                for _, a in ipairs(t.actions) do
                    local m, v = a.message, a.param or 0;
                    local tk = p.taken;
                    if cat == 1 then
                        if MELEE_HIT[m] or MELEE_CRIT[m] then tk.dmg = tk.dmg + v; tk.hits = tk.hits + 1;
                        elseif MELEE_MISS[m] then tk.evaded = tk.evaded + 1;
                        elseif PARRIED[m] then tk.parried = tk.parried + 1;
                        elseif SHADOWS[m] then tk.shadows = tk.shadows + 1; end
                    elseif cat == 4 and (SPELL_DMG[m] or SPELL_BURST[m]) then
                        tk.dmg = tk.dmg + v; tk.spells = tk.spells + v;
                    elseif (cat == 11 or cat == 3) and (WS_HIT[m] or MELEE_HIT[m]) then
                        tk.dmg = tk.dmg + v; tk.tp = tk.tp + v;
                    elseif SHADOWS[m] then
                        tk.shadows = tk.shadows + 1;
                    end
                end
            end
        end
    end

    if dealt then tick_clock(); end
end

local function reset()
    for k in pairs(hate) do hate[k] = nil end
    data.people = {};
    data.active = 0;
    data.last = nil;
end

----------------------------------------------------------------------------------------------------
-- Drawing
----------------------------------------------------------------------------------------------------
local GOLD  = { 0.79, 0.69, 0.42, 1.0 };
local WHITE = { 1.00, 1.00, 1.00, 1.0 };
local DIM   = { 0.62, 0.66, 0.80, 1.0 };
local GREEN = { 0.50, 0.88, 0.50, 1.0 };
local RED   = { 1.00, 0.50, 0.50, 1.0 };
local PART_COLORS = {
    Melee = { 0.80, 0.32, 0.30, 1 }, Ranged = { 0.85, 0.60, 0.25, 1 }, ['Weapon skills'] = { 0.80, 0.70, 0.25, 1 },
    Magic = { 0.35, 0.55, 0.90, 1 }, Abilities = { 0.60, 0.42, 0.85, 1 }, Skillchains = { 0.30, 0.72, 0.72, 1 },
    ['Added effects'] = { 0.45, 0.75, 0.40, 1 }, Pet = { 0.75, 0.45, 0.65, 1 },
};
local PART_ORDER = { 'Melee', 'Ranged', 'Weapon skills', 'Magic', 'Abilities', 'Skillchains', 'Added effects', 'Pet' };

local function commas(n)
    local out = tostring(math.floor((n or 0) + 0.5)):reverse():gsub('(%d%d%d)', '%1,'):reverse();
    if out:sub(1, 1) == ',' then out = out:sub(2); end
    return out;
end
local function pct(a, b) if b == nil or b <= 0 then return '-'; end return string.format('%d%%', math.floor(a / b * 100 + 0.5)); end
local function u32(c)
    local function ch(v) return math.max(0, math.min(255, math.floor((v or 0) * 255 + 0.5))) end
    local a = ch((c[4] or 1) * (L.alpha or 1))
    return ((a * 256 + ch(c[3])) * 256 + ch(c[2])) * 256 + ch(c[1])
end

local function sum(list) local t = 0; for _, v in pairs(list) do t = t + v.dmg; end return t; end

local function parts(p)
    return {
        Melee = p.melee.dmg, Ranged = p.ranged.dmg, ['Weapon skills'] = sum(p.ws), Magic = sum(p.magic),
        Abilities = sum(p.ja), Skillchains = p.sc.dmg, ['Added effects'] = p.add, Pet = p.pet.dmg,
    };
end

-- Draw helpers work in window-local positions; `ctx` carries the draw list and origin.
local ctx = {};
local function text(x, y, col, s) ctx.dl:AddText(F.text, S(14), { ctx.wx + x, ctx.wy + y }, u32(col), s); end
local function rtext(x, y, col, s) text(x - L.measure(s, F.text, 14), y, col, s); end

-- A section heading with a thin line; returns the y below it.
local function heading(x, y, w, title, right)
    text(x, y, GOLD, title);
    if right then rtext(x + w, y, DIM, right); end
    ctx.dl:AddLine({ ctx.wx + x, ctx.wy + y + ctx.lh + 3 }, { ctx.wx + x + w, ctx.wy + y + ctx.lh + 3 }, u32({ 0.79, 0.69, 0.42, 0.35 }), 1);
    return y + ctx.lh + 9;
end

-- Label/value pairs laid out in `cols` columns.
local function stats(x, y, w, cols, list)
    local cw = math.floor(w / cols);
    for i, kv in ipairs(list) do
        local cx = x + ((i - 1) % cols) * cw;
        local cy = y + math.floor((i - 1) / cols) * (ctx.lh + 4);
        text(cx, cy, DIM, kv[1]);
        rtext(cx + cw - 12, cy, kv[3] or WHITE, kv[2]);
    end
    return y + math.ceil(#list / cols) * (ctx.lh + 4) + 6;
end

-- A table: headers, column right edges (first column is left-aligned), rows of strings.
local function tbl(x, y, w, headers, edges, rows, limit)
    for i, h in ipairs(headers) do
        if i == 1 then text(x, y, DIM, h); else rtext(x + edges[i], y, DIM, h); end
    end
    y = y + ctx.lh + 4;
    for r, row in ipairs(rows) do
        if limit and r > limit then
            text(x, y, DIM, string.format('... and %d more', #rows - limit));
            y = y + ctx.lh + 3;
            break;
        end
        if r % 2 == 0 then
            ctx.dl:AddRectFilled({ ctx.wx + x - 4, ctx.wy + y - 1 }, { ctx.wx + x + w, ctx.wy + y + ctx.lh + 1 }, u32({ 1, 1, 1, 0.04 }), 2);
        end
        for i, cell in ipairs(row) do
            if i == 1 then text(x, y, WHITE, cell); else rtext(x + edges[i], y, WHITE, cell); end
        end
        y = y + ctx.lh + 3;
    end
    return y + 6;
end

local function sorted_named(list)
    local rows = {};
    for name, s in pairs(list) do rows[#rows + 1] = { name = name, s = s }; end
    table.sort(rows, function (a, b) return a.s.dmg > b.s.dmg; end);
    return rows;
end

-- The right-hand breakdown for one person. Returns the bottom y.
local function detail(p, x, y, w, seconds, group_total)
    -- Overview.
    y = heading(x, y, w, p.name, string.format('%s damage', commas(p.total)));
    local ml, rg = p.melee, p.ranged;
    local hits, tries = ml.hits + rg.hits, ml.hits + ml.miss + rg.hits + rg.miss;
    local crits = ml.crits + rg.crits;
    y = stats(x, y, w, 3, {
        { 'Share', pct(p.total, group_total) },
        { 'DPS', commas(p.total / math.max(seconds, 1)) },
        { 'Accuracy', pct(hits, tries) },
        { 'Critical rate', pct(crits, hits) },
        { 'Healing done', commas(p.heal.total), GREEN },
        { 'Damage taken', commas(p.taken.dmg), RED },
    });

    -- Where the damage came from: one bar split into colours, with a key.
    local pt = parts(p);
    if p.total > 0 then
        local bx, bw, bh = x, w, 12;
        local cx = bx;
        for _, k in ipairs(PART_ORDER) do
            local v = pt[k];
            if v > 0 then
                local seg = bw * v / p.total;
                ctx.dl:AddRectFilled({ ctx.wx + cx, ctx.wy + y }, { ctx.wx + cx + seg, ctx.wy + y + bh }, u32(PART_COLORS[k]), 0);
                cx = cx + seg;
            end
        end
        y = y + bh + 6;
        local kx = x;
        for _, k in ipairs(PART_ORDER) do
            local v = pt[k];
            if v > 0 then
                local label = string.format('%s %s', k, pct(v, p.total));
                local lw = L.measure(label, F.text, 14) + 22;
                if kx + lw > x + w then kx = x; y = y + ctx.lh + 4; end
                ctx.dl:AddRectFilled({ ctx.wx + kx, ctx.wy + y + 3 }, { ctx.wx + kx + 10, ctx.wy + y + 13 }, u32(PART_COLORS[k]), 2);
                text(kx + 14, y, WHITE, label);
                kx = kx + lw;
            end
        end
        y = y + ctx.lh + 12;
    end

    -- Melee.
    if ml.hits + ml.miss > 0 then
        y = heading(x, y, w, 'Melee', commas(ml.dmg));
        local list = {
            { 'Accuracy', pct(ml.hits, ml.hits + ml.miss) },
            { 'Critical rate', pct(ml.crits, ml.hits) },
            { 'Average hit', commas(ml.dmg / math.max(ml.hits, 1)) },
            { 'Lowest / highest', string.format('%s / %s', commas(ml.min or 0), commas(ml.max)) },
            { 'Best critical', commas(ml.crit_max) },
            { 'Swings per round', ml.rounds > 0 and string.format('%.2f', ml.swings / ml.rounds) or '-' },
            { 'Main hand', commas(ml.main) },
        };
        if ml.off > 0 then list[#list + 1] = { 'Off hand', commas(ml.off) }; end
        if ml.kick > 0 then list[#list + 1] = { 'Kicks', commas(ml.kick) }; end
        y = stats(x, y, w, 3, list);
    end

    -- Ranged.
    if rg.hits + rg.miss > 0 then
        y = heading(x, y, w, 'Ranged', commas(rg.dmg));
        y = stats(x, y, w, 3, {
            { 'Accuracy', pct(rg.hits, rg.hits + rg.miss) },
            { 'Critical rate', pct(rg.crits, rg.hits) },
            { 'Average hit', commas(rg.dmg / math.max(rg.hits, 1)) },
            { 'Lowest / highest', string.format('%s / %s', commas(rg.min or 0), commas(rg.max)) },
            { 'Shots', commas(rg.hits + rg.miss) },
        });
    end

    -- Weapon skills, spells, abilities and pet moves: one row each.
    local c = { 0, w * 0.52, w * 0.64, w * 0.76, w * 0.88, w };
    local ws = sorted_named(p.ws);
    if #ws > 0 then
        y = heading(x, y, w, 'Weapon skills', commas(sum(p.ws)));
        local rows = {};
        for _, r in ipairs(ws) do
            rows[#rows + 1] = { r.name, tostring(r.s.n) .. (r.s.miss > 0 and (' (' .. r.s.miss .. ' miss)') or ''),
                commas(r.s.dmg / math.max(r.s.n, 1)), commas(r.s.min or 0), commas(r.s.max), commas(r.s.dmg) };
        end
        y = tbl(x, y, w, { 'Name', 'Used', 'Average', 'Low', 'High', 'Total' }, c, rows, 8);
    end
    local mg = sorted_named(p.magic);
    if #mg > 0 then
        y = heading(x, y, w, 'Magic', commas(sum(p.magic)) .. (p.resists > 0 and string.format('  (%d resisted)', p.resists) or ''));
        local rows = {};
        for _, r in ipairs(mg) do
            rows[#rows + 1] = { r.name, tostring(r.s.n), commas(r.s.dmg / math.max(r.s.n, 1)), commas(r.s.max),
                r.s.burst > 0 and tostring(r.s.burst) or '-', commas(r.s.dmg) };
        end
        y = tbl(x, y, w, { 'Spell', 'Cast', 'Average', 'High', 'Bursts', 'Total' }, c, rows, 8);
    end
    local ja = sorted_named(p.ja);
    if #ja > 0 then
        y = heading(x, y, w, 'Abilities', commas(sum(p.ja)));
        local rows = {};
        for _, r in ipairs(ja) do
            rows[#rows + 1] = { r.name, tostring(r.s.n), commas(r.s.dmg / math.max(r.s.n, 1)), commas(r.s.min or 0), commas(r.s.max), commas(r.s.dmg) };
        end
        y = tbl(x, y, w, { 'Ability', 'Used', 'Average', 'Low', 'High', 'Total' }, c, rows, 6);
    end
    if p.sc.n > 0 or p.add > 0 then
        y = heading(x, y, w, 'Skillchains and added effects');
        y = stats(x, y, w, 3, {
            { 'Skillchains', tostring(p.sc.n) },
            { 'Skillchain damage', commas(p.sc.dmg) },
            { 'Best skillchain', commas(p.sc.max) },
            { 'Added effects', commas(p.add) },
        });
    end
    if p.pet.dmg > 0 then
        y = heading(x, y, w, 'Pet', commas(p.pet.dmg));
        local mv = sorted_named(p.pet.moves);
        if #mv > 0 then
            local rows = {};
            for _, r in ipairs(mv) do
                rows[#rows + 1] = { r.name, tostring(r.s.n), commas(r.s.dmg / math.max(r.s.n, 1)), commas(r.s.min or 0), commas(r.s.max), commas(r.s.dmg) };
            end
            y = tbl(x, y, w, { 'Move', 'Used', 'Average', 'Low', 'High', 'Total' }, c, rows, 6);
        else
            y = stats(x, y, w, 3, { { 'Melee', commas(p.pet.dmg) } });
        end
    end

    -- Defence.
    local tk = p.taken;
    local attacks = tk.hits + tk.evaded + tk.parried + tk.shadows;
    if attacks > 0 or tk.dmg > 0 then
        y = heading(x, y, w, 'Defence', commas(tk.dmg) .. ' taken');
        y = stats(x, y, w, 3, {
            { 'Hits taken', tostring(tk.hits) },
            { 'Evaded', pct(tk.evaded, attacks) },
            { 'Parried', pct(tk.parried, attacks) },
            { 'Shadows used', tostring(tk.shadows) },
            { 'From spells', commas(tk.spells) },
            { 'From TP moves', commas(tk.tp) },
        });
    end
    if p.heal.n > 0 then
        y = heading(x, y, w, 'Healing', commas(p.heal.total));
        y = stats(x, y, w, 3, {
            { 'Heals', tostring(p.heal.n) },
            { 'Average heal', commas(p.heal.total / math.max(p.heal.n, 1)) },
        });
    end
    return y;
end


-- 1.2.2: a small damage meter on the screen, above Gear & Bags (where the game's Target window used to sit): everyone's
-- damage this fight with a bar each, the total and damage a second, and a Reset button. Move & Lock: 'Damage'.
-- 1.2.11: the top damage dealers to party chat, as omni's /ddp did: numbers first, each column padded to the widest,
-- the name last (chat's letters aren't all the same width, so a name in the middle would push the columns out)
local function best_hit(p)
    local b = math.max(p.melee.max or 0, p.melee.crit_max or 0, p.ranged.max or 0, p.sc.max or 0)
    for _, l in ipairs({ p.ws, p.magic, p.ja }) do for _, v in pairs(l) do b = math.max(b, v.max or 0) end end
    return b
end
function T.post(count)
    count = math.max(1, math.min(18, math.floor(tonumber(count) or 6)))
    local rows, total = {}, 0
    for _, p in pairs(data.people) do if p.total > 0 then rows[#rows + 1] = p total = total + p.total end end
    table.sort(rows, function (a, b) return a.total > b.total end)
    local W = package.loaded['oc_tools']
    if #rows == 0 then if W then W.note('No damage recorded yet.') end return end
    local cells, w = {}, { 0, 0, 0, 0, 0 }
    for i, p in ipairs(rows) do
        if i > count then break end
        local hits = (p.melee.hits or 0) + (p.ranged.hits or 0)
        local swings = hits + (p.melee.miss or 0) + (p.ranged.miss or 0)
        local acc = swings > 0 and string.format('%d%%', math.floor(hits / swings * 100 + 0.5)) or 'n/a'
        local c = { i .. '.', commas(p.total), string.format('%.1f%%', p.total / total * 100), acc, commas(best_hit(p)), p.name }
        for k = 1, 5 do w[k] = math.max(w[k], #c[k]) end
        cells[#cells + 1] = c
    end
    local function pad(t, n) return string.rep(' ', n - #t) .. t end
    for _, c in ipairs(cells) do
        local line = string.format('%s  %s  %s  Acc %s  High %s  %s', pad(c[1], w[1]), pad(c[2], w[2]), pad(c[3], w[3]), pad(c[4], w[4]), pad(c[5], w[5]), c[6])
        if W and W.party then W.party(line, true) end
    end
end

local look = { a = 1 }
function T.box(cfg, gr)
    if cfg.dmg_box == false then return end
    local sw, sh = vana.ui.screen()
    local rows, total = {}, 0
    for _, p in pairs(data.people) do
        if p.total > 0 then rows[#rows + 1] = p total = total + p.total end
    end
    table.sort(rows, function (a, b) if a.total ~= b.total then return a.total > b.total end return a.name < b.name end)
    local shown = math.min(#rows, cfg.dmg_rows or 6)
    local w, head, rh = S(236), S(24), S(17)
    -- 1.2.9: hate on your target - who it's hitting (from the monster), and everyone's estimated share
    local hv = nil
    if cfg.dmg_hate ~= false then pcall(function ()
        local tg = vana.game.target()
        if not tg or not tg.index or tg.index == 0 then return end
        local e = vana.game.entity(tg.index)
        if not e or not e.is_monster or (e.hpp or 0) <= 0 then return end
        local on = nil
        if e.target_index and e.target_index ~= 0 then
            local te = vana.game.entity(e.target_index)
            on = te and te.name or nil
        end
        local m = hate[e.id]
        local list, sum_ = {}, 0
        if m then
            for who, pp in pairs(m.people) do
                local v = pp.ce + math.max(0, pp.ve - (os.clock() - pp.at) * 60)
                if v > 0 then list[#list + 1] = { who = who, v = v } sum_ = sum_ + v end
            end
        end
        if on and not (m and m.people[on]) then list[#list + 1] = { who = on, v = 0 } end
        table.sort(list, function (a, b) if (a.who == on) ~= (b.who == on) then return a.who == on end return a.v > b.v end)
        if #list == 0 and not on then return end
        hv = { mob = e.name, on = on, list = list, sum = sum_ }
    end) end
    local hrows = hv and math.min(#hv.list, 4) or 0
    local hate_h = hv and (S(20) + math.max(1, hrows) * S(15) + S(4)) or 0
    local h = head + math.max(1, shown) * rh + S(8) + hate_h
    local x, y
    if (cfg.dmg_x or -1) >= 0 and (cfg.dmg_y or -1) >= 0 then x, y = S(cfg.dmg_x), S(cfg.dmg_y)
    elseif gr then x, y = gr[1] + gr[3] / 2 - w / 2, gr[2] - S(6) - h
    else x, y = (sw or 1920) / 2 - w / 2, (sh or 1080) - S(300) end
    local mx, my = imgui.GetMousePos()
    local over = (mx and my and mx >= x and mx <= x + w and my >= y and my <= y + h) or not cfg.dmg_locked
    local want = (over or #rows == 0) and 1 or (cfg.dmg_idle_alpha or 0.75)
    look.a = look.a + (want - look.a) * math.min(1, (L.dt or 0.016) * 8)
    imgui.SetNextWindowPos({ x, y }, 1)
    imgui.SetNextWindowSize({ w, h }, 1)
    local saved = L.alpha
    L.alpha = (saved or 1) * look.a
    if imgui.Begin('##omnicore_dmgbox', nil, 1 + 2 + 8 + 16 + 32 + 128 + 256 + 65536) then
        local dl = imgui.GetWindowDrawList()
        local ok, err = pcall(function ()
            L.panel(dl, x, y, w, h, S(8), 0.6)
            -- the top line: DAMAGE, the total and a second, Reset
            local secs = math.max(data.active, 1)
            L.text_mid(dl, x + S(9), y + head / 2, 'DAMAGE', P.gold, F.semi, 11)
            local info = (#rows > 0) and (commas(total) .. '  ' .. commas(total / secs) .. '/s') or ''
            local bw, bh = S(46), S(17)
            local bx = x + w - S(6) - bw
            if L.button(dl, 'dmgbox_reset', bx, y + (head - bh) / 2, bw, bh, 'Reset', P.danger) then reset() end
            -- (1.2.11: Post - the top 6 to party chat)
            local pw = S(40)
            bx = bx - S(4) - pw
            if L.button(dl, 'dmgbox_post', bx, y + (head - bh) / 2, pw, bh, 'Post', P.accent) then T.post(cfg.dmg_post or 6) end
            if mx >= bx and mx <= bx + pw and my >= y and my <= y + head then L.tooltip('The top ' .. (cfg.dmg_post or 6) .. ' in party chat: damage, share, accuracy, highest hit') end
            if info ~= '' then
                L.text_mid(dl, bx - S(8) - L.measure(info, F.text, 11), y + head / 2, info, P.text2, F.text, 11)
            end
            -- the hate part, at the bottom
            if hv then
                local hy = y + head + math.max(1, shown) * rh + S(6)
                dl:AddLine({ x + S(6), hy }, { x + w - S(6), hy }, L.u32(P.line, 0.6), 1)
                local nm = hv.mob or ''
                local label = 'HATE'
                L.text_mid(dl, x + S(9), hy + S(10), label, P.danger, F.semi, 11)
                local on_t = hv.on and ('on ' .. hv.on) or 'nobody yet'
                local ow = L.measure(on_t, F.semi, 11)
                L.text_mid(dl, x + w - S(9) - ow, hy + S(10), on_t, hv.on and '#FF8A8A' or P.dim, F.semi, 11)
                local room = x + w - S(9) - ow - S(8) - (x + S(9) + L.measure(label, F.semi, 11) + S(8))
                while #nm > 3 and L.measure(nm, F.text, 11) > room do nm = nm:sub(1, -2) end
                L.text_mid(dl, x + S(9) + L.measure(label, F.semi, 11) + S(8), hy + S(10), nm, P.dim, F.text, 11)
                for i = 1, hrows do
                    local it = hv.list[i]
                    local ry = hy + S(20) + (i - 1) * S(15)
                    local cy = ry + S(7)
                    local f = (hv.sum > 0) and (it.v / hv.sum) or 0
                    local bl, br = x + S(6), x + w - S(6)
                    local has = it.who == hv.on
                    dl:AddRectFilled({ bl, ry + S(1) }, { bl + (br - bl) * f, ry + S(14) }, L.u32(has and '#D9504F' or '#8A6A3A', 0.5), S(3))
                    local pc = (hv.sum > 0) and string.format('~%d%%', math.floor(f * 100 + 0.5)) or ''
                    L.text_mid(dl, br - S(4) - L.measure(pc, F.semi, 11), cy, pc, '#FFFFFF', F.semi, 11)
                    L.text_mid(dl, bl + S(5), cy, (has and '> ' or '') .. it.who, has and '#FFB0B0' or '#FFFFFF', F.semi, 11)
                end
                if mx >= x and mx <= x + w and my >= hy and my <= y + h then
                    L.tooltip('Who the monster is hitting is read from the monster itself.\nThe shares are an estimate from damage, cures and hate abilities (Provoke, Flash...)\n- the server keeps the real numbers. Reset clears them.')
                end
            end
            if #rows == 0 then
                L.text_mid(dl, x + S(9), y + head + rh / 2, 'No damage yet - hit something!', P.dim, F.text, 12)
                return
            end
            local top = rows[1].total
            local me = nil
            pcall(function () local pa = vana.game.party() me = pa and pa.members and pa.members[1] and pa.members[1].name end)
            for i = 1, shown do
                local p = rows[i]
                local ry = y + head + (i - 1) * rh
                local cy = ry + rh / 2
                local f = top > 0 and p.total / top or 0
                local bl, br = x + S(6), x + w - S(6)
                local col = (p.name == me) and '#E0B04A' or ({ '#C24E4C', '#4F86D9', '#5BB56A', '#A26AD9', '#D98A3E', '#3FB2B2' })[(i - 1) % 6 + 1]
                dl:AddRectFilled({ bl, ry + S(1) }, { bl + (br - bl) * f, ry + rh - S(1) }, L.u32(col, 0.45), S(3))
                local pc = string.format('%d%%', math.floor(p.total / math.max(total, 1) * 100 + 0.5))
                local val = commas(p.total) .. '  ' .. pc
                local vw = L.measure(val, F.semi, 12)
                L.text_mid(dl, br - S(4) - vw, cy, val, '#FFFFFF', F.semi, 12)
                local nm, room = p.name, br - S(10) - vw - (bl + S(5))
                while #nm > 3 and L.measure(nm, F.semi, 12) > room do nm = nm:sub(1, -2) end
                L.text_mid(dl, bl + S(5), cy, nm, (p.name == me) and P.gold2 or '#FFFFFF', F.semi, 12)
                if mx >= bl and mx <= br and my >= ry and my < ry + rh then
                    local pr = parts(p)
                    local tip = { p.name .. ': ' .. commas(p.total) .. ' (' .. commas(p.total / secs) .. '/s)' }
                    for _, k in ipairs(PART_ORDER) do if (pr[k] or 0) > 0 then tip[#tip + 1] = ('  %s  %s'):format(k, commas(pr[k])) end end
                    tip[#tip + 1] = '(the Damage page under Combat has the rest)'
                    L.tooltip(table.concat(tip, '\n'))
                end
            end
        end)
        if not ok then local Hh = package.loaded['oc_health'] if Hh then Hh.note('the damage meter', err) end end
        if L.mover(dl, 'dmgbox', x, y, w, h, cfg, 'dmg_x', 'dmg_y', 'dmg_locked') then T.moved = true end
    end
    imgui.End()
    L.alpha = saved
end
T.reset = reset

function T.on_packet(id, d)
    if id ~= 0x028 then return end
    local ok, act = pcall(A.parse, d)
    if ok and act then pcall(on_action, act) end
end
T.commands = { damage = function (rest)
    rest = (rest or ''):lower()
    if rest == 'reset' then reset()
    elseif (rest == 'meter off' or rest == 'off') and T.cfg then T.cfg.dmg_box = false T.dirty = true
    elseif (rest == 'meter on' or rest == 'on' or rest == 'meter') and T.cfg then T.cfg.dmg_box = true T.dirty = true
    elseif rest:match('^hate') and T.cfg then T.cfg.dmg_hate = not rest:match('off$') T.dirty = true
    elseif rest:match('^post') then T.post(tonumber(rest:match('%d+')) or (T.cfg and T.cfg.dmg_post) or 6) end
end }
function T.tick(cfg) T.cfg = cfg end

-- Draws the page. `colors` is omni's colour table (for the bars).
function T.widgets(cfg, w_, h_)
    local colors = nil
    local W = w_ - S(16);
    ctx.lh = select(2, L.measure('Ag', F.text, 14)) or 14;
    ctx.dl = imgui.GetWindowDrawList();
    local x0, y0 = imgui.GetCursorPos();
    x0, y0 = x0 or 0, y0 or 0;
    ctx.wx, ctx.wy = imgui.GetWindowPos();
    ctx.wx = ctx.wx - (imgui.GetScrollX() or 0);
    ctx.wy = ctx.wy - (imgui.GetScrollY() or 0);

    local rows, total = {}, 0;
    for _, p in pairs(data.people) do
        if p.total > 0 or p.heal.total > 0 or p.taken.dmg > 0 then rows[#rows + 1] = p; total = total + p.total; end
    end
    table.sort(rows, function (a, b) if a.total ~= b.total then return a.total > b.total; end return a.name < b.name; end);
    local seconds = math.max(data.active, 1);

    -- Top line: totals and Reset.
    imgui.SetCursorPos({ x0, y0 });
    imgui.TextColored(C(P.gold2), 'Total');
    imgui.SameLine(0, 6); imgui.Text(commas(total));
    imgui.SameLine(0, 18); imgui.TextColored(C(P.gold2), 'Time');
    imgui.SameLine(0, 6); imgui.Text(string.format('%d:%02d', math.floor(data.active / 60), data.active % 60));
    imgui.SameLine(0, 18); imgui.TextColored(C(P.gold2), 'Group DPS');
    imgui.SameLine(0, 6); imgui.Text(commas(total / seconds));
    imgui.SameLine(W - 70);
    if imgui.Button('Reset##dmg_adv', { 64, 0 }) then reset(); selected = nil; return; end

    local top = y0 + ctx.lh + 14;
    if #rows == 0 then
        imgui.SetCursorPos({ x0, top });
        imgui.TextColored(C(P.dim), 'Nothing recorded yet. It starts counting when you or your party fight.');
        
        return;
    end
    if selected == nil or data.people[selected] == nil then
        local me = nil;
        pcall(function () me = vana.game.party().members[1].name end);
        selected = (me and data.people[me]) and me or rows[1].name;
    end

    -- Left: everyone, with a bar for their share. Click to see their breakdown.
    local listW = S(220);
    local rowH = ctx.lh + 12;
    local best = math.max(rows[1].total, 1);
    for i, p in ipairs(rows) do
        local ry = top + (i - 1) * (rowH + 4);
        local sel = (p.name == selected);
        local bg = sel and { 0.79, 0.69, 0.42, 0.30 } or { 1, 1, 1, 0.05 };
        ctx.dl:AddRectFilled({ ctx.wx + x0, ctx.wy + ry }, { ctx.wx + x0 + listW, ctx.wy + ry + rowH }, u32(bg), 4);
        local frac = p.total / best;
        local bar = (colors and colors.xp) or { 0.35, 0.55, 0.90, 1 };
        ctx.dl:AddRectFilled({ ctx.wx + x0 + 3, ctx.wy + ry + rowH - 5 },
            { ctx.wx + x0 + 3 + (listW - 6) * frac, ctx.wy + ry + rowH - 2 }, u32(bar), 2);
        text(x0 + 8, ry + 4, sel and GOLD or WHITE, string.format('%d. %s', i, p.name));
        rtext(x0 + listW - 8, ry + 4, DIM, pct(p.total, total));
        imgui.SetCursorPos({ x0, ry });
        if imgui.InvisibleButton('##dmg_pick' .. i, { listW, rowH }) then selected = p.name; end
        if imgui.IsItemHovered() then imgui.SetTooltip(string.format('%s: %s damage', p.name, commas(p.total))); end
    end
    local left_bottom = top + #rows * (rowH + 4);

    -- Right: the picked person's breakdown.
    local dx = x0 + listW + 16;
    local dw = W - listW - 22;
    ctx.dl:AddLine({ ctx.wx + dx - 9, ctx.wy + top }, { ctx.wx + dx - 9, ctx.wy + math.max(left_bottom, top + 40) }, u32({ 0.79, 0.69, 0.42, 0.25 }), 1);
    local bottom = detail(data.people[selected], dx, top, dw, seconds, total);

    local h = math.max(left_bottom, bottom) + 6;
    imgui.SetCursorPos({ x0, h });
    imgui.Dummy({ 1, 1 });
end


return T
