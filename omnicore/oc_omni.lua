-------------------------------------------------------------------------------
-- Omni Core: omni's bigger pages, run from omni's own files (read from omni's folder, never changed) on VanaCore's
-- own Ashita layer (oc_ashim). Each loads the first time its page is opened, so nothing runs twice by surprise.
--   Quests                                   omni_quests (qdata\ from FFXI Journal by AndreYMods, MIT)
--   Abyssea: Procs, Weapons, Empyrean, Chests, Augments, Atma, NM Pops
--                                            omni_abyssea / abyweapons / abyempy / pyxis / abyatma / abypops (abydata\
--                                            from Abyssea Tracker - CatsEyeXI Edition by IntegReady, and Abystagger)
--   Sea > AV                                 omni_av (AVHelper by ClutchHawks, MIT)
--   Gear > Automaton, Blue Magic             omni_pup, omni_blu
--   Character > Craftbook                    omni_craftbook (Craftbook by Happys; recipes
--                                            from the LandSandBoat database, GPL v3)
--   Tools > SideKick UI                      omni_healer_ui + omni_sidekick (Sidekick by seekey13, MIT) - personal
--   Tools > Happy Translate                  omni_translate (+ omni_pinyin)
--   Options > SCH Bar, Spell lines           omni_schbar, omni_fx (targetlines maths by Jyouya)
--   omni's settings for these live in Omni Core's own (cfg.omni), not omni's file.
-------------------------------------------------------------------------------

local A = require('oc_ashim')
local O = {}

function O.tools(W)
    local note = function (t) if W then W.note(t) end end
    local list = {}
    local function settings_of(cfg)
        cfg.omni = cfg.omni or {}
        return cfg.omni
    end
    local function opts_of(cfg, T)
        return { settings = settings_of(cfg), save = function () T.dirty = true end }
    end
    local function add(spec)
        spec.note = note
        local T = A.tool(spec)
        list[#list + 1] = T
        return T
    end
    local imgui = vana.imgui
    local red = { 1, 0.5, 0.5, 1 }

    -- (Omni Core's copy of omni_quests: a picture for every area; pictures drawn by Trove's image loader, as omni does)
    local function trove_image()
        local ok, h = pcall(A.require, 'trove_host', note)
        return ok and type(h) == 'table' and h.image or nil
    end
    add({ id = 'quests', name = 'Quests', icon = 'scroll', file = 'omni_quests.lua', lazy = true,
        path = (addon and addon.path or ''):gsub('[\\/]+$', '') .. '\\omni_quests.lua',
        render = function (mod) mod.render(trove_image()) end })

    -- the SCH bar (and others) take the game's status pictures from 'omni_status': Omni Core's own loader stands in
    if package.loaded['omni_status'] == nil then
        package.loaded['omni_status'] = { icon = function (id) local U = package.loaded['oc_buffs'] return U and U.icon and U.icon(id) end }
    end

    -- Abyssea: one page per part, like omni's tabs
    local aby
    aby = add({ id = 'abyssea', name = 'Abyssea', icon = 'skull', file = 'omni_abyssea.lua', lazy = true,
        subs = { 'Procs', 'Weapons', 'Empyrean', 'Chests', 'Augments', 'Atma' },
        render = function (mod, cfg, w, h, sub)
            local opts = opts_of(cfg, aby)
            local function part(name, fn)
                local ok, m = pcall(A.require, name, note)
                if not ok or type(m) ~= 'table' then imgui.TextColored(red, sub .. ' could not load: ' .. tostring(m)) return end
                local ok2, e = pcall(fn, m)
                if not ok2 then imgui.TextColored(red, sub .. ': ' .. tostring(e)) end
            end
            if sub == 'Weapons' then part('omni_abyweapons', function (m) m.render(opts) end)
            elseif sub == 'Empyrean' then part('omni_abyempy', function (m) m.render(opts) end)
            elseif sub == 'Chests' then part('omni_pyxis', function (m) m.render() end)
            elseif sub == 'Augments' then part('omni_pyxis', function (m) if m.render_augs then m.render_augs() end end)
            elseif sub == 'Atma' then part('omni_abyatma', function (m) m.render(opts) end)
            elseif sub == 'NM Pops' then part('omni_abypops', function (m) m.render(opts) end)
            else mod.render_procs(opts) end
        end,
        frame = function (mod, cfg) if mod.render_popout then mod.render_popout(opts_of(cfg, aby)) end end })

    -- Abyssea NM pops: in HNMs with the other pop pages, as omni has it
    local abp
    -- (its NM / pop / drop data is Abyssea Tracker's (IntegReady), which has no licence to share, so the public version
    -- hasn't got it: the page shows only if abydata\abyssea_data.lua is there)
    local has_pops = false
    pcall(function () local f = io.open(A.omni_dir() .. 'abydata\\abyssea_data.lua', 'rb') if f then f:close() has_pops = true end end)
    abp = add({ id = 'abypops', name = 'Abyssea NM Pops', icon = 'skull', file = 'omni_abypops.lua', lazy = true, hidden = not has_pops,
        render = function (mod, cfg) mod.render(opts_of(cfg, abp)) end })

    add({ id = 'av', name = 'AV', icon = 'crown', file = 'omni_av.lua', lazy = true,
        render = function (mod) mod.draw_tab(nil) end })

    local pup
    pup = add({ id = 'pup', name = 'Automaton', icon = 'robot', file = 'omni_pup.lua', lazy = true,
        after = function (mod) mod.get_settings = function () return settings_of(pup.cfg or {}) end end,
        render = function (mod) mod.render() end })
    local blu
    blu = add({ id = 'blu', name = 'Blue Magic', icon = 'droplet', file = 'omni_blu.lua', lazy = true,
        after = function (mod) mod.get_settings = function () return settings_of(blu.cfg or {}) end end,
        render = function (mod) mod.render() end })

    add({ id = 'craftbook', name = 'Craftbook', icon = 'hammer', file = 'omni_craftbook.lua', lazy = true,
        render = function (mod)
            mod.render(540)
        end })

    local tr
    tr = add({ id = 'translate', name = 'Happy Translate', icon = 'language', file = 'omni_translate.lua',
        path = (addon and addon.path or ''):gsub('[\\/]+$', '') .. '\\omni_translate.lua',   -- (1.2.22: Omni Core's copy - mixed lines)
        -- 0.19.11: loaded when Omni Core starts (omni itself is no longer loaded), so incoming lines and /zl work
        -- without opening the page; its unload stops the helper again (only Omni Core uses it now)
        render = function (mod)
            if mod.enabled then
                local on = { mod.enabled() }
                if imgui.Checkbox('Happy Translate on##oct_tr_on', on) then mod.set(on[1]) end
            end
            mod.render()
        end })

    local sch
    sch = add({ id = 'schbar', name = 'SCH Bar', icon = 'book', file = 'omni_schbar.lua', lazy = true,
        path = (addon and addon.path or ''):gsub('[\\/]+$', '') .. '\\omni_schbar.lua',   -- (1.2.28: Omni Core's copy - moving burst pictures)
        render = function (mod, cfg)
            mod.settings = settings_of(cfg)
            mod.render_page(opts_of(cfg, sch))
        end,
        frame = function (mod, cfg)
            mod.settings = settings_of(cfg)
            mod.render_bar(opts_of(cfg, sch))
        end })

    add({ id = 'fx', name = 'Spell lines', icon = 'wand-magic-sparkles', file = 'omni_fx.lua', lazy = true,
        after = function (mod, T) mod.settings = settings_of(T.cfg or {}) end,
        render = function (mod, cfg)
            mod.settings = settings_of(cfg)
            imgui.TextColored({ 0.62, 0.66, 0.80, 1 }, 'Lines from you to what you cast on, with an animation per element (from omni).')
            imgui.TextColored({ 0.62, 0.66, 0.80, 1 }, 'Opening this page switched them on for this session. Test one:')
            for _, k in ipairs({ 'fire', 'ice', 'wind', 'earth', 'thunder', 'water', 'light', 'dark', 'cure' }) do
                if imgui.SmallButton(k .. '##ocfx_' .. k) then pcall(mod.test, k) end
                imgui.SameLine(0, 6)
            end
            imgui.NewLine()
        end })

    -- SideKick UI (omni's Happy Healer, renamed in Omni Core's own copies): Sidekick's engine is only started when you turn it on here (omni's own must be off)
    local hh = { ok = nil, sk = nil, hui = nil, err = nil }
    -- 1.2.37 (the author: "a click bar to stop sidekick completely"): stop it (/hh stop), let it save (its unload), then take
    -- away every handler it registered, so nothing of it runs until "Turn it on" again
    local function sidekick_off()
        hh.off_wanted = nil
        if not hh.ok then return end
        if hh.on_at and os.clock() - hh.on_at < 2 then return end   -- (1.2.38: a double-click on "Turn it on")
        for _, f in ipairs(hh.cmds or {}) do pcall(f, { command = '/hh stop', blocked = false, mode = 0 }) end
        for _, f in ipairs(hh.unloads or {}) do pcall(f) end
        local env = A.compat_env(note)
        local ev = env and env.ashita and env.ashita.events
        for _, r in ipairs(hh.regs or {}) do
            if ev and ev.unregister then pcall(ev.unregister, r[1], r[2]) end
        end
        -- (1.2.38: SideKick's files stay loaded - Lua only runs them once - so "Turn it on" puts these same handlers
        -- back and runs its load steps again; 1.2.37 forgot them and Start did nothing after an Off)
        hh.parked = { sk = hh.sk, regs = hh.regs, loads = hh.loads, cmds = hh.cmds, unloads = hh.unloads }
        hh.ok, hh.sk, hh.err, hh.regs, hh.cmds, hh.unloads, hh.loads = nil, nil, nil, nil, nil, nil, nil
        note('SideKick is off. Tools > SideKick UI > Turn it on to start it again.')
    end
    O.sidekick_tick = function () if hh.off_wanted then pcall(sidekick_off) end end

    local healer
    healer = add({ id = 'healer', name = 'SideKick UI', icon = 'heart-pulse', file = 'omni_healer_ui.lua', lazy = true,
        path = (addon and addon.path or ''):gsub('[\\/]+$', '') .. '\\omni_healer_ui.lua',   -- (Omni Core's copy: "Happy Healer" renamed SideKick UI)
        render = function (mod, cfg)
            imgui.TextColored({ 0.90, 0.78, 0.40, 1 }, "SideKick UI: Sneaky's Sidekick, just easier to use.")
            imgui.SameLine(0, 10)
            imgui.TextColored({ 0.55, 0.57, 0.66, 0.85 }, '(Based on Sidekick by seekey13, MIT.)')
            if hh.ok == nil then
                imgui.TextColored({ 0.62, 0.66, 0.80, 1 }, "SideKick UI is off. Turn omni's Happy Healer off first - two would both cast.")
                if imgui.Button('Turn it on##ochh_on') then
                    local env = A.compat_env(note)
                    local ev = env and env.ashita and env.ashita.events
                    hh.on_at = os.clock()
                    if hh.parked and hh.real_reg then
                        -- (1.2.38) back on after an Off: SideKick's files are still loaded (Lua only runs them once),
                        -- so the same handlers go back in and its load steps run again
                        local pk = hh.parked
                        hh.parked = nil
                        for _, r in ipairs(pk.regs or {}) do if r[3] then pcall(hh.real_reg, r[1], r[2], r[3]) end end
                        hh.ok, hh.sk, hh.regs, hh.cmds, hh.unloads, hh.loads = true, pk.sk, pk.regs, pk.cmds, pk.unloads, pk.loads
                        for _, f in ipairs(pk.loads or {}) do pcall(f) end
                        note('SideKick is on again.')
                    else
                        -- the first time: load it (as omni does: Sidekick's own load steps run once it has loaded).
                        -- (1.2.37/38: every handler it registers is kept, so Off can take them away and On put them back)
                        local late = {}
                        hh.regs, hh.cmds, hh.unloads, hh.loads = {}, {}, {}, {}
                        if ev then
                            local real = ev.register
                            hh.real_reg = real
                            ev.register = function (e, n, f)
                                local function keep(t, v) if t then t[#t + 1] = v end end
                                if e == 'load' then keep(hh.loads, f) if late then late[#late + 1] = f return end end
                                if e == 'unload' then keep(hh.unloads, f) end
                                if e == 'command' then keep(hh.cmds, f) end
                                keep(hh.regs, { e, n, f })
                                return real(e, n, f)
                            end
                            env.OC_SIDEKICK_OFF = function () hh.off_wanted = true end
                        end
                        hh.ok, hh.sk = pcall(A.require, 'omni_sidekick', note)
                        local l2 = late
                        late = nil
                        for _, f in ipairs(l2) do pcall(f) end
                        if not hh.ok then hh.err = tostring(hh.sk) end
                    end
                end
                return
            end
            if not hh.ok then imgui.TextColored(red, 'SideKick UI could not start: ' .. tostring(hh.err)) return end
            imgui.PushStyleColor(ImGuiCol_Button or 21, { 0.62, 0.20, 0.22, 1 })
            imgui.PushStyleColor(ImGuiCol_ButtonHovered or 22, { 0.76, 0.27, 0.29, 1 })
            imgui.SameLine(math.max(0, imgui.GetWindowWidth() - 150))
            if imgui.Button('Turn SideKick off##ochh_off') then hh.off_wanted = true end
            imgui.PopStyleColor(2)
            if imgui.IsItemHovered() then imgui.SetTooltip('Stops SideKick and shuts it down completely (no casting, no widget)\nuntil you press Turn it on again.') end
            mod.dark = true
            mod.render(hh.sk)
        end })

    if healer then
        local old = healer.tick
        healer.tick = function (cfg) if old then old(cfg) end O.sidekick_tick() end
    end
    return list
end

return O
