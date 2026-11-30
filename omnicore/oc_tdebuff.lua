-------------------------------------------------------------------------------
-- Omni Core: what's on your target, for the target bar.
-- Omni Core's own code (MIT, see LICENSE). Written fresh for 1.1.0 in place of the earlier port of omni_status.
--
--   You            : your own buff list.
--   A party member : the party's buff list the game keeps (oc_buffs, packet 0x076).
--   A monster      : the game never says what's on a monster, so it's worked out from the battle itself -
--                    an action (0x028) whose message means "<target> receives the effect of <status>" adds that
--                    status with an estimated end; a message (0x029) meaning "wears off" takes it away, and one
--                    meaning the monster was defeated clears it. Dia / Bio arrive as damage, so they're known by the
--                    spell. Kept over a reload of Omni Core (tdebuff.txt).
-------------------------------------------------------------------------------

local A = require('oc_action')
local D = { id = 'tdebuff', name = 'Target debuffs', hidden = true }

-- The game's battle message numbers that matter here (facts of the game's message table).
local function list_to_set(t) local s = {} for i = 1, #t do s[t[i]] = true end return s end
local LANDS = list_to_set({ 160, 164, 166, 186, 194, 203, 205, 230, 236, 237, 266, 267, 268, 269, 271, 272, 277, 278,
    279, 280, 319, 320, 375, 412, 645, 754, 755, 804 })
local WEARS_OFF = list_to_set({ 64, 159, 168, 204, 206, 321, 322, 341, 342, 343, 344, 350, 378, 531, 647, 805, 806 })
local DEFEATED = list_to_set({ 6, 20, 97, 113, 406, 605, 646 })
local SPELL_HIT = list_to_set({ 2, 252, 264, 265 })

-- How long an effect is expected to last, by the spell that put it on (seconds). Anything not here: 5 minutes.
local LASTS = {}
local function lasts(seconds, ...) for _, id in ipairs({ ... }) do LASTS[id] = seconds end end
lasts(5,   252)                                   -- Stun
lasts(60,  258, 362)                              -- Bind, Bindga
lasts(90,  253, 259, 273, 274)                    -- Sleep, Sleep II, Sleepga, Sleepga II
lasts(120, 58, 80, 216, 59, 359, 235, 236, 237, 238, 239, 240) -- Paralyze I/II, Gravity, Silence, -ga, Burn..Drown
lasts(180, 56, 79, 254, 276)                      -- Slow I/II, Blind I/II
for spell = 220, 229 do LASTS[spell] = 120 end    -- Poison, Poison II, Poisonga...

-- Dia (status 134) and Bio (135) replace each other; their length goes by tier
local DIA_BIO = { [23] = { 134, 60 }, [33] = { 134, 60 }, [24] = { 134, 120 }, [25] = { 134, 150 },
    [230] = { 135, 60 }, [231] = { 135, 120 }, [232] = { 135, 150 } }

-- monster server id -> { [status] = os.time() it's expected to end }
local on_mob = {}

local function mark(target, status, ends)
    local t = on_mob[target]
    if not t then t = {} on_mob[target] = t end
    t[status] = ends
end

local function battle(act)
    local now = os.time()
    for _, tgt in ipairs(act.targets or {}) do
        for _, hit in ipairs(tgt.actions or {}) do
            if act.category == 4 and SPELL_HIT[hit.message] and DIA_BIO[act.param] then
                local db = DIA_BIO[act.param]
                mark(tgt.id, db[1] == 134 and 135 or 134, nil)
                mark(tgt.id, db[1], now + db[2])
            elseif LANDS[hit.message] and (hit.param or 0) > 0 then
                mark(tgt.id, hit.param, now + (LASTS[act.param] or 300))
            end
        end
    end
end

local function le(d, at, n)
    local v, mul = 0, 1
    for i = 0, n - 1 do v = v + (d:byte(at + i + 1) or 0) * mul mul = mul * 256 end
    return v
end
local function message(d)
    if #d < 0x1A then return end
    local target, param, msg = le(d, 0x08, 4), le(d, 0x0C, 4), le(d, 0x18, 2)
    if DEFEATED[msg] then on_mob[target] = nil
    elseif WEARS_OFF[msg] and on_mob[target] then on_mob[target][param] = nil end
end

function D.on_packet(id, data)
    if id == 0x028 then
        local ok, act = pcall(A.parse, data)
        if ok and act then pcall(battle, act) end
    elseif id == 0x029 then
        pcall(message, data)
    elseif id == 0x00A then
        on_mob = {}
    end
end

-- kept over a reload: written when Omni Core goes, read when it starts (what's run out is dropped)
local FILE = (addon and addon.path or '.'):gsub('[\\/]+$', '') .. '\\tdebuff.txt'
pcall(function ()
    local f = io.open(FILE, 'r')
    if not f then return end
    local now = os.time()
    for line in f:lines() do
        local a, b, c = line:match('^(%d+) (%d+) (%d+)')
        a, b, c = tonumber(a), tonumber(b), tonumber(c)
        if a and b and c and c > now then mark(a, b, c) end
    end
    f:close()
end)
pcall(vana.events.on, 'unload', function ()
    pcall(function ()
        local f = io.open(FILE, 'w')
        if not f then return end
        local now = os.time()
        for mob, t in pairs(on_mob) do
            for status, ends in pairs(t) do
                if ends and ends > now then f:write(mob, ' ', status, ' ', ends, '\n') end
            end
        end
        f:close()
    end)
end)

-- what's on the entity, for the target bar: { { id = status, left = seconds or nil }, ... }
function D.on(e, U)
    local out = {}
    if not e or not e.id then return out end
    local me = nil
    pcall(function () me = vana.game.party().members[1].id end)
    if me and e.id == me then
        local ok, p = pcall(vana.game.player)
        if ok and p and type(p.buffs) == 'table' then
            for i = 0, 32 do
                local b = p.buffs[i]
                if type(b) == 'number' and b > 0 and b ~= 255 and b < 1024 then out[#out + 1] = { id = b } end
            end
        end
        return out
    end
    local theirs = U and U.party_of and U.party_of(e.id)
    if theirs then
        for _, b in ipairs(theirs) do out[#out + 1] = { id = b } end
        return out
    end
    local t = on_mob[e.id]
    if t then
        local now = os.time()
        for status, ends in pairs(t) do
            if ends and ends > now then out[#out + 1] = { id = status, left = ends - now } else t[status] = nil end
        end
        table.sort(out, function (a, b) return a.id < b.id end)
    end
    return out
end

return D
