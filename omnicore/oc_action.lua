-------------------------------------------------------------------------------
-- Omni Core: the action packet (0x028) - parser and damage classes (ported from omni's omni_action.lua)
--   { actor_id, category, param, recast, targets = { { id, actions = { { message, param, reaction, animation,
--     effect, add = { message, param, animation }?, spike = {...}? } } } } }
-------------------------------------------------------------------------------

local A = {}

-- `len` bits from bit `off`, least significant first
local function bits(data, off, len)
    local value, mul = 0, 1
    for i = 0, len - 1 do
        local p = off + i
        local byte = data:byte(math.floor(p / 8) + 1) or 0
        if math.floor(byte / 2 ^ (p % 8)) % 2 == 1 then value = value + mul end
        mul = mul * 2
    end
    return value
end

function A.parse(data)
    local size = #data * 8
    local pos = 40 -- (4-byte header + 1 length byte)
    local function take(n)
        if pos + n > size then pos = size return 0 end
        local v = bits(data, pos, n)
        pos = pos + n
        return v
    end
    local act = { targets = {} }
    act.actor_id = take(32)
    local target_count = take(6)
    take(4)
    act.category = take(4)
    act.param = take(16)
    take(16)
    act.recast = take(32)
    for _ = 1, target_count do
        local target = { actions = {} }
        target.id = take(32)
        local n = take(4)
        for _ = 1, n do
            local a = {}
            a.reaction = take(5)
            a.animation = take(12)
            a.effect = take(7)
            a.knockback = take(3)
            a.param = take(17)
            a.message = take(10)
            take(31)
            if take(1) == 1 then a.add = { animation = take(10), param = take(17), message = take(10) } end
            if take(1) == 1 then a.spike = { animation = take(10), param = take(14), message = take(10) } end
            target.actions[#target.actions + 1] = a
        end
        act.targets[#act.targets + 1] = target
    end
    return act
end

local function set(list) local o = {} for _, v in ipairs(list) do o[v] = true end return o end
local MELEE = set { 1, 67 }
local RANGED = set { 352, 353, 576, 577, 157 }
local WEAPONSKILL = set { 185, 197 }
local MAGIC = set { 2, 252, 264 }
local ABILITY = set { 110, 317, 77 }
local MISS = set { 15, 354, 188 }
local ADD_EFFECT = set { 163, 229 }
local SKILLCHAIN = set { 288, 289, 290, 291, 292, 293, 294, 295, 296, 297, 298, 299, 300, 301, 302,
    385, 386, 387, 388, 389, 390, 391, 392, 393, 394, 395, 396, 397, 398, 732, 767, 768, 769, 770 }

function A.classify(m)
    if MELEE[m] then return 'melee' end
    if RANGED[m] then return 'ranged' end
    if WEAPONSKILL[m] then return 'ws' end
    if MAGIC[m] then return 'magic' end
    if ABILITY[m] then return 'ability' end
    if MISS[m] then return 'miss' end
end
function A.classify_add(m)
    if SKILLCHAIN[m] then return 'skillchain' end
    if ADD_EFFECT[m] then return 'add' end
end

-- your party / alliance (server id -> { name, main, sub, slot }) and you, refreshed every 2 s
local roster = { at = -9, list = {}, me = nil, me_name = nil }
function A.party(now)
    if now - roster.at < 2 then return roster end
    roster.at, roster.list = now, {}
    pcall(function ()
        local p = vana.game.party()
        for i = 1, 18 do
            local m = p and p.members and p.members[i]
            if m and m.active and m.id and m.id ~= 0 then
                roster.list[m.id] = { name = m.name, main = m.main_job, sub = m.sub_job, slot = i }
                if i == 1 then roster.me, roster.me_name = m.id, m.name end
            end
        end
    end)
    return roster
end

-- a monster's name by its server id (its target index is the id's low 12 bits)
function A.name_of(id)
    if type(id) ~= 'number' then return nil end
    local ok, e = pcall(vana.game.entity, id % 0x1000)
    if ok and e and e.id == id and e.name and e.name ~= '' then return e.name end
    return nil
end

return A
