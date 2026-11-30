--[[
Sidekick - Support Job Automation Framework
Copyright (c) 2025 Seekey
https://github.com/seekey13/Sidekick

This addon is designed for Ashita v4 and the CatsEyeXI private server.

Main addon file: job detection, event loop, command handler
]]--

-- omni: Sidekick 2.9.0 by Seekey (MIT, see SIDEKICK_LICENSE), running inside omni as the
-- "Healer" tab. Changes for omni are marked "omni change" / "omni addition":
--   * omni's own addon.* fields are left alone
--   * settings are saved under their own name ('omni_sidekick')
--   * only WHM, RDM, BRD, COR, SCH and GEO are automated

require('common')
local chat = require('chat')
local settings = require('settings')
local imgui = require('imgui')

-- Load core modules
local common = require('lib.core.common')
local action_core = require('lib.core.action_core')
local automation = require('lib.core.automation')
local parse_packets = require('lib.core.parse_packets')
local afk = require('lib.core.afk')
local party_share = require('lib.core.party_share')  -- Shared party list (publish + tracked-target sync)
local vanadiel = require('lib.core.vanadiel')  -- Weather/day readers + enspell element auto-select

-- Load action modules
local heal_mod   = require('lib.actions.heal')
local status_mod = require('lib.actions.status_removal')
local roll_mod   = require('lib.actions.roll')  -- also reads roll totals off the 0x028 packet
local pet_mod = require('lib.actions.pet')  -- Pet Control: PUP maneuver upkeep + PUP/SMN/BST send-pet-at-target
local rune_mod = require('lib.actions.rune')  -- RUN rune upkeep; also owns the settings keys the Buffs UI draws

local action_modules = {
    item           = require('lib.actions.item'),
    heal           = heal_mod,
    heal_aoe       = { execute = heal_mod.execute_aoe },
    heal_pet       = { execute = heal_mod.execute_pet },
    wake           = { execute = status_mod.execute_wake },
    debuff_removal = { execute = status_mod.execute_debuff_removal },
    pet_debuff_removal = { execute = status_mod.execute_pet_debuff_removal },
    roll           = roll_mod,
    maneuver       = { execute = pet_mod.execute_maneuver },
    pet_control     = { execute = pet_mod.execute_deploy },
    rune           = rune_mod,
    buff           = require('lib.actions.buff'),
    recover        = require('lib.actions.recover'),
    geo            = require('lib.actions.geo'),
    rest           = require('lib.actions.rest'),
    revive         = require('lib.actions.revive'),
    follow         = require('lib.actions.follow'),
    ja             = require('lib.actions.ja'),   -- omni: every other job ability, ticked one by one
}

-- Load config UI
local ui_config = require('lib.ui.config')
local ui_panel  = require('lib.ui.panel')
----------------------------------------------------------------------------------------------------
-- (Omni Core's copy, 21 Nov 2026 - asked for: "change the sidekick widget to look better")
-- The floating widget (/hh widget) redrawn as a small card: a title line with the job, the profile button and a
-- big Start / Stop button side by side, then the status with a coloured light (and Track Target when your target
-- is a player you can add). Same actions as SideKick's own: /hh toggle, the profile popup, /hh addtarget, and the
-- right-click "Load stopped" / "Stop after zone". The rest of SideKick is untouched.
----------------------------------------------------------------------------------------------------
do
    local okc, common = pcall(require, 'lib.core.common')
    local oka, afk = pcall(require, 'lib.core.afk')
    local oku, ui = pcall(require, 'lib.ui.components')
    local okt, tips = pcall(require, 'lib.ui.tooltips')
    if okc and oka and oku and ui_config and ui_config.profile_ops and ui.render_profile_button then
        local JOB = { 'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG',
            'SMN', 'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN' };
        local GLASS = { 0.055, 0.07, 0.095, 0.94 };
        local SLATE, SLATE_H = { 0.16, 0.19, 0.25, 1 }, { 0.22, 0.26, 0.34, 1 };
        local GO, GO_H = { 0.16, 0.55, 0.36, 1 }, { 0.20, 0.66, 0.44, 1 };
        local STOP, STOP_H = { 0.66, 0.22, 0.24, 1 }, { 0.78, 0.28, 0.30, 1 };
        local GREEN, BLUE, RED = { 0.45, 0.92, 0.60, 1 }, { 0.50, 0.70, 1.0, 1 }, { 1.0, 0.50, 0.50, 1 };
        local DIM, TEXT, ACC = { 0.58, 0.63, 0.72, 1 }, { 0.90, 0.93, 0.97, 1 }, { 0.40, 0.88, 0.80, 1 };
        local W = 268;

        local function u32(c, a) return imgui.GetColorU32({ c[1], c[2], c[3], a or c[4] or 1 }); end

        local function status(settings)
            if not settings.automation_enabled then return 'Stopped', RED, false; end
            if common.is_loading() then return 'Loading', BLUE, true; end
            if afk.is_sleeping() then return 'Asleep (AFK)', BLUE, true; end
            if common.is_mounted() then return 'Mounted', BLUE, true; end
            if common.is_dead() then return 'Dead', BLUE, true; end
            if common.is_resting() then return 'Resting', BLUE, true; end
            if common.can_attack() then return 'Running', GREEN, true; end
            return 'Paused (safe zone)', BLUE, true;
        end

        -- your target is a player you could add as a tracked target (not in the party or alliance, not a Trust)
        local function can_track()
            local ok, r = pcall(function ()
                local te = common.targets and common.targets.get_t();
                if not te then return false; end
                local is_pc = bit.band(te.SpawnFlags or 0, 0x0001) ~= 0;
                local sid = te.ServerId or 0;
                if not is_pc or sid <= 0 or sid >= 0x1000000 then return false; end
                local party = common.get_party();
                if party then
                    for i = 0, 5 do
                        if party:GetMemberIsActive(i) == 1 and party:GetMemberServerId(i) == sid then return false; end
                    end
                end
                return not common.is_tracked_target(sid) and not common.is_alliance_member(sid);
            end);
            return ok and r or false;
        end

        ui_config.render_widget = function (settings, job_def, callback)
            if not (ui_config.is_widget_visible and ui_config.is_widget_visible()) then return; end
            local ctx = { settings = settings, save_callback = callback, job_def = job_def };
            local text, col, on = status(settings);

            imgui.PushStyleVar(ImGuiStyleVar_Alpha, (settings.ui_opacity or 100) / 100);
            imgui.PushStyleVar(ImGuiStyleVar_WindowRounding, 10);
            imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { 10, 8 });
            imgui.PushStyleVar(ImGuiStyleVar_FrameRounding, 6);
            imgui.PushStyleVar(ImGuiStyleVar_WindowBorderSize or 4, 1);
            imgui.PushStyleVar(ImGuiStyleVar_ItemSpacing or 14, { 6, 6 });
            imgui.PushStyleColor(ImGuiCol_WindowBg, GLASS);
            imgui.PushStyleColor(ImGuiCol_Border or 5, { col[1], col[2], col[3], 0.45 });
            imgui.SetNextWindowSize({ W, 0 }, ImGuiCond_Always);
            local flags = bit.bor(ImGuiWindowFlags_NoTitleBar or 1, ImGuiWindowFlags_NoResize or 2, ImGuiWindowFlags_NoScrollbar or 8,
                ImGuiWindowFlags_NoCollapse or 32, ImGuiWindowFlags_AlwaysAutoResize or 64);
            if imgui.Begin('Happy Healer Widget', { true }, flags) then
                local ok, err = pcall(function ()
                    local dl = imgui.GetWindowDrawList();
                    local inner = W - 20;
                    -- title line: SIDEKICK at the left, the job at the right
                    imgui.TextColored(ACC, 'SIDEKICK');
                    local mj, sj = common.get_player_job();
                    local ml, sl = common.get_player_level();
                    local job = ('%s %d'):format(JOB[mj or 0] or '?', ml or 0);
                    if sl and sl > 0 and sj and sj > 0 then job = job .. (' / %s %d'):format(JOB[sj] or '?', sl); end
                    imgui.SameLine(W - 10 - imgui.CalcTextSize(job));
                    imgui.TextColored(TEXT, job);
                    -- a thin line under it
                    local x, y = imgui.GetCursorScreenPos();
                    dl:AddLine({ x, y - 2 }, { x + inner, y - 2 }, u32(ACC, 0.25), 1);

                    -- the profile button (slate) and Start / Stop (green / red), side by side
                    imgui.PushStyleVar(ImGuiStyleVar_FramePadding or 11, { 6, 7 });
                    imgui.PushStyleColor(ImGuiCol_Button, SLATE);
                    imgui.PushStyleColor(ImGuiCol_ButtonHovered, SLATE_H);
                    imgui.PushStyleColor(ImGuiCol_ButtonActive, SLATE_H);
                    imgui.PushStyleColor(ImGuiCol_Text, TEXT);
                    ui.render_profile_button(ctx, ui_config.profile_ops);
                    imgui.PopStyleColor(4);
                    imgui.SameLine();
                    local bw = inner - (ui.AUTOMATION_BUTTON_WIDTH or 80) - 6;
                    local b, bh = settings.automation_enabled and STOP or GO, settings.automation_enabled and STOP_H or GO_H;
                    imgui.PushStyleColor(ImGuiCol_Button, b);
                    imgui.PushStyleColor(ImGuiCol_ButtonHovered, bh);
                    imgui.PushStyleColor(ImGuiCol_ButtonActive, bh);
                    imgui.PushStyleColor(ImGuiCol_Text, { 1, 1, 1, 1 });
                    if imgui.Button((settings.automation_enabled and 'Stop' or 'Start') .. '##okw_go', { bw, 0 }) then
                        AshitaCore:GetChatManager():QueueCommand(1, '/hh toggle');
                    end
                    imgui.PopStyleColor(4);
                    imgui.PopStyleVar(1);
                    if imgui.IsItemHovered() then imgui.SetTooltip('Start or stop SideKick.\nRight-click: when it stops by itself.'); end
                    if ui.begin_opaque_context_item and ui.begin_opaque_context_item('##okw_cmenu') then
                        local ls = { settings.load_stopped == true };
                        if imgui.Checkbox('Load stopped', ls) then
                            settings.load_stopped = ls[1] or nil;
                            if callback then callback(); end
                        end
                        local sz = { settings.stop_after_zone == true };
                        if imgui.Checkbox('Stop after zone', sz) then
                            settings.stop_after_zone = sz[1] or nil;
                            if callback then callback(); end
                        end
                        ui.end_opaque_popup();
                    end

                    -- status: a light (breathing while it's on) and the words
                    local sx, sy = imgui.GetCursorScreenPos();
                    local lh = imgui.GetTextLineHeight();
                    local pulse = on and (0.65 + 0.35 * math.sin(os.clock() * 3)) or 1;
                    dl:AddCircleFilled({ sx + 5, sy + lh / 2 + 1 }, 6, u32(col, 0.18 * pulse), 16);
                    dl:AddCircleFilled({ sx + 5, sy + lh / 2 + 1 }, 3.5, u32(col, pulse), 16);
                    imgui.SetCursorScreenPos({ sx + 16, sy });
                    imgui.TextColored(col, text);
                    if okt and tips and tips.automation_status and imgui.IsItemHovered() then imgui.SetTooltip(tips.automation_status); end
                    -- (1.2.37) Off: shuts SideKick down completely (Omni Core's Tools > SideKick UI turns it on again)
                    if OC_SIDEKICK_OFF then
                        imgui.SameLine(W - 10 - 34);
                        imgui.PushStyleColor(ImGuiCol_Button, { 0.45, 0.14, 0.16, 1 });
                        imgui.PushStyleColor(ImGuiCol_ButtonHovered, STOP_H);
                        if imgui.SmallButton('Off##okw_off') then OC_SIDEKICK_OFF(); end
                        imgui.PopStyleColor(2);
                        if imgui.IsItemHovered() then imgui.SetTooltip('Turn SideKick off completely\n(Tools > SideKick UI > Turn it on to start it again)'); end
                    end
                    if can_track() then
                        imgui.SameLine(W - 10 - 104 - (OC_SIDEKICK_OFF and 40 or 0));
                        imgui.PushStyleColor(ImGuiCol_Button, SLATE);
                        imgui.PushStyleColor(ImGuiCol_ButtonHovered, SLATE_H);
                        if imgui.SmallButton('+ Track Target##okw_track') then
                            AshitaCore:GetChatManager():QueueCommand(1, '/hh addtarget');
                        end
                        imgui.PopStyleColor(2);
                    end
                end);
                if not ok then imgui.TextColored(RED, 'Widget: ' .. tostring(err)); end
            end
            imgui.End();
            imgui.PopStyleColor(2);
            imgui.PopStyleVar(6);
        end
    end
end


-- State
local current_main_job_id = nil
local current_sub_job_id = nil
local job_def = nil  -- Merged job definition
local addon_settings = nil
local is_loaded = false
local automation_enabled = false
local last_job_id = nil
local last_sub_job_id = nil
local last_level = nil
local last_unsupported_warning = nil  -- Track last unsupported job warning to prevent spam
local zoned = true  -- automation_tick must refresh game_state before trusting it (see there)

-- Settings file path
local default_settings = T{
    automation_enabled = false,
    -- Start-button right-click menu. Both opt-in.
    load_stopped = false,     -- Ignore the saved automation state and load stopped.
    stop_after_zone = false,  -- Stop automation on zone change.
    focus_enabled = false,
    focus_target = nil,
    -- omni: SideKick UI tab. Names unticked (skipped), and the Cure Please style
    -- Monitored Player (another character running omni on this PC, '' = none).
    hh_skip = {},
    hh_monitored = '',
    attack_range = 'Off',
    -- Leader following (job-independent), opt-in so it never moves you on upgrade.
    follow_enabled = false,
    follow_distance = 5,
    -- false = native Auto Follow; true = Multisend attack-range follow (see /sk panel).
    multisend_follow = false,
    -- Hold AOE (Protectra/Shellra/Bar, area songs, Phantom Rolls, Accession/
    -- Diffusion) until every alive, in-zone party member is in range. Opt-in;
    -- per-job-file like every setting, so flipping it on one job doesn't sync.
    hold_aoe_for_group = false,
    -- Send "/p Gather together for <ability>" while an AOE cast is held above.
    -- On by default; turn off to hold silently without touching party chat.
    hold_aoe_announce = true,
    -- Gear-based heal potency bonuses (job-independent, set from /sk panel).
    -- +x% applied to each heal ability's base `value` when sizing to missing HP.
    cure_potency = 0,   -- MP heals (Cure spells, Blue Magic cures)
    waltz_potency = 0,  -- TP heals (DNC Waltzes)
    -- AFK Sleep (job-independent). Default-on: it only stops automation from acting.
    afk_enabled = true,
    afk_timeout = 600,  -- Seconds of no party movement and no combat before sleeping.
    -- Resting (/heal). Inert unless the job is MP-based and lists 'rest' in its
    -- priority_order, so these live here rather than in each MP job's defaults.
    rest_enabled = false,
    rest_timer = 5,
    rest_distance = 7,
    rest_mp_start = 15,  -- omni: /heal once MP drops below this %
    rest_mp_stop = 90,   -- omni: stand up (/heal off) once MP reaches this %
    -- Game client runs in Japanese: quoted spell/ability/item names and the gather
    -- alert are sent in Japanese (lib/core/lang.lua). Set from /sk panel.
    japanese_client = false,
    -- Main config sections render as collapsing headers, one tab bar, or optional
    -- button-group navigation with a tab bar inside the selected group.
    -- Switched from the right-click menu on any section header or tab.
    -- 'headers' | 'tabs' | 'groups'.
    display_mode = 'headers',
    -- Config window sizing. 'auto' pins the window to its contents -- instant, but the
    -- resize grip is off. 'custom' is a plain window: drag it to any size and the
    -- contents scroll when they overflow. Switched from the right-click menu on empty
    -- window space. The size itself is deliberately NOT stored here -- ImGui already
    -- persists this window's size and position in its own imgui.ini, which is what
    -- keeps it where the user left it across job changes. 'auto' | 'custom'.
    window_size_mode = 'auto',
    -- Config window opacity (job-independent). 1-100, set from /sk panel.
    ui_opacity = 100,
    -- Whether the config window was open when the addon last unloaded; reopened on load.
    ui_open = false,
    -- Same, for the floating widget (/sk widget).
    widget_open = false,
}

-- Range management state
local range_state = {
    follow_enabled = false,  -- Track current multisend follow state
    last_check = 0,          -- Timestamp of last range check
}

--[[
    Job Loading
]]--

local function load_single_job_definition(job_id)
    -- Map job IDs to job definition files
    -- omni: every job (3.81; before that only WHM/RDM/BRD/COR/SCH/GEO).
    local job_map = {
        [1] = 'warrior', [2] = 'monk', [3] = 'white_mage', [4] = 'black_mage', [5] = 'red_mage',
        [6] = 'thief', [7] = 'paladin', [8] = 'dark_knight', [9] = 'beastmaster', [10] = 'bard',
        [11] = 'ranger', [12] = 'samurai', [13] = 'ninja', [14] = 'dragoon', [15] = 'summoner',
        [16] = 'blue_mage', [17] = 'corsair', [18] = 'puppetmaster', [19] = 'dancer', [20] = 'scholar',
        [21] = 'geomancer', [22] = 'rune_fencer',
    }
    
    local job_name = job_map[job_id]
    if not job_name then
        return nil
    end
    
    local success, job_module = pcall(require, 'lib.jobs.' .. job_name)
    if not success then
        common.errorf('Failed to load job definition for %s: %s', job_name, tostring(job_module))
        return nil
    end

    -- omni: add every other job ability of this job (lib/jobs/all_abilities.lua) as the 'ja'
    -- list - each with its own tick box, all unticked to start with.
    if not job_module._omni_all_ja then
        job_module._omni_all_ja = true
        local ok_all, all = pcall(require, 'lib.jobs.all_abilities')
        if ok_all and type(all) == 'table' and all[job_id] then
            -- Compare names without punctuation ("Addendum White" is "Addendum: White"), and send each
            -- ability under the game's own spelling, or the game answers "A command error occurred".
            local function key(n) return (n or ''):lower():gsub('[^%w]', '') end
            local game = {}
            pcall(function ()
                local res = AshitaCore:GetResourceManager()
                for id = 512, 1535 do
                    local r = res:GetAbilityById(id)
                    local n = r and r.Name and r.Name[1]
                    if n ~= nil and n ~= '' and game[key(n)] == nil then game[key(n)] = n end
                end
            end)
            local have = {}
            for _, list in pairs(job_module.abilities or {}) do
                if type(list) == 'table' then
                    for _, a in ipairs(list) do if a.name then have[key(a.name)] = true end end
                end
            end
            job_module.abilities = job_module.abilities or {}
            job_module.abilities.ja = job_module.abilities.ja or {}
            for _, e in ipairs(all[job_id]) do
                if not have[key(e.name)] then
                    local tgt = (e.target == 'enemy') and '<t>' or '<me>'
                    local real = game[key(e.name)] or e.name
                    table.insert(job_module.abilities.ja, {
                        name = real, level = e.level, cost = 0, recast_id = e.recast_id,
                        command = string.format('/ja "%s" %s', real, tgt),
                        target = e.target, default_off = true,
                        main_job_only = (e.sp or e.merit) or nil,   -- support jobs get no 2-hours or merit abilities
                        requires_pet = (e.target == 'pet') or nil,
                        sp = e.sp, merit = e.merit,
                    })
                end
            end
            if #job_module.abilities.ja > 0 then
                local po = {}
                local has = false
                for _, a in ipairs(job_module.priority_order or {}) do po[#po + 1] = a; if a == 'ja' then has = true end end
                if not has then po[#po + 1] = 'ja' end
                job_module.priority_order = po
            end
        end
    end

    return job_module
end

local function merge_abilities(main_abilities, sub_abilities, main_def, sub_def)
    -- Start with main job abilities
    local merged = T{}

    -- Effective (capped) subjob level; gates the requires_buff clearing below.
    local _, sub_level = common.get_player_level()
    sub_level = sub_level or 0
    
    common.debugf('[merge_abilities] Starting merge (main_def=%s, sub_def=%s)', 
        main_def and main_def.job_name or 'nil', sub_def and sub_def.job_name or 'nil')
    
    -- Deep copy main job abilities and mark them
    for category, abilities in pairs(main_abilities) do
        merged[category] = T{}
        for _, ability in ipairs(abilities) do
            local ability_copy = T{}
            for k, v in pairs(ability) do
                ability_copy[k] = v
            end
            ability_copy.is_main_job = true
            -- Add resource type from main job definition
            if main_def then
                ability_copy.resource_type = main_def.resource_type
            end
            table.insert(merged[category], ability_copy)
        end
    end
    
    -- Add sub job abilities and mark them
    if sub_abilities then
        for category, abilities in pairs(sub_abilities) do
            if not merged[category] then
                merged[category] = T{}
            end
            for _, ability in ipairs(abilities) do
                -- Check if this ability already exists in main job (skip duplicates)
                local is_duplicate = false
                if merged[category] then
                    for _, main_ability in ipairs(merged[category]) do
                        if main_ability.name == ability.name and main_ability.is_main_job == true then
                            is_duplicate = true
                            -- Subjob supplies this spell without the main job's buff
                            -- prerequisite (SCH/WHM Poisona/Raise, no Addendum: White),
                            -- but only if the sub can actually cast it at its level.
                            if main_ability.requires_buff and not ability.requires_buff
                                and sub_level >= (ability.level or 0) then
                                main_ability.requires_buff = nil
                            end
                            break
                        end
                    end
                end
                
                -- Only add if not a duplicate
                if not is_duplicate then
                    local ability_copy = T{}
                    for k, v in pairs(ability) do
                        ability_copy[k] = v
                    end
                    ability_copy.is_main_job = false
                    -- Add resource type from sub job definition
                    if sub_def then
                        ability_copy.resource_type = sub_def.resource_type
                    end
                    table.insert(merged[category], ability_copy)
                end
            end
        end
    end
    
    return merged
end

local function load_job_definition(main_job_id, sub_job_id)
    local main_def = load_single_job_definition(main_job_id)
    local sub_def = nil
    if sub_job_id and sub_job_id > 0 then
        sub_def = load_single_job_definition(sub_job_id)
    end
    
    -- Check if at least one job is supported
    if not main_def and not sub_def then
        -- Only display warning once per job combination
        local warning_key = string.format('%d_%d', main_job_id, sub_job_id or 0)
        if last_unsupported_warning ~= warning_key then
            local main_name = common.get_job_name(main_job_id)
            local error_msg = 'No automation available for ' .. main_name
            if sub_job_id and sub_job_id > 0 then
                error_msg = error_msg .. '/' .. common.get_job_name(sub_job_id)
            end
            common.warnf(error_msg)
            last_unsupported_warning = warning_key
        end
        return nil
    end
    
    -- Create merged job definition
    local merged_def = T{}
    
    -- Use whichever job is available as the primary source
    local primary_def = main_def or sub_def
    local secondary_def = main_def and sub_def or nil
    
    -- Copy primary job properties
    merged_def.job_id = primary_def.job_id
    merged_def.resource_type = primary_def.resource_type
    merged_def.validators = primary_def.validators
    merged_def.validate_ability = primary_def.validate_ability
    
    -- Merge priority_order: use master list order, include actions from both jobs
    -- Master priority order (defines the execution sequence)
    local master_priority = {
        'item',
        'recover',
        'critical',
        'heal_aoe',
        'heal',
        'debuff_removal',
        'heal_pet',
        'pet_debuff_removal',
        'pet_control',
        'wake',
        'maneuver',
        'roll',
        'rune',
        'geo',
        'buff',
        'ja',
        'revive',
        'follow',
        'rest',
    }
    
    -- Collect all actions from both jobs
    local available_actions = {}
    if primary_def.priority_order then
        for _, action in ipairs(primary_def.priority_order) do
            available_actions[action] = true
        end
    end
    if secondary_def and secondary_def.priority_order then
        for _, action in ipairs(secondary_def.priority_order) do
            available_actions[action] = true
        end
    end

    -- Follow is job-independent: inject once instead of into every job's priority_order.
    available_actions['follow'] = true

    -- Build merged priority_order using master list order
    merged_def.priority_order = T{}
    for _, action in ipairs(master_priority) do
        if available_actions[action] then
            table.insert(merged_def.priority_order, action)
        end
    end
    
    -- Build combined job name
    local job_name = ''
    if main_def then
        job_name = main_def.job_name
        if sub_def then
            job_name = job_name .. '/' .. sub_def.job_name
        elseif sub_job_id and sub_job_id > 0 then
            job_name = job_name .. '/' .. common.get_job_name(sub_job_id)
        end
    else
        -- Only sub job is supported
        job_name = common.get_job_name(main_job_id) .. '/' .. sub_def.job_name
    end
    merged_def.job_name = job_name
    
    -- Merge abilities from both jobs
    local main_abilities = main_def and main_def.abilities or {}
    local sub_abilities = sub_def and sub_def.abilities or {}
    merged_def.abilities = merge_abilities(main_abilities, sub_abilities, main_def, sub_def)

    -- Flag whether this job has an [A] area column: song magic (main or sub) or an
    -- area_precast row (SCH storms -- main job only, a SCH sub never reaches their
    -- level). The buff UI shows the column and every other row indents under it.
    for _, list in pairs(merged_def.abilities) do
        if type(list) == 'table' then
            for _, ab in ipairs(list) do
                if ab.magic == 'song' or (ab.area_precast and ab.is_main_job ~= false) then
                    merged_def.has_area_column = true
                end
            end
        end
    end

    -- Merge default_settings (main job takes priority if both exist)
    merged_def.default_settings = T{}
    if sub_def and sub_def.default_settings then
        for key, value in pairs(sub_def.default_settings) do
            if type(value) == 'table' then
                merged_def.default_settings[key] = T(value)
            else
                merged_def.default_settings[key] = value
            end
        end
    end
    if main_def and main_def.default_settings then
        for key, value in pairs(main_def.default_settings) do
            if type(value) == 'table' then
                merged_def.default_settings[key] = T(value)
            else
                merged_def.default_settings[key] = value
            end
        end
    end
    
    common.printf('Loaded job definition: %s', job_name)
    
    return merged_def
end

-- Returns the entity_status of a member by server_id from the current game_state snapshot.
-- Checks player, party, tracked targets, and alliance. Returns -1 if not found.
local function get_entity_status_in_gs(server_id)
    if not server_id or server_id == 0 then return -1 end
    local gs = common.game_state
    if not gs then return -1 end
    for i = 0, 5 do
        local m = i == 0 and gs.player or gs.party[i]
        if m and m.server_id == server_id then return m.entity_status or -1 end
    end
    if gs.tracked and gs.tracked[server_id] then
        return gs.tracked[server_id].entity_status or -1
    end
    if gs.alliance then
        for al_pi = 2, 3 do
            if gs.alliance[al_pi] then
                for _, m in pairs(gs.alliance[al_pi]) do
                    if m and m.server_id == server_id then return m.entity_status or -1 end
                end
            end
        end
    end
    return -1
end

local function setup_job()
    local main_job_id, sub_job_id = common.get_player_job()
    
    -- Ignore invalid job IDs (happens during zoning)
    if not main_job_id or main_job_id == 0 then
        return
    end

    -- Guard against transient sub_job=0 during zone transitions.
    if sub_job_id == 0 and current_sub_job_id and current_sub_job_id > 0 and job_def then
        return
    end
    
    if main_job_id == current_main_job_id and sub_job_id == current_sub_job_id and job_def then
        return  -- Already loaded
    end
    
    -- Track job change
    if current_main_job_id and (current_main_job_id ~= main_job_id or current_sub_job_id ~= sub_job_id) then
        local old_job_str = common.get_job_name(current_main_job_id)
        if current_sub_job_id and current_sub_job_id > 0 then
            old_job_str = old_job_str .. '/' .. common.get_job_name(current_sub_job_id)
        end
        local new_job_str = common.get_job_name(main_job_id)
        if sub_job_id and sub_job_id > 0 then
            new_job_str = new_job_str .. '/' .. common.get_job_name(sub_job_id)
        end
        common.printf('Job change detected: %s -> %s', old_job_str, new_job_str)
    end
    
    current_main_job_id = main_job_id
    current_sub_job_id = sub_job_id

    -- Seed the change-detection tracking here rather than on the first render:
    -- during a zone/game load this function bails above, so a first-frame one-shot
    -- would burn with nothing seeded. Level is only taken when it reads valid, so a
    -- transient 0 can't disable level-change detection until the next job change.
    local seed_level = common.get_player_level()
    last_job_id = main_job_id
    last_sub_job_id = sub_job_id or 0
    if seed_level and seed_level > 0 then
        last_level = seed_level
    end

    job_def = load_job_definition(main_job_id, sub_job_id)
    
    if job_def then
        -- Build defaults table including job-specific defaults
        local load_defaults = T{}
        for key, value in pairs(default_settings) do
            if type(value) == 'table' then
                load_defaults[key] = T(value)
            else
                load_defaults[key] = value
            end
        end
        
        -- Merge job-specific defaults
        if job_def.default_settings then
            for key, value in pairs(job_def.default_settings) do
                if type(value) == 'table' then
                    load_defaults[key] = T(value)
                else
                    load_defaults[key] = value
                end
            end
        end
        
        -- Keep the merged defaults (global + job) on the job def: the profile
        -- New/Load helpers in lib/ui/config.lua reset or backfill live settings
        -- from this same table, so a loaded profile can never miss a newer key.
        job_def.merged_defaults = load_defaults

        -- Load settings (managed by Ashita settings library)
        -- Note: Ashita auto-determines filename based on addon name and character
        addon_settings = settings.load(load_defaults, 'omni_sidekick')   -- omni change: own settings file
        
        -- Register settings to enable auto-save
        settings.register('omni_sidekick', 'omni_sidekick_reload', function(s)
            if s ~= nil then
                addon_settings = s
                -- Preserve the in-memory automation state; the local variable
                addon_settings.automation_enabled = automation_enabled
            end
        end)
        
        -- Merge with default settings (only if key doesn't exist)
        for key, value in pairs(default_settings) do
            if addon_settings[key] == nil then
                if type(value) == 'table' then
                    addon_settings[key] = T(value)
                else
                    addon_settings[key] = value
                end
            end
        end
        
        -- Merge with job-specific default settings (only if key doesn't exist)
        if job_def.default_settings then
            for key, value in pairs(job_def.default_settings) do
                if addon_settings[key] == nil then
                    if type(value) == 'table' then
                        addon_settings[key] = T(value)
                    else
                        addon_settings[key] = value
                    end
                end
            end
        end
        
        -- Drop stratagems assigned on a higher-level SCH that this job/level can't use
        if common.prune_unavailable_stratagems(job_def, addon_settings) then
            settings.save('omni_sidekick')
        end

        -- Storms were self-only checkbox rows, on unless switched off; they now need a
        -- target button. Carry that default over once: ME on the grouped storm row.
        -- ponytail: grouped only -- ungrouped, every storm read as on, so pick one by hand.
        local pb = addon_settings.party_buffs
        if main_job_id == 20 and not (pb and pb.storm)
           and addon_settings.disabled_group_storm ~= true and addon_settings.ungrouped_storm ~= true then
            addon_settings.party_buffs = pb or T{}
            addon_settings.party_buffs.storm = T{ [0] = true }
            -- The config window copies settings.party_buffs only while its own copy is empty.
            local live = ui_config.get_party_buffs()
            if next(live) ~= nil and live.storm == nil then live.storm = { [0] = true } end
            settings.save('omni_sidekick')
        end

        -- No more named saves (2.27): whatever is on screen is what runs, saved as you go.
        -- Drop the old "in use" save name so nothing can switch settings behind your back.
        if addon_settings.active_profile ~= nil then
            addon_settings.active_profile = nil
            settings.save('omni_sidekick')
        end

        common.printf('Loaded settings for %s', job_def.job_name)
    end
end

--[[
    Automation Loop
]]--

local function automation_tick()
    if not automation_enabled then
        return
    end

    if not job_def then
        return
    end

    -- Player has not fully loaded in yet (job reads as NON/NON).
    -- Skip all automation until the server sends valid job data.
    if common.is_loading() then
        zoned = true
        return
    end

    -- Gather player + party snapshot for this tick.
    -- All action modules can read common.game_state.player / common.game_state.party[1..5]
    -- instead of making individual API calls each cycle.
    -- At most 10Hz, including while the engine idles with the throttle open: a
    -- per-frame rebuild was the render-time jump seen once automation started.
    -- Forced on the first frame after loading: the panel and follow_tick refresh on
    -- the loading screen too, and that snapshot (blank party, HP 0 -> is_dead) must
    -- never be reused.
    -- Must run BEFORE the mount guard so that is_mounted is refreshed every tick;
    -- otherwise once set to true it would never be cleared (the early return prevented
    -- refresh_game_state from executing).
    if zoned then
        common.refresh_game_state()
        zoned = false
    else
        common.refresh_game_state_if_stale()
    end

    -- Point auto_element-tagged groups (RDM enspells, SCH storms) at the tier matching
    -- the current weather/day when 'Auto Select' is on. Self-throttled to 1/sec.
    -- Ahead of the AFK/mount/dead guards so the config dropdown stays accurate in
    -- those states too.
    vanadiel.apply_auto_selection(job_def, addon_settings)

    -- AFK Sleep. After is_loading() so zone-transition positions are never sampled;
    -- ahead of the mount/dead/can_attack/casting guards so it keeps timing (and can
    -- wake) regardless of those states.
    afk.update(addon_settings)
    if afk.is_sleeping() then
        return
    end

    -- Fire any queued mid-cast /debuff strip (Bard Pianissimo, Ninja 1-shadow).
    -- Must run ahead of the is_casting() guard below, which otherwise returns before
    -- any command could be sent while a spell is casting.
    common.process_scheduled_removal()

    if common.is_mounted() then
        return
    end

    if common.is_dead() then
        -- Dying in combat leaves Multisend follow off (no mob death re-enabled it).
        -- Re-enable now so movement resumes on revive instead of staying stuck off.
        if addon_settings and addon_settings.multisend_follow and addon_settings.attack_range
            and addon_settings.attack_range ~= 'Off' and range_state.follow_enabled == false then
            AshitaCore:GetChatManager():QueueCommand(1, '/ms follow on')
            range_state.follow_enabled = true
            common.debugf('[Range] Dead, re-enabling follow')
        end
        -- Death strips our own songs like anyone else's, but buff.lua's corpse
        -- check never runs on us: this guard returns before buff.execute, and
        -- once we are raised the read says alive. Drop our timers here instead,
        -- so a raised Bard re-establishes their songs at once.
        local me = common.game_state and common.game_state.player
        if me and action_modules.buff then
            action_modules.buff.forget_song_timers(me.server_id)
        end
        return
    end

    -- Sleep / Stun / Terror / Petrification / Charm: the server rejects every
    -- command, so stop the whole tick rather than burn the 1.1s throttle on
    -- guaranteed failures. Sits here, not in is_command_blocked, so it also
    -- covers the paths that skip the ability pipeline -- items, /heal rest, and
    -- the range/follow handling below.
    if common.is_incapacitated() then return end

    -- Check if combat is allowed
    if not common.can_attack() then
        return
    end

    -- Check if casting
    if common.is_casting() then
        return
    end

    -- Multisend range/follow -- only in Multisend Follow mode (else native follow runs).
    if addon_settings and addon_settings.multisend_follow and addon_settings.attack_range and addon_settings.attack_range ~= 'Off' then
        local in_combat = common.is_combat()

        -- If not in combat, ensure follow is enabled
        if not in_combat and range_state.follow_enabled == false then
            AshitaCore:GetChatManager():QueueCommand(1, '/ms follow on')
            range_state.follow_enabled = true
            common.debugf('[Range] Not in combat, enabling follow')
        end

        -- If in combat, manage range relative to the battle target
        if in_combat then
            local bt = common.get_bt()
            local bt_index = bt and bt.TargetIndex or nil
            if bt_index and bt_index > 0 then
                -- Convert setting to yalms
                local desired_range = 0
                if addon_settings.attack_range == 'Melee (3 yalms)' then
                    desired_range = 3
                elseif addon_settings.attack_range == 'Ranged (15 yalms)' then
                    desired_range = 15
                end

                local in_range = common.is_in_range(bt_index, desired_range)

                if in_range and range_state.follow_enabled == true then
                    -- Within range, disable follow
                    AshitaCore:GetChatManager():QueueCommand(1, '/ms follow off')
                    range_state.follow_enabled = false
                    common.debugf('[Range] Within %d yalms of BT, disabling follow', desired_range)
                elseif not in_range and range_state.follow_enabled == false then
                    -- Out of range, enable follow
                    AshitaCore:GetChatManager():QueueCommand(1, '/ms follow on')
                    range_state.follow_enabled = true
                    common.debugf('[Range] Beyond %d yalms of BT, enabling follow', desired_range)
                end
            end
        end
    end
    
    -- Check for job or level changes (direct reading, no packet dependency)
    local main_level, sub_level
    do
        local job_id, sub_job_id = common.get_player_job()
        main_level, sub_level = common.get_player_level()
        
        -- Skip if job_id or level is invalid
        if job_id and job_id > 0 and main_level and main_level > 0 then
        -- Initialize tracking on first valid job detection
        if not last_job_id or last_job_id == 0 then
            last_job_id = job_id
            last_sub_job_id = sub_job_id or 0
            last_level = main_level
            common.debugf('Initialized job tracking: %s/%s (level %s)', tostring(job_id), tostring(sub_job_id), tostring(main_level))
        else
            -- Normalize sub job IDs (treat nil as 0)
            local normalized_sub_job = sub_job_id or 0
            local normalized_last_sub = last_sub_job_id or 0
            
            -- Detect job change
            -- Guard: sub_job momentarily reading as 0 during zone transitions
            local job_changed = false
            if job_id ~= last_job_id then
                job_changed = true
            elseif normalized_sub_job ~= normalized_last_sub and normalized_sub_job > 0 and normalized_last_sub > 0 then
                job_changed = true
            elseif normalized_sub_job > 0 and normalized_last_sub == 0 then
                job_changed = true
            end
            
            -- Detect level change
            local level_changed = false
            if last_level and main_level ~= last_level and last_level > 0 then
                level_changed = true
            end
            
            -- Handle job change
            if job_changed then
                local old_job_str = common.get_job_name(last_job_id)
                if last_sub_job_id and last_sub_job_id > 0 then
                    old_job_str = old_job_str .. '/' .. common.get_job_name(last_sub_job_id)
                end
                local new_job_str = common.get_job_name(job_id)
                if sub_job_id and sub_job_id > 0 then
                    new_job_str = new_job_str .. '/' .. common.get_job_name(sub_job_id)
                end
                common.printf('Job change detected: %s -> %s, reloading job definition...', old_job_str, new_job_str)
                
                -- Update tracking
                last_job_id = job_id
                last_sub_job_id = sub_job_id
                last_level = main_level
                current_main_job_id = nil
                current_sub_job_id = nil
                job_def = nil
                addon_settings = nil
                
                -- Reload job
                setup_job()
                
                -- Preserve the in-memory automation state through job changes.
                if addon_settings then
                    addon_settings.automation_enabled = automation_enabled
                end

                -- Fresh AFK timer for the new job (its saved afk_timeout may differ).
                afk.reset()

                -- Roll totals belong to the old job's rolls (and the new job's saved
                -- roll names are different anyway) -- drop them with the job.
                roll_mod.reset_state()

                -- Songs don't survive a job change, so neither may the manual
                -- re-sing timers stamped for them.
                action_modules.buff.reset_song_timers()

                -- Skip this frame after job reload
                return
            elseif level_changed then
                common.printf('Level change detected: %d -> %d, reloading UI...', last_level, main_level)
                
                -- Update level tracking
                last_level = main_level
                
                -- Force UI refresh by resetting job_def
                current_main_job_id = nil
                current_sub_job_id = nil
                
                -- Reload the job definition to pick up newly available abilities
                setup_job()
                
                -- Skip this frame after reload
                return
            end
        end
        end
    end
    
    local player_resource = action_core.get_resource(job_def.resource_type)
    
    -- Get priority order
    -- job_def.priority_order is always populated by load_job_definition's merge;
    -- `or {}` is a cheap nil-safety net (empty = no actions this tick, never a crash).
    local priority_order = job_def.priority_order or {}
    
    -- Execute priority actions
    automation.execute_priority_actions(
        priority_order,
        action_modules,
        addon_settings,
        job_def,
        main_level,
        sub_level,
        player_resource
    )
end

-- Auto Follow, run when the priority engine won't reach it: automation stopped, or
-- "paused" (on but can_attack blocked -- safe zone / cutscene / just-zoned). Follow
-- isn't combat, so unlike the engine it's not gated on can_attack (works in towns).
local function follow_tick()
    if not job_def or not addon_settings then return end
    if not addon_settings.follow_enabled or addon_settings.multisend_follow then return end

    -- Engine owns follow when it can (keeps healing above follow); only take over otherwise.
    if automation_enabled and common.can_attack() then return end

    common.refresh_game_state_if_stale()

    if common.is_loading() then return end
    if common.is_mounted() then return end
    if common.is_dead() then return end
    if common.is_casting() then return end
    if common.is_incapacitated() then return end  -- slept/stunned/terrorized: can't move either

    local ok, result = pcall(action_modules.follow.execute, addon_settings, job_def)
    if ok and result then
        automation.execute_command(result.command, result.description)
    elseif not ok then
        common.errorf('follow_tick failed: %s', tostring(result))
    end
end

--[[
    Event Handlers
]]--

ashita.events.register('load', 'sidekick_load', function()
    is_loaded = true
    
    -- Initialize ui_config (registers event handlers)
    ui_config.initialize()
    
    common.printf('Loaded! Type /hh help for commands.')
end)

ashita.events.register('unload', 'sidekick_unload', function()
    if addon_settings then
        -- Reopen the config window on next load if it is open now. Covers /sk config
        -- and the [X] alike, since both just move ui_config's visibility flag.
        addon_settings.ui_open = ui_config.is_visible()
        addon_settings.widget_open = ui_config.is_widget_visible()

        -- settings.save takes an ALIAS, not (table, filename) -- passing the table
        -- silently no-ops. No alias == 'settings', the block settings.load registered.
        settings.save('omni_sidekick')
    end

    party_share.cleanup()

    common.printf('Unloaded.')
end)

-- Settings only exist once setup_job sees a valid job, which can be many frames later
-- if the addon loads mid-zone. Restore is one-shot on that, not on the first frame.
local state_restored = false

-- omni: party sharing runs first and on its own, on every job, so an alt that isn't
-- a healer still shares its party with the healer on this PC.
local share_error_shown = false
ashita.events.register('d3d_present', 'happyhealer_share', function()
    -- Out of party curing off = don't follow anyone else's party.
    party_share.monitored = addon_settings and addon_settings.hh_out_of_party ~= false
        and addon_settings.hh_monitored or nil
    local ok, err = pcall(party_share.tick)
    if not ok and not share_error_shown then
        share_error_shown = true
        print('[SideKick UI] party sharing error: ' .. tostring(err))
    end
end)

ashita.events.register('d3d_present', 'sidekick_render', function()
    if not is_loaded then
        return
    end
    
    -- Check for job changes (every frame); also seeds job/level change tracking
    setup_job()

    -- Restore the saved automation state, unless Load stopped is on
    -- (opt-in, right-click the Start button). Runs the first tick settings exist:
    -- loading the addon while the game is still loading leaves them nil for a while,
    -- and skipping this would strand the local flag out of sync with the saved one.
    if not state_restored and addon_settings then
        state_restored = true

        automation_enabled = not addon_settings.load_stopped
            and addon_settings.automation_enabled == true
        addon_settings.automation_enabled = automation_enabled

        -- Reopen the config window if it was open at unload.
        if addon_settings.ui_open == true then
            ui_config.show()
        end
        if addon_settings.widget_open == true then
            ui_config.toggle_widget()  -- starts hidden, so toggle == show
        end
    end

    local save_settings_callback = function()
        settings.save('omni_sidekick')
    end

    -- Render config UI, then the floating widget (independent of the config window,
    -- and unlike it does not need a job_def).
    if addon_settings then
        if ui_config.is_visible() and job_def then
            ui_config.render(addon_settings, job_def, save_settings_callback)
        end
        ui_config.render_widget(addon_settings, job_def, save_settings_callback)
    end

    -- Render game-state panel (independent of automation / job_def)
    ui_panel.render(addon_settings, save_settings_callback)

    -- Run automation tick
    -- omni: the engine only loaded who-gets-which-buff when its old settings window was
    -- opened; load it here so buffs set on the Enhancing page work straight away.
    if addon_settings and addon_settings.party_buffs then
        local live = ui_config.get_party_buffs()
        if next(live) == nil then
            for name, targets in pairs(addon_settings.party_buffs) do
                live[name] = {}
                for idx, on in pairs(targets) do live[name][idx] = on end
            end
        end
    end

    -- omni: tick boxes and Monitored Player from the SideKick UI tab.
    if addon_settings then
        common.skip_names = addon_settings.hh_skip or {}
        party_share.monitored = addon_settings.hh_out_of_party ~= false and addon_settings.hh_monitored or nil
        -- Pause on KO (Program Options).
        if automation_enabled and addon_settings.hh_pause_on_ko == true and common.is_dead() then
            automation_enabled = false
            addon_settings.automation_enabled = false
            settings.save('omni_sidekick')
            common.printf('You were KO\'d - SideKick UI paused.')
        end
    else
        party_share.monitored = nil
    end

    automation_tick()

    -- Auto Follow while stopped/paused; no-op when the engine handled follow this tick.
    follow_tick()

end)

-- 0x028 categories marking one of our actions *resolving*. The post-action lockout is
-- server-side and starts here, so these restart the command throttle; see
-- automation.notify_action_finished. JAs included: they also catch abilities the player
-- used by hand, which execute_command never sees. The *_begin categories are absent --
-- their own finish packet lands here later; melee (1) never reaches this table.
local ACTION_FINISH_CATEGORIES = {
    [2]  = true,  -- ranged_finish
    [3]  = true,  -- ws_finish
    [4]  = true,  -- spell_finish
    [5]  = true,  -- item_finish
    [6]  = true,  -- job_ability
    [14] = true,  -- job_ability (DNC)
    [15] = true,  -- job_ability (RUN)
}

-- 7 ws, 8 casting, 9 item, 12 ranged. An interrupt arrives as one of these carrying
-- INTERRUPT_PARAM, sends no finish packet, and locks out just the same.
local ACTION_BEGIN_CATEGORIES = { [7] = true, [8] = true, [9] = true, [12] = true }

local function is_action_finish(actionPacket)
    if ACTION_FINISH_CATEGORIES[actionPacket.Type] then return true end
    return ACTION_BEGIN_CATEGORIES[actionPacket.Type]
        and actionPacket.Param == common.INTERRUPT_PARAM
end

-- 0x029 battle-message ids where param1 IS a status id (verified against the
-- CatsEyeXI server enums msg_std.h / msg_basic.h). Everything else on 0x029
-- (damage, misses, synth results, skill-ups, no-effect...) carries an unrelated
-- param and must be ignored, or it injects phantom statuses (e.g. a synth whose
-- param happened to equal Sleep=2 / Terror=28). GAINS: "gains/receives the
-- effect of <status>" and "is <status>" families. LOSSES: EffectWearsOff (206,
-- broadcast in-range on every wear-off) and effect-disappears/dispel.
local STATUS_GAIN_MESSAGES = {
    [186] = true,  -- <user> uses <skill>. <target> gains the effect of <status>
    [203] = true,  -- <target> is <status>
    [205] = true,  -- <target> gains the effect of <status>  (MsgStd GainsEffect)
    [230] = true,  -- <caster> casts <spell>. <target> gains the effect of <status>
    [236] = true,  -- <caster> casts <spell>. <target> is <status>
    [237] = true,  -- <caster> casts <spell>. <target> receives the effect of <status>
    [242] = true,  -- <user> uses <skill>. <target> is <status>
    [243] = true,  -- <user> uses <skill>. <target> receives the effect of <status>
    [266] = true,  -- <target> gains the effect of <status>
    [277] = true,  -- <target> is <status>
    [278] = true,  -- <target> receives the effect of <status>
    [280] = true,  -- <target> is afflicted with <status> (CatsEyeXI status-gain variant; param@0x0C = status id, not in named msg_basic.h enum)
}
local STATUS_LOSE_MESSAGES = {
    [204] = true,  -- <target>'s <status> effect wears off (variant)
    [206] = true,  -- <target>'s <status> effect wears off  (MsgStd EffectWearsOff)
    [343] = true,  -- <target>'s <status> effect disappears! (dispel/erase)
}

ashita.events.register('packet_in', 'sidekick_packet_in', function(e)
    if not is_loaded then
        return
    end

    -- Handle action packets (0x028): casting detection, buff tracking, sleep inference
    -- Message 230 = caster/player gains the effect, 266 = other party members/Trusts gain the effect
    -- Message 83  = buff/debuff removed from target (e.g. Paralyna removes Paralysis)
    -- Cure healing messages (2, 7, 24) on tracked sleeping targets infer wake
    if e.id == 0x028 then
        local actionPacket = parse_packets.parse_action_packet(e)

        -- Corsair roll totals ride on the same parsed packet: cmd_arg identifies the
        -- roll, the caster's own target entry carries the die value and running total.
        -- Costs one table lookup for every other job.
        if job_def and job_def.abilities and job_def.abilities.roll then
            roll_mod.handle_action_packet(actionPacket, addon_settings, job_def)
        end

        -- Determine if we (the player) are the actor
        local party = common.get_party()
        local player_id = party and party:GetMemberServerId(0)
        local actor_is_player = (actionPacket and player_id and actionPacket.UserId == player_id)

        -- Casting detection (always active). Category 8 = casting start (or, with
        -- Param INTERRUPT_PARAM, interrupt), 4 = casting finish; see
        -- common.handle_action_packet.
        if actor_is_player then
            common.handle_action_packet(actionPacket)

            -- Bard manual song timers, steps 2 and 3 of the handshake (step 1 is
            -- the send; see pending_song in lib/actions/buff.lua). Cast start
            -- confirms the song we armed really went out; an interrupt says it
            -- never landed, so nothing may be stamped for it. Both are needed for
            -- the timer to start only once the cast has actually completed.
            if actionPacket.Type == 8 then
                if actionPacket.Param == common.INTERRUPT_PARAM then
                    action_modules.buff.handle_song_interrupted()
                else
                    action_modules.buff.handle_song_cast_start()
                end
            elseif actionPacket.Type == 4 and actionPacket.Param == common.INTERRUPT_PARAM then
                -- Interrupt landing on the finish category instead of the begin one.
                action_modules.buff.handle_song_interrupted()
            end

            -- Our action just resolved — start the throttle from now, not from the
            -- send that may have been a full cast time ago.
            if is_action_finish(actionPacket) then
                automation.notify_action_finished(actionPacket.Type == 4)
            end

            -- Cast finished (category 4) — apply the pending buff to the Trust.
            -- INTERRUPT_PARAM is rejected in case the interrupt lands on category 4:
            -- recording a buff the Trust never got would suppress the recast for the
            -- buff's full duration. No spell id is 28787, so a real cast never trips it.
            if actionPacket.Type == 4 and actionPacket.Param ~= common.INTERRUPT_PARAM then
                common.handle_buff_application()
                -- Same moment for Bard's manual song timers: the song's duration
                -- starts here, so this is where it gets stamped (and where
                -- Troubadour is read). Param is the spell id, which identifies
                -- the song that landed; see buff.handle_song_finished.
                action_modules.buff.handle_song_finished(actionPacket.Param)
            end
        end

        -- Buff gain/loss tracking — casting finish packets only
        if actionPacket and actionPacket.Type == 4 then
            -- Resolve the spell name once for base-duration lookup (timed expiry)
            local spell = AshitaCore:GetResourceManager():GetSpellById(actionPacket.Param)
            local spell_name = spell and spell.Name and spell.Name[1] or nil

            for _, target in ipairs(actionPacket.Targets) do
                for _, action in ipairs(target.Actions) do
                    if action.Message == 230 or action.Message == 266 then
                        -- Base duration for timed expiry (nil = no timer). The
                        -- actor (UserId) is the caster -- used for per-caster song
                        -- slot accounting on the target.
                        local duration = common.base_buff_duration(action.Param, spell_name, target.Id)
                        local source_id = actionPacket.UserId

                        -- Update Trust buff tracking so game_state reflects the change
                        if target.Id >= 0x1000000 then
                            common.apply_trust_buff(target.Id, action.Param, duration, source_id, actionPacket.Param)
                        end

                        -- Update tracked target buff tracking
                        if common.is_tracked_target(target.Id) then
                            common.apply_tracked_target_buff(target.Id, action.Param, duration, source_id, actionPacket.Param)
                        end

                        -- Update alliance member buff tracking
                        if common.is_alliance_member(target.Id) then
                            common.apply_alliance_member_buff(target.Id, action.Param, duration, source_id, actionPacket.Param)
                        end

                        -- Update pet buff/debuff tracking
                        if common.is_pet(target.Id) then
                            common.apply_pet_buff(target.Id, action.Param, duration, source_id, actionPacket.Param)
                        end

                    elseif action.Message == 83 then
                        -- Remove from Trust, tracked target, alliance, and pet buff tracking (all in trust_buffs)
                        if target.Id >= 0x1000000 or common.is_tracked_target(target.Id) or common.is_alliance_member(target.Id) or common.is_pet(target.Id) then
                            common.handle_buff_removal(target.Id, action.Param)
                        end
                    end

                    -- Sleep removal inference: only for cure-type spells cast by the player.
                    -- Cure spells can't miss, so landing on a sleeping target means wake.
                    -- Applies to every packet-tracked ally (Trust/tracked/alliance/pet) --
                    -- none get a reliable wear-off packet, so without this Sleep lingers in
                    -- tracking and wake re-cures every tick until the base-duration timer
                    -- clears it. handle_buff_removal no-ops when Sleep isn't tracked.
                    -- Message 2 = "recovers X HP" (single cure), 7 = "recovers X HP" (AoE cure),
                    -- 24 = Curaga-style HP recovery
                    local packet_tracked = target.Id >= 0x1000000
                        or common.is_tracked_target(target.Id)
                        or common.is_alliance_member(target.Id)
                        or common.is_pet(target.Id)
                    if actor_is_player and packet_tracked then
                        if action.Message == 2 or action.Message == 7 or action.Message == 24 then
                            common.handle_buff_removal(target.Id, 2)   -- Sleep
                            common.handle_buff_removal(target.Id, 19)  -- Sleep II
                        end
                    end
                end
            end
        end
    end

    -- Handle character check response (0x0C9): resolves tracked target level.
    if e.id == 0x0C9 then
        if e.data then
            common.handle_check_packet(e.data)
        end
    end

    -- Detect buff gain/loss via 0x029 (battle message). Catches status changes
    -- 0x028 misses (buffs not cast by the local player, out-of-party targets
    -- getting slept, and every wear-off -- EffectWearsOff is broadcast in-range).
    -- message (0x18) = battle-message id; param (0x0C) = status id, but ONLY when
    -- message is a status gain/loss (STATUS_GAIN/LOSE_MESSAGES). target (0x08) =
    -- entity the effect changed on.
    if e.id == 0x029 then
        if e.data and #e.data >= 0x1A then
            local msg = parse_packets.parse_message_packet(e)

            local server_id = msg.target
            local buff_id   = msg.param

            if server_id > 0 and buff_id > 0 and buff_id ~= 255 then
                -- When the target is dead (entity_status == 3), the server sends a 0x029
                -- packet whose param is the SPELL ID of the rejected raise — not a buff ID.
                -- Treat this as a signal that the target already has a pending raise.
                if get_entity_status_in_gs(server_id) == 3 then
                    common.debugf('[REVIVE] %d is dead — 0x029 param %d is a rejected raise spell ID; setting pending_raise flag',
                        server_id, buff_id)
                    common.set_pending_raise(server_id)
                elseif STATUS_GAIN_MESSAGES[msg.message] or STATUS_LOSE_MESSAGES[msg.message] then
                    -- Target is alive and this is a status gain/loss message, so
                    -- param is a real status id. Any other 0x029 (synth results,
                    -- damage, misses...) is ignored above -- its param is unrelated
                    -- and would otherwise inject a phantom status.
                    if STATUS_LOSE_MESSAGES[msg.message] then
                        -- handle_buff_removal no-ops on untracked ids, so no guard needed.
                        common.handle_buff_removal(server_id, buff_id)
                    else
                        -- Base duration for timed expiry; 0x029 has no spell id, so
                        -- this resolves via song range / buff name only. It also
                        -- carries no caster, so source stays nil (no song eviction --
                        -- 0x028 is the reliable song-detection path anyway).
                        local duration = common.base_buff_duration(buff_id, nil, server_id)

                        -- Update Trust buff tracking
                        if server_id >= 0x1000000 then
                            common.apply_trust_buff(server_id, buff_id, duration)
                        end

                        -- Update tracked target buff tracking
                        if common.is_tracked_target(server_id) then
                            common.apply_tracked_target_buff(server_id, buff_id, duration)
                        end

                        -- Update alliance member buff tracking
                        if common.is_alliance_member(server_id) then
                            common.apply_alliance_member_buff(server_id, buff_id, duration)
                        end

                        -- Update pet buff/debuff tracking (mob debuffs on the pet
                        -- arrive here as an out-of-party target gaining an effect)
                        if common.is_pet(server_id) then
                            common.apply_pet_buff(server_id, buff_id, duration)
                        end
                    end
                end
            end
        end
    end

    -- Clear Trust buffs on zone change (tracked targets survive zoning)
    if e.id == 0x0A then  -- Zone change packet
        common.clear_trust_buffs()
        common.clear_casting_state()
        -- Zoning cancels an in-flight cast without sending an interrupt packet, so
        -- the song we were waiting on must be dropped here too.
        action_modules.buff.handle_song_interrupted()

        -- Stop after zone (opt-in via the Start button right-click menu).
        if automation_enabled and addon_settings and addon_settings.stop_after_zone == true then
            automation_enabled = false
            addon_settings.automation_enabled = false
            common.printf('Automation stopped (zoned).')
        end
    end
end)

ashita.events.register('command', 'sidekick_command', function(e)
    local args = e.command:args()
    
    -- omni change: SideKick UI commands
    if args[1] ~= '/hh' and args[1] ~= '/happyhealer' then
        return
    end
    
    e.blocked = true
    
    -- Handle commands
    local cmd = args[2] and args[2]:lower() or 'config'
    
    if cmd == 'help' then
        common.printf('SideKick UI Commands:')
        common.printf('  /hh - Show configuration UI')
        common.printf('  /hh help - Show this help')
        common.printf('  /hh start - Start automation')
        common.printf('  /hh stop - Stop automation')
        common.printf('  /hh toggle - Toggle automation on/off')
        common.printf('  /hh config - Show configuration UI')
        common.printf('  /hh widget - Toggle the floating profile/job + Start/Stop widget')
        common.printf('  /hh profile - List settings profiles for the current job/subjob')
        common.printf('  /hh profile <name> - Load a settings profile (\'default\' for the working copy)')
        common.printf('  /hh focus <index> - Set focus target (0-5, party member index)')
        common.printf('  /hh focus clear - Clear focus target')
        common.printf('  /hh addtarget - Track current target for automation')
        common.printf('  /hh removetarget <name> - Stop tracking a target')
        common.printf('  /hh panel - Toggle party state info panel')
        common.printf('  /hh debug - Toggle debug mode')
        common.printf('  /hh recast - Show all active ability recast timers')
        common.printf('  /hh roll_test - Self-test the Corsair roll strategy rules')
        common.printf('  /hh afk [on|off|<seconds>] - AFK Sleep: show/toggle/set timeout')
        common.printf('  /hh status - Show current status')
        
    elseif cmd == 'start' then
        automation_enabled = true
        addon_settings.automation_enabled = true
        afk.reset()  -- Start awake with a full AFK interval.
        settings.save('omni_sidekick')
        common.printf('Automation started.')
        
    elseif cmd == 'stop' then
        automation_enabled = false
        addon_settings.automation_enabled = false
        settings.save('omni_sidekick')
        common.printf('Automation stopped.')
        
    elseif cmd == 'toggle' then
        automation_enabled = not automation_enabled
        addon_settings.automation_enabled = automation_enabled
        -- Same fresh interval as 'start' (this is the path the UI Start button takes),
        -- else a restart while asleep comes back still asleep.
        if automation_enabled then afk.reset() end
        settings.save('omni_sidekick')
        common.printf('Automation %s.', automation_enabled and 'enabled' or 'disabled')
        
    elseif cmd == 'config' then
        ui_config.toggle()
        
    elseif cmd == 'widget' then
        -- Persisted by the unload handler, same as /sidekick config.
        ui_config.toggle_widget()

    elseif cmd == 'profile' then
        -- Same ops and ctx the profile popup uses (lib/ui/config.lua), so a
        -- command load parks the Default working copy, backfills newer keys and
        -- refreshes session mirrors exactly like a click in the list.
        local ops = ui_config.profile_ops
        local ctx = { settings = addon_settings, job_def = job_def,
            save_callback = function() settings.save('omni_sidekick') end }
        -- Profile names may contain spaces: everything after the subcommand is the name.
        local name = table.concat(args, ' ', 3)

        if not job_def then
            common.errorf('No job loaded; profiles are per job/subjob combo.')
        elseif common.is_loading() then
            -- Zoning blanks the job to UNK/None; every branch below would key
            -- (and on-demand create) profiles['UNK/None'].
            common.errorf('Zoning; try again once loaded.')
        elseif name == '' then
            local names = ops.names(ctx)
            local active = ops.active(ctx) or 'Default'
            common.printf('Profiles for %s (active: %s): Default%s',
                common.get_job_combo(), active,
                #names > 0 and (', ' .. table.concat(names, ', ')) or '')
        elseif name:lower() == 'default' then
            ops.load_default(ctx)
            common.printf('Profile: Default (working copy).')
        else
            local stored = ops.find(ctx, name)
            if stored then
                ops.load(ctx, stored)
                common.printf('Profile loaded: %s', stored)
            else
                common.errorf('No profile named "%s" for %s. /hh profile lists them.',
                    name, common.get_job_combo())
            end
        end

    elseif cmd == 'focus' then
        local subcmd = args[3] and args[3]:lower()
        
        if subcmd == 'clear' then
            addon_settings.focus_target = nil
            addon_settings.focus_enabled = false
            settings.save('omni_sidekick')
            common.printf('Focus target cleared.')
        elseif subcmd == 'name' and args[4] then
            -- omni: focus anyone by name (party, alliance or the monitored party).
            addon_settings.focus_target = table.concat(args, ' ', 4)
            addon_settings.focus_enabled = true
            settings.save('omni_sidekick')
            common.printf('Focus target set to %s', addon_settings.focus_target)
        elseif subcmd and tonumber(subcmd) then
            local index = tonumber(subcmd)
            if index >= 0 and index <= 5 then
                local member_name = common.get_party_member_name(index)
                if member_name then
                    addon_settings.focus_target = member_name
                    addon_settings.focus_enabled = true
                    settings.save('omni_sidekick')
                    common.printf('Focus target set to %s (P%d)', member_name, index)
                else
                    common.errorf('Party member %d not found or not active.', index)
                end
            else
                common.errorf('Invalid party index. Use 0-5.')
            end
        else
            common.printf('Usage: /hh focus <index> or /hh focus clear')
        end
        
    elseif cmd == 'panel' then
        ui_panel.toggle()
        common.printf('Party state panel %s.', ui_panel.is_visible() and 'shown' or 'hidden')

    elseif cmd == 'debug' then
        common.debug = not common.debug
        common.printf('Debug mode %s.', common.debug and 'enabled' or 'disabled')
        
    elseif cmd == 'recast' then
        common.show_recast_timers()

    elseif cmd == 'roll_test' then
        -- roll_strategy is pure, so its decision table can be verified without a live
        -- Corsair or a real roll sequence.
        require('lib.core.roll_strategy').self_test(function(line)
            common.printf('%s', line)
        end)

    elseif cmd == 'status' then
        common.printf('SideKick UI Status:')
        common.printf('  Job: %s', job_def and job_def.job_name or 'Not loaded')
        common.printf('  Automation: %s', automation_enabled and 'Enabled' or 'Disabled')
        common.printf('  Focus Target: %s', addon_settings.focus_target or 'None')
        common.printf('  Debug Mode: %s', common.debug and 'Enabled' or 'Disabled')        local tracked = common.get_tracked_targets()
        local tracked_names = {}
        for _, tt in pairs(tracked) do table.insert(tracked_names, tt.name) end
        if #tracked_names > 0 then
            common.printf('  Tracked Targets: %s', table.concat(tracked_names, ', '))
        end
        
    elseif cmd == 'afk' then
        -- AFK Sleep. Timeout is read/written in SECONDS here; the config slider
        -- shows the same value in minutes.
        local subcmd = args[3] and args[3]:lower()

        if subcmd == nil then
            common.printf('AFK Sleep: %s, timeout %ds, currently %s.',
                addon_settings.afk_enabled and 'Enabled' or 'Disabled',
                addon_settings.afk_timeout or 600,
                afk.is_sleeping() and 'asleep' or 'awake')
        elseif subcmd == 'on' or subcmd == 'off' then
            addon_settings.afk_enabled = (subcmd == 'on')
            if not addon_settings.afk_enabled then
                afk.reset()  -- Never leave automation stuck asleep after disabling.
            end
            settings.save('omni_sidekick')
            common.printf('AFK Sleep %s.', addon_settings.afk_enabled and 'enabled' or 'disabled')
        elseif tonumber(subcmd) then
            local seconds = math.floor(tonumber(subcmd))
            if seconds < 60 then seconds = 60 end
            if seconds > 3600 then seconds = 3600 end
            addon_settings.afk_timeout = seconds
            afk.reset()  -- Restart the interval so the new timeout takes effect now.
            settings.save('omni_sidekick')
            common.printf('AFK Sleep timeout set to %ds.', seconds)
        else
            common.printf('Usage: /hh afk [on|off|<seconds 60-3600>]')
        end

    elseif cmd == 'addtarget' then
        -- Add current target as a tracked target
        local targets_lib = common.targets
        local target_entity = targets_lib.get_t()
        if not target_entity then
            common.errorf('No target selected.')
        else
            local spawn_flags = target_entity.SpawnFlags or 0
            local is_pc = bit.band(spawn_flags, 0x0001) ~= 0
            local target_sid = target_entity.ServerId or 0
            if not is_pc or target_sid == 0 then
                common.errorf('Target is not a player character.')
            elseif target_sid >= 0x1000000 then
                common.errorf('Target is a Trust or NPC.')
            else
                local added = common.add_tracked_target(target_entity)
                if not added then
                    common.errorf('%s is already in party or being tracked.', target_entity.Name or 'Target')
                end
            end
        end
        
    elseif cmd == 'removetarget' then
        -- Remove a tracked target by name
        local target_name = args[3]
        if not target_name then
            common.errorf('Usage: /hh removetarget <name>')
        else
            common.remove_tracked_target_by_name(target_name)
        end

    else
        common.printf('Unknown command: %s. Type /hh help for commands.', cmd)
    end
end)

-- omni addition: what the Healer tab reads and calls.
-- omni: can you use this ability / spell right now? (main job up to your level; support job up to
-- its level, and no main-job-only ones such as 2-hours, merit abilities, Geo spells)
local function can_use_now(a)
    local ml, sl = common.get_player_level()
    local lvl = (a.is_main_job ~= false) and (ml or 0) or (sl or 0)
    if (tonumber(a.level) or 0) > lvl then return false end
    if a.is_main_job == false and a.main_job_only then return false end
    return true
end

return {
    is_running  = function () return automation_enabled == true; end,
    is_sleeping = function () local ok, v = pcall(afk.is_sleeping); return ok and v == true; end,
    job_name    = function () return job_def and job_def.job_name or nil; end,
    has_job     = function () return job_def ~= nil; end,
    config_open = function () return ui_config.is_visible(); end,
    panel_open  = function () return ui_panel.is_visible(); end,
    widget_open = function () return ui_config.is_widget_visible(); end,
    focus_target = function () return addon_settings and addon_settings.focus_target or nil; end,
    last_action  = function () return automation.last_command, automation.last_command_at; end,
    -- Tick boxes: is this person skipped, and flip them on/off (saved).
    is_skipped   = function (name) return common.is_skipped(name); end,
    toggle_skip  = function (name)
        if not addon_settings or not name then return; end
        addon_settings.hh_skip = addon_settings.hh_skip or {};
        local key = name:lower();
        if addon_settings.hh_skip[key] then addon_settings.hh_skip[key] = nil; else addon_settings.hh_skip[key] = true; end
        common.skip_names = addon_settings.hh_skip;
        settings.save('omni_sidekick');
    end,
    -- Monitored Player (Cure Please style): other characters running omni on this PC.
    others       = function () local ok, v = pcall(party_share.others); return ok and v or {}; end,
    monitored    = function () local m = addon_settings and addon_settings.hh_monitored; return (m ~= nil and m ~= '') and m or nil; end,
    set_monitored = function (name)
        if not addon_settings then return; end
        addon_settings.hh_monitored = name or '';
        party_share.monitored = addon_settings.hh_monitored;
        settings.save('omni_sidekick');
        common.printf(name and ('Monitored player: ' .. name) or 'Monitored player cleared.');
    end,
    roster       = function (name) return party_share.roster(name); end,
    sharing      = function () local ok, v = pcall(party_share.sharing); return ok and v == true; end,
    -- Debuff Removal page: the removal spells this job has, and status names.
    debuff_spells = function ()
        local out = {};
        for _, a in ipairs(job_def and job_def.abilities and job_def.abilities.debuff_removal or {}) do
            if can_use_now(a) then out[a.name] = true; end
        end
        return out;
    end,
    debuff_names = function () return common.DEBUFF_NAMES; end,
    erase_ids    = function () return common.ERASABLE_DEBUFFS or {}; end,
    -- Item Debuff Removal: { key, item, debuff, count } per item (count nil = bags not loaded).
    item_removals = function ()
        local item = require('lib.actions.item');
        local out = {};
        for _, e in ipairs(item.REMOVALS or {}) do
            local ok, n = pcall(item.get_item_count, e.item_id);
            out[#out + 1] = { key = e.setting_key, item = e.item_name, debuff = e.debuff_name, count = ok and n or nil };
        end
        return out;
    end,
    -- Save page: named settings, one list per main/sub job (e.g. WHM/SCH).
    combo        = function () local ok, v = pcall(common.get_job_combo); return ok and v or '?'; end,
    profile      = function (op, name)
        if not addon_settings or not job_def then return nil; end
        local ops = ui_config.profile_ops;
        local ctx = { settings = addon_settings, job_def = job_def,
            save_callback = function () settings.save('omni_sidekick'); end };
        if op == 'names' then return ops.names(ctx); end
        if op == 'active' then return ops.active(ctx); end
        if op == 'save' then return ops.save_as(ctx, name); end
        if op == 'load' then return ops.load(ctx, name); end
        if op == 'default' then return ops.load_default(ctx); end
        if op == 'new' then return ops.new(ctx); end
        if op == 'delete' then return ops.delete(ctx, name); end
    end,
    -- Enhancing page: one row per buff (a tiered/element group is one row).
    --   { key, label, group = true/false, target = true (can go on others) / false (self or area),
    --     names = { tiers, best first } }
    buff_rows    = function ()
        local rows, by_key = {}, {};
        local LABELS = { regen = 'Regen', protect = 'Protect', shell = 'Shell', protectra = 'Protectra',
            shellra = 'Shellra', barelement = 'Bar Element', barstatus = 'Bar Status', reraise = 'Reraise',
            enspell = 'Enspell', spikes = 'Spikes', storm = 'Storm', afflatus = 'Afflatus', arts = 'Arts',
            addendum = 'Addendum', refresh = 'Refresh', haste = 'Haste', phalanx = 'Phalanx' };
        for _, a in ipairs(job_def and job_def.abilities and job_def.abilities.buff or {}) do
            if a.magic ~= 'song' and a.magic ~= 'geomancy' and a.group ~= 'geo_buff' and can_use_now(a) then
                local grouped = a.group ~= nil and addon_settings['ungrouped_' .. a.group] ~= true;
                local key = grouped and a.group or a.name;
                local row = by_key[key];
                if row == nil then
                    row = { key = key, group = grouped, target = type(a.command) == 'function', names = {},
                        label = grouped and (LABELS[a.group] or (a.group:sub(1, 1):upper() .. a.group:sub(2))) or a.name };
                    by_key[key] = row;
                    rows[#rows + 1] = row;
                end
                row.names[#row.names + 1] = a.name;
            end
        end
        return rows;
    end,
    -- Singing page: one row per song group, same shape as buff_rows.
    song_rows    = function ()
        local rows, by_key = {}, {};
        for _, a in ipairs(job_def and job_def.abilities and job_def.abilities.buff or {}) do
            if a.magic == 'song' and can_use_now(a) then
                local grouped = a.group ~= nil and addon_settings['ungrouped_' .. a.group] ~= true;
                local key = grouped and a.group or a.name;
                local row = by_key[key];
                if row == nil then
                    -- Song rows are named for what they give, not the song family.
                    local SONG_LABELS = { ballad = 'Refresh', march = 'Haste', minuet = 'Attack', madrigal = 'Accuracy',
                        prelude = 'Ranged Acc.', mambo = 'Evasion', minne = 'Defense', paeon = 'Regen', etude = 'Stat Boost',
                        carol = 'Element Res.', mazurka = 'Move Speed', resistance = 'Status Res.' };
                    local okc, cm = pcall(require, 'lib.core.common');
                    local shown = (okc and cm.display_name) and cm.display_name(a.name) or a.name;
                    row = { key = key, group = grouped, target = type(a.command) == 'function', names = {},
                        label = grouped and (SONG_LABELS[a.group] or (a.group:sub(1, 1):upper() .. a.group:sub(2))) or shown };
                    by_key[key] = row;
                    rows[#rows + 1] = row;
                end
                row.names[#row.names + 1] = a.name;
            end
        end
        return rows;
    end,
    -- Bard Songs page. The plan is saved in hh_songs:
    --   party = { s1, s2 }                     sung to everyone (area)
    --   m0..m5 = { pian = bool, s1, s2 }       pian = that member gets their own two songs (Pianissimo)
    song_names   = function ()
        local out = {};
        for _, a in ipairs(job_def and job_def.abilities and job_def.abilities.buff or {}) do
            if a.magic == 'song' then out[#out + 1] = a.name; end
        end
        return out;
    end,
    songs_plan   = function ()
        if not addon_settings then return nil; end
        addon_settings.hh_songs = addon_settings.hh_songs or T{};
        local p = addon_settings.hh_songs;
        p.party = p.party or T{};
        for i = 0, 5 do p['m' .. i] = p['m' .. i] or T{}; end
        return p;
    end,
    -- Turn the plan into the engine's song settings: each song is its own row
    -- (ungrouped), area ('A') for the party songs, a party slot for Pianissimo songs.
    songs_apply  = function ()
        if not addon_settings or not job_def then return; end
        local p = addon_settings.hh_songs or {};
        local live = ui_config.get_party_buffs();
        addon_settings.party_buffs = addon_settings.party_buffs or T{};
        local want = {};   -- [song] = { [idx] = true }
        local function add(song, idx)
            if song and song ~= '' then want[song] = want[song] or {}; want[song][idx] = true; end
        end
        add(p.party and p.party.s1, 'A');
        add(p.party and p.party.s2, 'A');
        local any_pian = false;
        for i = 0, 5 do
            local m = p['m' .. i];
            if m and m.pian then
                any_pian = true;
                add(m.s1, i);
                add(m.s2, i);
            end
        end
        for _, a in ipairs(job_def.abilities.buff or {}) do
            if a.magic == 'song' then
                if a.group then addon_settings['ungrouped_' .. a.group] = true; end
                local targets = want[a.name] or {};
                local row = {};
                local srow = T{};
                for _, idx in ipairs({ 'A', 0, 1, 2, 3, 4, 5 }) do
                    row[idx] = targets[idx] == true;
                    srow[idx] = targets[idx] == true;
                end
                live[a.name] = row;
                addon_settings.party_buffs[a.name] = srow;
                addon_settings['disabled_' .. a.name:gsub(' ', '_')] = (want[a.name] == nil);
                if a.group then live[a.group] = nil; addon_settings.party_buffs[a.group] = nil; end
            end
        end
        if any_pian then addon_settings.disabled_Pianissimo = false; end
        settings.save('omni_sidekick');
    end,
    -- Geomancy page: spell names in one group of one ability list ('buff' or 'geo').
    group_names  = function (list, group)
        local out = {};
        for _, a in ipairs(job_def and job_def.abilities and job_def.abilities[list] or {}) do
            if a.group == group then out[#out + 1] = a.name; end
        end
        return out;
    end,
    -- Job Abilities page: every job ability this job/subjob has, as on/off rows.
    ja_rows      = function ()
        local rows, seen = {}, {};
        for list, abilities in pairs(job_def and job_def.abilities or {}) do
            if type(abilities) == 'table' then
                for _, a in ipairs(abilities) do
                    local cmd = type(a.command) == 'string' and a.command or '';
                    local is_ja = a.spell_id == nil and a.magic == nil and (cmd:find('^/ja') ~= nil or a.recast_id ~= nil);
                    -- omni: only what you can use now - main job up to your level, support job up
                    -- to its level (no 2-hours / merit abilities on the support job)
                    if not can_use_now(a) then is_ja = false end
                    if is_ja and a.name then
                        local grouped = a.group ~= nil and addon_settings['ungrouped_' .. a.group] ~= true
                            and list == 'buff';
                        local key = grouped and a.group or a.name;
                        if not seen[key] then
                            seen[key] = true;
                            rows[#rows + 1] = { key = key, group = grouped, main = a.is_main_job ~= false,
                                label = grouped and (a.group:sub(1, 1):upper() .. a.group:sub(2)) or a.name,
                                default_off = a.default_off, level = a.level, sp = a.sp, merit = a.merit,
                                target = a.target };
                        end
                    end
                end
            end
        end
        table.sort(rows, function (x, y) return x.label < y.label; end);
        return rows;
    end,
    party_names  = function ()
        local out = {};
        for i = 1, 5 do
            local n = common.get_party_member_name(i);
            if n and n ~= '' then out[#out + 1] = n; end
        end
        return out;
    end,
    main_sub     = function ()
        local ok, v = pcall(common.get_job_combo);
        local m, sj = tostring(ok and v or '?/?'):match('^(.-)/(.*)$');
        return m or '?', sj or '?';
    end,
    -- Single-target buffs: is it on for target idx (0 = you, 1-5 = party slots)?
    buff_on      = function (key, idx)
        local live = ui_config.get_party_buffs();
        local t = live[key] or (addon_settings.party_buffs and addon_settings.party_buffs[key]);
        return t ~= nil and t[idx] == true;
    end,
    buff_set     = function (key, is_group, idx, on)
        local live = ui_config.get_party_buffs();
        live[key] = live[key] or {};
        live[key][idx] = on;
        addon_settings.party_buffs = addon_settings.party_buffs or T{};
        addon_settings.party_buffs[key] = addon_settings.party_buffs[key] or T{};
        addon_settings.party_buffs[key][idx] = on;
        local any = false;
        for _, v in pairs(live[key]) do if v == true then any = true; end end
        if is_group then addon_settings['disabled_group_' .. key] = not any;
        else addon_settings['disabled_' .. key:gsub(' ', '_')] = not any; end
        settings.save('omni_sidekick');
    end,
    -- Self / area buffs: on or off.
    self_on      = function (key, is_group, default_off)
        local k = is_group and ('disabled_group_' .. key) or ('disabled_' .. key:gsub(' ', '_'));
        local v = addon_settings[k];
        if v == nil then return not default_off; end   -- omni: the added abilities start unticked
        return v ~= true;
    end,
    self_set     = function (key, is_group, on)
        local k = is_group and ('disabled_group_' .. key) or ('disabled_' .. key:gsub(' ', '_'));
        addon_settings[k] = not on;
        settings.save('omni_sidekick');
    end,
    -- Which tier / element a group uses (nil = the best one you can cast).
    buff_pick    = function (key) return addon_settings['selected_' .. key]; end,
    buff_pick_set = function (key, name)
        addon_settings['selected_' .. key] = name;
        settings.save('omni_sidekick');
    end,

    -- Healing page (Cure Please style): the live settings and the spells this job has.
    settings     = function () return job_def and addon_settings or nil; end,
    save         = function () pcall(function () settings.save('omni_sidekick'); end); end,
    base_value   = function (name)
        for _, list in ipairs({ 'heal', 'heal_aoe' }) do
            for _, a in ipairs(job_def and job_def.abilities and job_def.abilities[list] or {}) do
                if a.name == name then return tonumber(a.value) or 0; end
            end
        end
        return 0;
    end,
    -- [spell name] = the amount shown when you haven't typed one (only spells this job has).
    heal_spells  = function ()
        local out = {};
        if not job_def or not job_def.abilities then return out; end
        local heal = require('lib.actions.heal');
        local pot = tonumber(addon_settings and addon_settings.cure_potency) or 0;
        for _, a in ipairs(job_def.abilities.heal or {}) do
            if can_use_now(a) then out[a.name] = math.floor((tonumber(a.value) or 0) * (1 + pot / 100)); end
        end
        for _, a in ipairs(job_def.abilities.heal_aoe or {}) do
            if can_use_now(a) then out[a.name] = heal.HH_CURAGA_DEFAULTS[a.name] or math.floor(tonumber(a.value) or 0); end
        end
        return out;
    end,
};
