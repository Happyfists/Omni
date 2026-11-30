-------------------------------------------------------------------------------
-- Omni Core: where you are on the map, as the map's own square - "F-7" (Omni Core's own code, MIT - see LICENSE).
--   The game works it out itself for <pos> in chat: every so often, when you've moved, Omni Core asks it with an
--   /echo (only on your own screen - nothing is sent) and keeps the answer out of the chat. Shown under the compass
--   ring. /oc grid on | off
-------------------------------------------------------------------------------

local T = { id = 'grid', name = 'Map square', icon = 'map', hidden = true }
T.now = nil      -- 'F-7', or nil when the zone has no map
local st = { at = -100, x = nil, y = nil, zone = nil, asked = nil }
local MARK = 'OCPOS'

local function clock() local ok, t = pcall(function () return vana.time.clock() end) return ok and t or os.clock() end

function T.tick(cfg)
    if cfg.compass_grid == false then T.now = nil return end
    local now = clock()
    -- (1.2.23: answers came before but stopped - try again every 2 minutes or on a new zone. If the game never
    -- answered at all, stay quiet: those /echo lines would show in the chat)
    if st.dead and (st.never or not st.ever) then return end
    if st.dead then
        local sok, _, z = pcall(vana.game.self)
        if now - (st.dead_at or 0) < 120 and (not sok or z == st.zone) then return end
        st.dead, st.missed, st.asked, st.at = nil, 0, nil, -100
    end
    if st.asked and now - st.asked < 4 then return end      -- an answer on its way
    -- (asked 3 times and no answer ever came back through the chat: this game doesn't hand /echo lines to addons,
    -- so stop asking - never more than those 3 lines in the chat)
    if st.asked and not st.ever then
        st.missed = (st.missed or 0) + 1
        if st.missed >= 3 then st.dead, st.dead_at = true, now T.now = nil return end
    end
    -- (where you stand: as the compass ring last saw you - it only shows under the ring anyway)
    local K = package.loaded['oc_compass']
    local e = K and K.me_pos
    local zok, zoning = pcall(vana.game.zoning)
    if not e or not e.x or (zok and zoning) then return end
    local sok, _, zone = pcall(vana.game.self)
    if not sok then zone = nil end
    local moved = (not st.x) or math.abs(e.x - st.x) + math.abs(e.y - st.y) > 3 or zone ~= st.zone
    -- when you've moved (at most every 2 s), and once every 30 s anyway
    if (moved and now - st.at > 2) or now - st.at > 30 then
        st.at, st.x, st.y, st.zone, st.asked = now, e.x, e.y, zone, now
        pcall(vana.chat.run, '/echo ' .. MARK .. ' <pos>')
    end
end

function T.on_text(mode, text)
    if type(text) ~= 'string' or not text:find(MARK, 1, true) then return false end
    st.asked, st.ever = nil, true
    local rest = text:sub(text:find(MARK, 1, true) + #MARK)
    -- (<pos> came back as it was typed: this game doesn't fill it in for /echo - stop asking)
    if rest:find('<pos>', 1, true) then st.dead, st.never = true, true T.now = nil return true end
    local a, n = rest:match('([A-Za-z])%s*%-%s*(%d+)')
    T.now = a and (a:upper() .. '-' .. n) or nil
    return true -- kept out of the chat
end

T.commands = { grid = function (rest)
    local cfg = T.cfg
    if not cfg then return end
    rest = (rest or ''):lower()
    cfg.compass_grid = not (rest == 'off')
    if rest == '' then cfg.compass_grid = true end
    T.dirty = true
    if T.note then T.note('Map square under the compass: ' .. (cfg.compass_grid and 'on' or 'off')) end
end }
local tick0 = T.tick
T.tick = function (cfg) T.cfg = cfg return tick0(cfg) end

return T
