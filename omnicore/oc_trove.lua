-------------------------------------------------------------------------------
-- Omni Core: omni's Trove screens (Trove by Loxley, MIT - TROVE_LICENSE in omni's folder), through omni's own
-- trove_host.lua on VanaCore's Ashita layer (oc_ashim): Dailies, Codex, Sea (Lumoria), Character (Profile, Magic),
-- Currency's Points, Ventures' VNM Armor. Trove loads the first time one of its pages opens; from then on it's fed
-- the game's packets (as omni feeds it) and told which of its screens is showing.
-------------------------------------------------------------------------------

local A = require('oc_ashim')
local O = { host = nil, err = nil, loaded = false, active = nil }

-- (0.19.12: a failed load is written to VanaCore's log with where it happened, and can be tried again)
local function trace(e) return tostring(e) .. '\n' .. debug.traceback('', 2) end
local function host(note)
    if O.host or O.err then return O.host end
    local ok, h = xpcall(function () return A.require('trove_host', note) end, trace)
    if ok and type(h) == 'table' then O.host = h
    else
        O.err = tostring(h)
        pcall(vana.log, 'omnicore: Trove did not load: ' .. O.err)
    end
    return O.host
end
local function section(label)
    local h = O.host
    if not h then return nil end
    for _, s in ipairs(h.sections or {}) do if s.label == label then return s end end
    return nil
end

-- 0.19.16: Trove in Omni Core's chosen theme (its own navy-and-gold one replaced), made again when the theme changes
local L = require('oc_look')
local function c(hex, a)
    local h = hex:gsub('#', '')
    return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255, a or 1 }
end
local function theme_from(P)
    local m = function (a, b, t) return L.mix(a, b, t) end
    return {
        windowBg = c(P.glass, 0.95), windowTitleBg = c(P.glass2, 0.95), windowTitleBgAct = c(P.glass2, 0.98),
        windowBorder = c(P.edge, 0.6), childBg = c(P.glass2, 0.45), tooltipBg = c(P.glass, 0.97), panelBg = c(P.glass, 0.95),
        frameBg = c(P.well, 0.9), frameBgHovered = c(P.glass2, 0.9),
        scrollbarBg = c(P.glass, 0.3), scrollbarGrab = c(P.edge, 0.8), scrollbarHover = c(P.accent, 0.6), scrollbarActive = c(P.accent, 0.9),
        tab = c(P.glass2, 0.9), tabHovered = c(m(P.glass2, P.accent, 0.35)), tabActive = c(m(P.glass2, P.accent, 0.55)),
        selectHeader = c(P.accent, 0.18), selectHovered = c(P.accent, 0.28), selectActive = c(P.accent, 0.4),
        header = c(P.accent), accent = c(P.accent), dimmed = c(P.dim), white = c(P.text), desc = c(P.text2),
        yellow = c(P.gold2), blue = c('#8EC5FF'), green = c(P.ok), red = c(P.danger),
        statusOk = c(P.ok), statusErr = c(P.danger), statusWarn = c(P.warn),
        rare = c(P.gold), ex = c(P.ok), rareBg = c(P.gold, 0.25), exBg = c(P.ok, 0.2), qty = c(P.gold2), qtyLow = c(P.warn),
        empty = c(P.dim, 0.75), slotText = c(P.text2), jobText = c(P.text2),
        category = c(P.accent2), headerBg = c(P.glass2, 0.9), catBtnBg = c(P.glass2, 0.9), selected = c(m(P.glass2, P.accent, 0.3), 0.9),
        searchHint = c(P.faint), breadcrumb = c(P.text2),
        btnPrimary = c(m(P.glass2, P.accent, 0.35), 0.95), btnPrimaryHover = c(m(P.glass2, P.accent, 0.5)), btnPrimaryActive = c(m(P.glass2, P.accent, 0.7)),
        btnDimmed = c(P.glass2, 0.4),
        btnFeature = c(P.glass2, 0.95), btnFeatureHover = c(m(P.glass2, P.accent, 0.3)), btnFeatureActive = c(m(P.glass2, P.accent, 0.5)),
        btnPositive = c(m(P.glass2, P.ok, 0.35), 0.95), btnPositiveHover = c(m(P.glass2, P.ok, 0.5)), btnPositiveActive = c(m(P.glass2, P.ok, 0.7)),
        btnBack = c(P.glass2, 0.9), btnBackHover = c(m(P.glass2, P.accent, 0.3)), btnBackActive = c(m(P.glass2, P.accent, 0.5)),
        currencyName = c(P.gold2), currencyTotal = c(P.gold2), currencyBrk = c(P.dim),
        pointsGroup = c(P.accent), pointsLabel = c(P.text), pointsValue = c(P.gold2),
        alertGlow = c(P.gold), ownedTick = c(P.ok), notOwned = c(m(P.glass2, P.danger, 0.25)), dimText = c(P.faint),
    }
end
local function sync_theme(h)
    local ui = h and h.ui
    if not ui or not ui.setTheme then return end
    if O.theme_id == L.theme then return end
    -- (keys Trove has that aren't above keep its own colours: start from its current theme)
    local t = {}
    pcall(function () for k, v in pairs(ui.getTheme and ui.getTheme() or {}) do t[k] = v end end)
    for k, v in pairs(theme_from(L.P)) do t[k] = v end
    ui.setTheme(t)
    ui._themeVersion = (ui._themeVersion or 0) + 1
    O.theme_id = L.theme
end

-- the pages: { id, name, Trove's section label }
local PAGES = {
    { 'trove_dailies', 'Dailies', 'Dailies' }, { 'trove_codex', 'Codex', 'Codex' }, { 'trove_sea', 'Sea', 'Sea' },
    { 'trove_profile', 'Profile', 'Character' }, { 'trove_magic', 'Magic', 'Magic' }, { 'trove_points', 'Points', 'Points' },
    { 'trove_vnm', 'VNM Armor', 'VNM Armor' },
}

function O.tools(W)
    local note = function (t) if W then W.note(t) end end
    local list = {}
    for i, pg in ipairs(PAGES) do
        local T = { id = pg[1], name = pg[2], icon = 'gem', widgets = true }
        function T.widgets(cfg, w, h)
            local hst = host(note)
            if not hst then
                vana.imgui.TextColored({ 1, 0.5, 0.5, 1 }, 'Trove did not load: ' .. tostring(O.err):match('^[^\n]*'))
                if vana.imgui.Button('Try again##oc_trove_retry') then O.err = nil end
                return
            end
            if not O.loaded then
                O.loaded = true
                local okl, el = xpcall(hst.load, trace)
                if not okl then pcall(vana.log, 'omnicore: Trove load(): ' .. tostring(el)) end
            end
            pcall(sync_theme, hst)
            local sec = section(pg[3])
            if not sec then vana.imgui.TextColored({ 1, 0.5, 0.5, 1 }, pg[3] .. ' is not in Trove.') return end
            O.active, O.active_at = sec, os.clock()
            local ok, e = pcall(hst.render, sec)
            if not ok then vana.imgui.TextColored({ 1, 0.5, 0.5, 1 }, pg[2] .. ': ' .. tostring(e)) end
        end
        -- (the first page also feeds Trove and tells it which screen is up)
        if i == 1 then
            function T.tick()
                if not O.host or not O.loaded then return end
                local showing = (O.active and os.clock() - (O.active_at or 0) < 0.25) and O.active or nil
                pcall(O.host.frame, showing)
            end
            function T.on_packet(id, data)
                if O.host and O.loaded then
                    pcall(O.host.packet_in, { id = id, data = data, data_raw = data, data_modified = data, size = #data, injected = false, blocked = false })
                end
            end
        end
        list[#list + 1] = T
    end
    return list
end

return O
