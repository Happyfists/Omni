--[[
Omni Core - a full VanaCore HUD by Happyfists, with omni's tools to come. A new project: the Ashita omni addon
stays as it is.

0.1: the main bar (oc_bar.lua) and its settings card. Everything else will hang off the bar.
0.2: the Gear & Bags panel (oc_gear.lua): gear grid with click-to-swap, bag bars, gil tracker.
0.3: the bar full width along the top, and the game's help bar ("Log Window" + help text) hidden while Omni Core runs.
0.4: the chat (oc_chat.lua), working the way YunaUI's does: tabs, combat log beside it, fading lines, the game's chat hidden.
0.5: the chat in the bottom-left corner, the game's compass + clock kept just above it (they follow it).
0.6: Omni Core's own fancy compass (oc_compass.lua), a ring floating over the minimap; the game's compass hidden.
0.7: the game's typing line docked inside the Omni Core chat (a slot opens above the tabs while you type).
0.7.1: the slot is a clear frame and the game's windows are drawn over Omni Core's, so what you type shows;
       the tabs stay at the bottom.
0.7.2: neater typing line: centred in the chat, the slot sized to it, a thin frame hugging it.
0.7.3: the typing row is part of the chat (full width, its own shade and hairline); the chat widens to hold the line.
0.7.4: the game's typing bar made see-through (no background, no border, no mode tab): only your words, on the chat's row.
0.7.5: the typing bar's own colours set to Omni Core's dark glass (it came out pale: white text on white).
0.7.6: the typing bar takes the colour of the channel you're on (party blue, linkshell green...), with its name.
0.7.7: /oc typing look game|chat|clear to try the bar's looks live; /oc typing info shows its settings; the channel's
       name moved to the tab row (the game's bar covered it).
0.7.8: the typing row is solid dark glass (the bar IS see-through: bright ground showed through, white on white);
       "/p ...", "/l ..." typed at the start of the line set the channel colour too.
0.7.9: the chat and the combat log exactly the same height (same top, same bottom row).
0.7.10: the typing channel taken from your own last line coming back into the chat (party, LS...); it stuck on Say.
0.7.11: ...and from the game's Chat menu the moment you pick Say / Party / Linkshell / ...
0.7.12: no more flicker: a typed /p (with or without a space) holds while you type; the game's bar isn't re-coloured
        on each change (it's see-through: Omni Core's row carries the colour).
0.8.0: Omni Core draws the typing line itself (as FancyChat does): what you type is read from the game's chat manager,
       shown in the channel's colour with its own caret; the game's typing bar is kept off the screen (input.hide).
0.8.1: 'black' look (the default): typing row solid black, words WHITE; if the game's own bar ever shows it is solid
       black too (its text is white). typing_color: 'white' / 'channel' / '#RRGGBB' (/oc typing color ...).
0.8.2: the action menu (Chat, Magic, Abilities... Check) and the lists it opens sit just above the chat's typing
       row and tabs, with no frame behind them - only the buttons (VanaCore action.* / menus.*). /oc menu.
0.8.3: compact battle lines (oc_combat.lua): [Actor] 512 HP Cure IV → Target, names coloured you / party / players /
       monsters, a song on several people folded into one line ({3}: a, b, and c). The game's in-message line
       break is a space now ("Erase. Chira's..."). /oc compact.
0.8.4: the action menu ABOVE the chat window (right of the compass), its buttons in Omni Core's look (VanaCore
       action.buttons.*: flat dark glass, cyan selected); the lists it opens keep their own frame again.
0.8.5: battle log on the LEFT, chat beside it (combat_left; /oc swap). "High-end" look for the game's menus:
       action buttons as floating chips (no box lines, only the selected one edged in cyan, Segoe UI Semibold), and
       every game window (spell lists etc.) dark glass with a fine cyan line and rounded corners (window_look; /oc windows).
0.8.6: the Network box (connection %, sent, received) and the frame rate in the top bar; the game's Network box hidden
       (gameui network_window, read through gameui.window('netstat')) and VanaCore's FPS counter off (fps.display).
       If the box can't be read while hidden, it's shown again (net_blind). /oc net, /oc fps.
0.8.7: the compass ring smaller (150) above the battle log in the screen's left corner (compass_left), monsters on it as
       red dots (compass_mobs); the action menu beside it at the left (not above the chat).
0.8.8: the game's Network box gone for good: VanaCore's own switch (network.panel = 0, the player's value put back on
       unload) instead of gameui network_window, which left it showing; no more showing it again when it can't be read.
0.8.9: Gear & Bags as one compact panel in place of equipmon + HXUI's gil and inventory trackers: the 4x4 grid,
       gil with a coin, the inventory count and its slots as dots (cyan / amber / red); every bag's count on hover.
0.9.0: the clock line at the left too (above the left window, the battle log); map and compass off for now
       (compass_off: the game's compass hidden, Omni Core's ring not drawn - the author will redo the map later).
0.9.1: the game's maximized chat (full log) replaced: VanaCore fulllog.hide on, and while the game has it open Omni
       Core shows its own full log (every chat and battle line in its colours, tabs, wheel scroll). /oc log.
0.9.2: the inventory slots as small squares, not dots.
1.3.33: Happy Pops - the Lock button and /pops lock taken out (only every ToD you type in or add with Killed counts)
1.3.32: Trusts page - 'Log in to see your trusts' while logged in (your name now read from the party list); your
        trusts read the same way the SCH bar reads known spells
1.3.31: RoE list - long objective names cut to fit (whole name on hover), no longer running under 'finished' and the buttons
1.3.30: the public version keeps the game's compass (minimap) - it was hidden on a fresh install
1.3.29: the menus' theme colour stronger (more of the theme's accent, the frame in it)
1.3.28: the game's menu and list backgrounds in each theme's colours (frames and buttons left as the game's) - /oc menubg turns it off
1.3.27: the game's TP box (HP Gauge) beside the target window hidden - /oc tpbox brings it back
1.3.26: Trusts page - job badges taken off
1.3.25: Tools > Trusts: five saved sets per character - pick your trusts, put them in order, one click calls them
        all (skipping any already out); Release all; /oc trusts 1-5 | release | stop. Saved to trusts_<name>.txt.
1.3.24: the game's pop-up menus and windows back to the game's own look (Omni Core's window and button look off;
        /oc windows turns it on again), and Omni Core's trust badges off - FancyTrusts does those.
1.3.23: while you type, the chat's glass comes back so the typing pop-up lists (sent lines, commands) are readable.
1.3.22: the game chat's windows always clear - no glass, no edge, just the outlined words (as when they'd faded);
        chat_glass = true for the glass back.
1.3.21: Happy Pops: HNMs and NMs on their own tabs (the number of running timers on each).
1.3.20: menus readable: the chosen button a deeper accent with WHITE words (bright accent with light words was
        unreadable), and the menus' own words 13 not 15, so long names (Beastmaster, Puppetmaster, Rune Fencer) aren't
        squashed.
1.3.19: the game's typing line can't stay hidden / black from Omni Core's old typing line (all its keys checked every
        2 s and put right), and the bar's edge is only drawn when the line is in the middle window.
1.3.18: what you type shows again - Omni Core's typing-bar glass only fills to the right of the game's line now (it
        was drawn over the words); the accent edge round the full width stays.
1.3.17: battle lines coloured by kind in the game's chat: spells cyan, abilities lime, weapon skills / TP moves
        orange, healing green, buffs, debuffs pink, damage numbers, defeats red, wear-offs - each a chat channel's colour
        (game_colors to change; /oc colortest shows them).
1.3.16: the typing line stays in the middle window: if its settings get undone (they did, and it followed Window 1
        back to the left), Omni Core writes them again within 2 s.
1.3.15: the chat windows keep their width when you type (they'd shrunk to the typing line), and the typing bar
        reads as the window's full width: Omni Core draws its glass and accent edge right across behind the game's line.
1.3.14: with the game's chat, battle lines in Omni Core's short form ("[Yoke] Mage's Ballad -> {3}: Yoke, Paofu, and
        Yoxi (Ballad)"), and other people's plain attacks (hits, misses, crits, ranged) kept out - only their weapon
        skills, TP moves and magic show; yours and any aimed at you stay. game_compact / game_hide_melee = false.
1.3.13: the chat window no longer grows and shrinks back: the typing line's width is learnt only while it's open.
1.3.12: the typing line back INSIDE its chat window, along the bottom, 4 px from each edge, the window just wider
        than the line so it fills it.
1.3.11: the bold buttons a little closer together and 1 px slimmer, so every one fits inside its menu.
1.3.10: the typing line has its own row under the chat windows (they sit a bar's height higher), and its window is
        exactly the line's width, so they line up edge to edge.
1.3.9: menus as bold buttons (each its own dark button, the chosen one filled bright in the theme's accent, dark
        words); the game chat's Window 1 narrower and Window 2 wider (game_w1 460, game_w2 680), the typing line in
        the wider one.
1.3.8: menus calmer: the chosen row a soft accent tint with a thin edge, crisp Segoe UI Semibold 13, no outline.
        With the game's chat, Gear & Bags and the damage meter back beside the chat (right of the right-hand window,
        at the chat's own height); the compass over the left one.
1.3.7: menus redone as a modern list - rows melt into the glass, the chosen one a solid accent bar with white words,
        Segoe UI 15 indented; Window 1 on the left and Window 2 beside it (game_win1_left; /oc swap flips them).
1.3.6: with the game's own chat, the action menu and the spell / ability / weapon skill lists keep Omni Core's look
        (theme chips, clean True Font with a soft outline) - they'd gone back to the game's old letters with 1.3.0.
1.3.5: the game's Trust list shows each trust's job on a badge over its white dot (NIN, WHM...), coloured by role -
        tanks blue, healers green, support purple, damage red (oc_trustjobs.lua; jobs from LandSandBoat). trust_jobs = false.
1.3.4: the typing line sits fully inside the chat's frame (6 px in from the edges; the chat as wide as the line).
1.3.3: the game chat's glass fades away after 45 s with no new line or typing (chat_idle; chat_fade = false keeps
        it), back at once with the next line.
1.3.2: the typing line opens inside the main chat window, along its bottom and centred across it.
1.3.1: Settings > Chat: the chat switch's words shorter (they ran under the switch).
1.3.0: the chat rebuilt the other way round (the author: "look like the new one but work as well as the original"): it IS the
        game's own chat now - its log, Log Window 2 (the battle log) and typing line - so typing, scrolling, wrapping
        and channels are the game's, restyled by VanaCore in Omni Core's look: theme glass, accent edge, rounded
        corners, True Font Bahnschrift with a dark edge, [hh:mm:ss] times, flat short tabs, 5000 lines back, sent
        lines 50 back. Gil / RoE lines you hide stay hidden. Settings > Chat > "Omni Core draws the chat" (or /oc chat)
        brings Omni Core's own back.
1.2.39: chat - "High-Quality" in a craft result hot pink; the item in a drop line (finds ... on, obtains, lots,
        was lost) in bright aqua-green against the line's gold.
1.2.38: SideKick: "Turn it on" after an Off really starts it again (1.2.37 brought the page back but not its
        engine, so Start did nothing); "Turn SideKick off" moved to the right and ignored for 2 s after turning on
        (a double-click on Turn it on had switched it straight off).
1.2.37: SideKick can be turned off completely: "Off" on its widget or "Turn SideKick off" on its page stops it,
        lets it save and takes away everything it runs (no casting, no widget) until "Turn it on" again.
1.2.36: target bar: a player's job beside their name ("PLD 75 / WAR 37") - party and alliance members always,
        anyone else once you've /checked them (kept for the session; anon players show nothing).
1.2.35: Adeptus trials: a kill isn't counted twice (the server's count line coming before the "defeats" line, or the
        same defeat line twice).
1.2.34: SideKick's floating widget (/hh widget) redrawn as a card: SIDEKICK + your job (BRD 75 / WHM 37), the
        profile button beside a big green Start / red Stop, the status with a breathing light, + Track Target when
        it applies; the border takes the status colour. Same actions as before.
1.2.33: Happy Pops' table fits the page (name, countdown and pop date share the width; shorter dates).
1.2.32: the Items list (inventory) put just under the top bar when the bar's at the top, so its count shows
        (VanaCore inventory.move; /oc menus down <n> = the gap, 6; inv_dock = false: the game's place). 1.2.31's
        drop of the lists over the chat undone - it wasn't them.
1.2.30: the SCH Bar's storm buttons (the row under the bursts) have the same moving pictures.
1.2.29: the SCH Bar burst pictures redone properly: a real flame (four rippling tongues, red to a white core,
        swaying and licking, embers), a faceted ice crystal with a glint and frost, gusts and leaves, a floating boulder
        with glowing cracks, forked lightning that flashes the sky, waves with bubbles, a shining sun, a dark vortex.
1.2.28: SCH Bar's Magic Burst buttons have moving pictures for their element (fire flickers, ice glints, wind swirls,
        earth bobs, thunder flashes, water ripples, light shines, dark swirls) - Omni Core's copy of omni_schbar.lua.
        sch_bar_anim = false brings the still storm icons back.
1.2.27: party list - no LOT on the rows any more (the Lots panel has them; party_lots = true brings them back), and
        every theme has three bars (HP, MP, TP) and a solid TP number (white, gold from 1000, dark edge).
1.2.26: chat colours back for shouts and yells (lost in 1.2.21), yells ("Name[Zone]: ...") coloured, and the
        server's own lines that come in a talk mode (LS points, Activity Points, Summit) get their colours.
1.2.25: Items > Marceo Fish (own copy only): every fish Marceo in Norg takes and what it gives, fish in your bags
        marked, search by fish or reward (oc_marceo.lua, oc_marceo_data.lua from BG-Wiki).
1.2.24: Adeptus trials: the list is taken from Adeptus handing them out ("10 Orcish Trooper in ..."), and a reminder
        row for a trial not in the list (Proconsul XII, 20 Nov) is added instead of dropped.
1.2.23: the compass pill always shows your X / Y ("F-7 | 123, -45"), on every theme - the map square in front
        when the game gives it (and it asks again after a zone if it stopped answering). compass_coords = false hides X / Y.
1.2.22: Happy Translate (Omni Core's own copy, omni_translate.lua) translates Chinese lines with an English word in
        them ("zhi jie da love ?"): 3+ pinyin words at 70% pinyin now count, not just 85%.
1.2.21: chat colours more distinct - linkshell a real green (#4FF07A), linkshell 2 lime (#C9F25A), search results
        a real blue (#5E92FF).
1.2.20: the leader's crown sits neatly on top of the job emblem (no disc behind it, a soft shadow); SYNC a small tag
        beside it.
1.2.19: the spell / ability description bar can be moved (Move & Lock: Descriptions - it shows a sample while
        unlocked); no more "65535 TP" on abilities that use none. Chat times with seconds (16:12:05).
1.2.18: party list - portrait cards: two bars only (HP, MP), TP as its number; 16-bit box: each of the three TP
        blocks is 1000 and fills only when whole (the way to the next shows faintly along its bottom). Party leader
        (crown; brighter for the alliance leader) and level sync (SYNC) markers on each card's top-left corner.
1.2.17: Dynamis > Drops: pick a zone - its relic armour, -1 pieces (Dreamlands), CatsEyeXI's GEO / RUN relic and the
        Dynamis 2.0 bosses / chapter NMs with pop items and drops; green when it's in a bag (or upgraded to +1 / +2), red
        when not, tick for what's on a slip or a mule; all jobs or just yours (oc_dyna.lua, oc_dyna_data.lua).
1.2.16: every item in the Lots box: Lot / Pass (this drop) and AL / AP (auto lot / auto pass from now on) - saved
        both in Happy Loot's list and in Lootwhore's profile (/lw add + /lw export); lit when on, click again to take
        it off (both). cfg.loot_lw = false leaves Lootwhore alone. Adeptus page rows neatened (- / + keys, count column).
1.2.15: SideKick UI's pages no longer cut off: its page is as tall as what it drew (it filled the room it was given and
        couldn't scroll), so the drop-down grows to fit it and scrolls when it's taller than the screen.
1.2.14: the Lots box: hover an item for +Lot / +Pass - always lot or always pass it, saved in Happy Loot's lists (this
        character's profile; a "My list" profile is made if none is loaded) and Happy Loot switched on; items on a list
        show their name green (lot) or red (pass).
1.2.13: the drop-down grows or shrinks to the open page (SideKick, Trove pages, the RoE list ...), up to the bottom
        of the screen, so nothing's cut off; a page taller than the screen scrolls, with a scrollbar you can see.
1.2.12: linkshell messages of the day ("[1]< Fun: Luckytassy >" and the message under it) in LS1 / LS2 colours
        and in the LS / LS2 tabs, not white.
1.2.11: Post on the damage meter: the top 6 to party chat as omni did (place, damage, share, accuracy, highest hit,
        name; one line every 1.5 s). /oc damage post [n].
1.2.10: the damage meter came back (its new hate part used the Damage page's own colour helper, which wants a
        different kind of colour - every frame failed, so the meter was rested).
1.2.9: hate on the damage meter: who your target is hitting (read from the monster) and everyone's estimated share of
        its hate (damage, cures, Provoke / Flash and other hate abilities; volatile hate fades). /oc damage hate off.
1.2.8: while the Magic / Abilities / Weapon Skills list is open, what the one under the cursor does (the game's own
        description, with MP / cast / recast or TP / skillchains) in a bar of its own, left of the mob info strip
        (oc_desc.lua; /oc desc off).
1.2.7: RoE has its own heading: RoE > Automatic (zone kills, drops and now zone bosses - each zone's Subjugation NM -
        on by themselves) and RoE > All objectives (all 1,075 by the menu's sections; tick to keep one on for good,
        Put on / Take off now, find, only ticked / on).
1.2.6: the Adeptus box goes away once every trial is done (Adeptus's count); it comes back with the next set.
1.2.5: Records of Eminence on by themselves (oc_roe.lua, Dailies > Records of Eminence): in a zone with a kill
        objective (Conflict: ...) it's turned on; an item that counts for a Spoils objective dropping into the pool turns
        that on first. Only ever takes off ones it put on, and only for room. Data from LandSandBoat (oc_roe_data.lua, GPL).
1.2.4: the chat leaves out gil from kills ("Obtained 87 gil.") and Records of Eminence progress ("Records of
        Eminence: ..." + "Progress: 42/200."); finishing an objective still shows. Settings > Chat to turn back on.
1.2.3: Adeptus trials: only Adeptus's own count finishes a trial (counted kills said done; the server had two short).
        Counted kills show ~ and, at the total, a ? ("probably done - talk to Adeptus"). Kills by trusts and the
        alliance no longer counted. Server lines about trials kept in adeptus_lines.txt to learn its progress message.
1.2.2: the game's Target window (and the spell box beside it) moved to just above the party list; in its old place
        above Gear & Bags a damage meter: everyone's damage this fight with a bar each, total and per second,
        a Reset button, hover for the breakdown (/oc damage meter on|off; Move & Lock 'Damage').
1.2.1: made sturdier. Every part (bar, chat, compass, party, pages, boxes) runs on its own: a mistake in one is kept
        for /oc report and said once, the rest carries on, and a part failing over and over is rested for 10 s (VanaCore
        unloads an addon after 5 s of errors in a row). Startup check: Omni Core in boot.txt (/oc boot adds it), every
        VanaCore piece it uses there. Settings backups once a day - every character's Omni Core settings, its saved files,
        the bundled addons' settings - the last 7 kept (/oc backup, /oc backups, /oc restore [date]). /oc report.
        Settings are only saved once a character is in (it tried 93 times at the character select). Merits and LP on the
        XP bar off limit mode too, and about how long to the next level / merit. The map square you're in ("F-7") under
        the compass ring (/oc grid). A /checked monster's level in its check colour on the target bar. One set of files
        for both versions (private.txt beside the author's own copy turns on the Ventures auto-ask);
        /oc update checks each download's size and SHA-1 before using it, puts everything back if one can't go in, and
        says what's new after it reloads.
1.2.0 (public): the GitHub version. Updates in game (/oc update: oc_update.lua, manifest.json). omni's files come
        with it (its omni folder). The Ventures page's automatic !ventures asking is not in the public version.
1.1.16: [tag] lines coloured whatever mode they come in (Ashita addons' print arrives as talk, which skipped them).
1.1.15: checker's arrow read as VanaCore really gives it (C2 81 C2 A8), so its colours show.
1.1.14: [tag] lines that come in a battle mode (checker) coloured too - the 1.1.12 / 1.1.10 colours never reached them.
1.1.13: the action menu (Switch Target, Magic...) 16 px higher, clear of the chat's top line (cfg.menu_lift).
1.1.12: checker's lines coloured by how tough the monster is: too weak plain white, easy prey blue, decent challenge
        teal, even match green, tough yellow, very tough orange, incredibly tough red; Low green / High red.
1.1.11: Adeptus trials also a page under Dailies (shows even before any trial is read; + / -, box on / off).
1.1.10: each [tag] in the chat (an addon's name: [yunagearopt], [Omni Core], [Happy Translate]...) in its own colour.
1.1.9: Adeptus trials box (oc_adeptus.lua): your trials from Adeptus's reminder, what's left, kills by you or
        your party in the trial's zone counted till the next reminder; Move & Lock; /oc adeptus.
1.1.8: rounded corners use ImGui 1.92's corner flags (the old 1-15 values set off an ImGui check).
1.1.7: recast timers go under the game's own boxes at the top left (battlefield HP / MP / TP and time), which can't
        be moved; unless you've placed them yourself (Move & Lock).
1.1.6: the docked Target window tidied (target.label 0, name centred, padding 5 / 3, spacing 2, no bar outline,
        red lock glow); given back on unload.
1.1.5: Portrait party cards: each number in front of (left of) its bar; TP first, MP second on the lower line.
1.1.4: Lots panel narrower (196) and laid out from the right so nothing overlaps: tick / cross buttons, the time,
        crown + highest lot (whose on hover), the item name in what's left.
1.1.3: Portrait party cards: HP, MP and TP numbers inside their own bars (bars taller); the name on the top line,
        the lot at its right end.
1.1.2: the Lots panel tighter (rows 16, width 236, smaller text and buttons; your lot as the number or "pass").
1.1.1: the game's own party window (your HP / MP / TP box) hidden again every 2 s - a zone brought it back over the
        recast timers.
1.1.0 (19 Nov 2026): Omni Core's own code, MIT licensed (LICENSE; THIRD_PARTY_NOTICES.md for the parts that
        are other people's). Rewritten as our own: target debuffs (no HXUI / xitools code), Happy Talks (no chatmon code;
        its Classic clips left out), Training regime (own plural handling, no trainmon rules), Dynamis (own data table),
        Pouches and Nyzul (headers: the code was already ours). Data moved to our own files: oc_sparks_shop.lua,
        oc_venture_bosses.lua, oc_venture_mobs.lua; venture zone names from VanaCore's zone list. The old
        sparks_map.lua / venture_*.lua are no longer used.
1.0.0 (19 Nov 2026): Omni Core UI - the first version (saved as OmniCore_UI_v1.0.0_2026-11-19.zip). Everything of
        omni is in it (tabs and sub-tabs), the bar, strip, target bar, party list, chat, Gear & Bags, recast timers,
        treasure pool, Move & Lock for every box.
0.19.42: omni's saved settings files load with the Ashita layer's globals (loadfile / dofile / loadstring set to them:
        "attempt to call global 'T'" reset SideKick's settings); a daily copy of each character's omni settings files
        (config\\addons\\omni\\<char>\\backup_<date>).
0.19.41: chat: quest / trial progress coloured ("Adept Trial [WHM] 3/10 (Lich in Toraimarai Canal)": quest gold, job
        blue, count green - cyan when done - target and place violet).
0.19.40: Move & Lock has every box: Buffs & target (the strip), Recast timers and Lots joined the bar, chat, Gear &
        Bags, party list and compass. Unlocked: an outline and a grip at the top right to drag by (L.mover); the place is
        saved; the timers show an empty box while unlocked. /oc lock | unlock do them all. Two rows of chips.
0.19.39: the Lots panel compact (one short row an item, small Lot / Pass) and see-through (0.4) until the mouse is
        over it, when it fades in (cfg.lots_idle_alpha).
0.19.38: Lots: an item no longer listed twice (the chat's long name "artisan seal: feet" matched to the pool's
        "Artisan Seal: Ft." by the item's log name; chat-only entries only when the pool can't be read).
0.19.37: target bar's icon row lifted clear of the box's bottom (bar 18 high, 2 px gap, box 43).
0.19.36: item names (Lots panel, Happy Loot) from the game's own data first: CatsEyeXI's own items had the old names
        of their ids (Artisan Seal: Hn. showed as MMM Robe, Twilight Gold as Black Fluid).
0.19.35: the spell box (MP Cost / Next: spellinfo.move / x / y) beside the game's Target window, the two side by
        side above Gear & Bags (cfg.spell_dock; given back on unload).
0.19.34: target bar: the red HP bar fills the whole section (name, %, TH, distance inside it), its buffs / debuffs
        in a row under it.
0.19.33: Omni Core's own treasure pool panel: each item, time left, the highest lotter (crown), your lot, and Lot /
        Pass buttons on the item (0x041 / 0x042).
0.19.32: Lots: each pool item named and everyone's lot read from the game's own pool (inventory GetTreasurePoolItem,
        party GetMemberTreasureLot through the Ashita layer) - items and lots from before a reload too.
0.19.31: target bar: one red HP bar (dark red lost, bright red left); its icons smaller (15); buff icons cut 3.5 px
        each side and rounder, so the game's dark frame is gone.
0.19.30: lots read from the treasure pool's packets (0x0D2 / 0x0D3: every lot and pass, with names) as well as the
        chat; a Lots panel under the game's treasure pool window: each item, everyone's lot highest first (crown), passes.
0.19.29: Neon party cards: the HP number after the HP label's real width (they overlapped in an alliance).
0.19.28: a member's lot shown where the TP number is (LOT label; gold when highest, P passed; TP stays as its bar,
        crystal's a little thicker) in the layouts that have a TP number; the corner badge in the others.
0.19.27: lots on the party list (oc_lots.lua, from the treasure pool's chat lines): a badge on each member's card -
        their best lot (gold when highest), P for passed; hover for every item. cfg.party_lots.
0.19.26: buff tooltips say what the effect does (U.effect_text: a list by name, else the game's own description);
        right-click one of your buffs to cancel it (0x0F1; not for ones the game won't let go).
0.19.25: target debuffs kept over a reload (tdebuff.txt): the ones put on before it showed in HXUI's list, not ours.
0.19.24: the target bar shows what's on the target (oc_tdebuff.lua, from omni_status / HXUI's debuffhandler):
        a monster's debuffs from the battle packets with estimated time left (hover; a flashing edge in the last 10 s),
        a party member's buffs, yours. cfg.target_debuffs.
0.19.23: buff icons (the bar's row and the party list's) without the game's black frame: edge cut, corners rounded.
0.19.22: chat: the same line within 2 s shown once (NPC lines came 3 times); more colours: NPC "Name : text" lines,
        the zone header, addons' [name] messages, Summit notices, effects, linkshell points; more warnings red.
0.19.21: game menus and lists (Job Change, Main / Support Job, item lists, window titles) in True Font Segoe UI
        Semibold with the game windows' look (window_look).
0.19.20: the game's own log hidden again every 2 s (an NPC's talk brought it back over the bottom of the chat
        windows); lines put back by Happy Translate that are already showing not added twice; the timestamp addon's
        [hh:mm:ss] taken off.
0.19.19: omni's saved settings load again ("module 'common' not found" -> settings reverted to defaults): the
        ordinary require finds common / settings / sugar... through the Ashita layer's (package.preload).
0.19.18: omni's files' messages (Happy Translate's "[Happy Translate] you: ...") go to the chat as plain lines, as in
        omni, not as "[Omni Core]" notes.
0.19.17: Happy Translate's translated lines shown in Omni Core's chat (lines written from inside Omni Core never came
        back through text_in): vana.chat.write wrapped; the untranslated line it replaces is taken out (oc_chat).
0.19.16: widget pages get every ImGui colour from the theme (tabs, table rows, sliders, plots...: unset they showed
        the base style's red - Automaton); Trove recoloured from Omni Core's theme (sync_theme in oc_trove).
0.19.15: the bar's Vana'diel day and time read from the game's own clock (as the Abyssea page does); the Earth-time
        sum was 2 days off on CatsEyeXI (Iceday on the bar, Lightsday in Abyssea). Moon unchanged.
0.19.14: a more colourful chat log (oc_chat C.decorate): speakers' names brighter with [1]< > dimmed, NPC names
        orange with their words cream, titles (name blue, title violet), warnings red, Search result teal, level ups green,
        numbers gold, items obtained gold (key items cyan), your name yellow. Settings switch chat_colours.
0.19.13: the drop-down panel taller (780, was 600) so Character > Profile fits without scrolling.
0.19.12: Trove "table overflow" fixed: the typing line read the chat with function types written out in ffi.cast, a
        new LuaJIT type each call (3 a frame), so the type table filled within minutes and every later ffi type failed.
        Now made once (oc_chat, and the texture Release / icon calls in oc_buffs, oc_gear, oc_party). Trove's pages log
        a failed load with where it happened, with a Try again button.
0.19.11: Happy Translate loads when Omni Core starts (omni is no longer loaded, so nothing translated until its page
        was opened); it stops its helper on unload again. boot.txt: the minimap plugin's load line back.
0.19.10: Omni Core's Happy Translate no longer stops the translate helper when Omni Core reloads (omni's own copy uses
        the same helper - each reload left omni's translator sending lines untranslated for up to 25 minutes).
0.19.9: pictures back: the SCH bar's buttons (status pictures via Omni Core's loader standing in for omni_status), Quests
        (Trove's image loader handed in, as omni does; Omni Core's copy of omni_quests gives every area a picture - nation
        crests, city cards), and the Dynamis bar shows the place's card.
0.19.8: the game's own buff icons (top left) hidden - they're on the bar; no dark box behind the bar's buffs; a buff
        with no picture gets a lettered badge (and its id in VanaCore's log), not a black square.
0.19.7: chat: Happy Translate's translations (" >> ...") in pink again, as omni shows them.
0.19.6: Omni Core's folder path fixed for its copies of omni's files (addon.path has no backslash at its end here).
0.19.5: Tools > Happy Healer is now called SideKick UI - everywhere: Omni Core runs its own copies of omni_healer_ui.lua
        and omni_sidekick.lua with the name changed (omni's own files untouched; Omni Core's folder is searched first).
0.19.4: party numbers bigger and further apart in all nine designs (HP and MP the same size, TP bold; at least 12 px).
0.19.3: party list shorter in an alliance (yours 0.84, the others 0.62, 5 px between parties) so it clears the minimap.
0.19.2: Trove's screens (Profile, Magic, Sea, Codex...) draw inside the panel, not as pop-out windows.
0.19.1: the casting bar hidden as the element 'castbar' and the alliance lists as their element only - hiding windows by
        name left empty grey boxes.
0.19.0: omni's Trove screens through omni's trove_host.lua (oc_trove.lua): Dailies, Codex, Sea (Lumoria), Character >
        Profile / Magic, Currency > Points, Ventures > VNM Armor. Headings and sub-tabs now as omni's.
0.18.4: Earth time at the left beside the moon.
0.18.5: the game's Network box off again (hiding it by name left a grey box over the bar); the bar's %, S and R are
        worked out by Omni Core from the packets going by (bytes a second; % = steadiness of the server's updates).
0.18.3: the top-left timers show ability and spell recasts (as the recast addon does), not buffs.
0.18.2: chat: auto-translate phrases in others' lines spelled out (they showed as "?!").
0.18.1: buff timers at the top left under the bar (cfg.timers_side = 'right' puts them back on the right).
0.18.0: the rest of omni's pages from omni's own files on VanaCore's own Ashita layer (read from VanaCore.Core.dll, run
        in its own globals): Abyssea (Procs, Weapons, Empyrean, Chests, Augments, Atma, NM Pops), Sea > AV, Gear >
        Automaton / Blue Magic, Character > Craftbook, Tools > Happy Healer / Happy Translate, Options > SCH Bar / Spell
        lines. Each loads the first time its page opens.
0.17.2: buff timers in the top right corner (oc_bufftimes.lua): icon, name, h:mm:ss, soonest first, amber under a
        minute, red under 10 s, a drain bar each; /oc timers.
0.17.1: Quests (Quests heading: Journey / Quests / Missions) from omni's omni_quests.lua via oc_ashim (oc_omni.lua).
0.17.0: oc_ashim.lua - an Ashita stand-in so omni's own files run in Omni Core unchanged (copied in, never edited).
        First: Happy Pops (HNMs > Happy Pops, omni_pops.lua), sharing omni's ToD files and post locks; /oc pops.
0.16.7: Ultimates (Gear > Ultimates, oc_ultimates.lua from omni_ultimates): every ultimate weapon / WS quest with a %.
0.16.6: the panel drops down in the middle, under the bar's middle line and the row below it.
0.16.5: the middle line as omni's: job | XP n/n, XP/hr, chain (bar under) | HP | MP | TP (each with its bar under) |
        gil | drop-down FOLLOW SNK INV, one framed line, centred.
0.16.4: the bar's middle is omni's bar: one framed block, centred - job box, then Dynamis / Nyzul / training or the
        XP counter, then the drop-down, FOLLOW, SNK / INV; the buffs + target row under it at the same width. Day, time,
        weather and moon stay at the left edge; bag, gil, clock, FPS and the gear at the right edge.
0.16.3: mobdb's facts (Lv, job, NM, aggro, links, weak / resists, immune, respawn) and the ID under the new target bar,
        as omni has it (the strip under the game's Target window only when that row is off). Hover: drops, spells, full id.
0.16.2: the EXP bar like omni's: XP n/n at the left, EXP/hr (and chain) at the right, a thin bar under with a diamond.
0.16.1: the bar's right-hand group (bag, gil, time, FPS, the buttons) sits right after the EXP bar, not at the far edge.
0.16.0: the bar laid out like omni's (Omni Core's look): job box (picture, main / sub job and level) after OMNI; EXP
        with EXP/hr in the middle; at the right the drop-down (chevron) for the panel, FOLLOW and Sneak / Invisible; and
        a row under the middle (oc_strip.lua): your buffs with their times, and the target bar (name, HP, TH, distance).
0.15.4: every party design shows HP and MP as numbers (bold, edged; HP red when low); party text never under 11 px.
0.15.3: the alliance's other two parties drawn above yours in the same design (smaller), the game's alliance lists hidden;
        rows closer together, your party a touch smaller in an alliance (party_k_alliance 0.88, party_k_others 0.72).
0.15.2: Ventures (oc_ventures.lua from omni_ventures + the ventures addon's data files): EXP areas from 0x1A3, HELM and
        fishing from catseyexi.com/api/ventures (vana.http), the server's !ventures report.
0.15.1: Damage (oc_damage.lua from omni_damage, Combat > Damage): everyone's damage, breakdown per person; /oc damage reset.
0.15.0: the Tools panel laid out like omni's: drops down under the bar, headings in two rows (Sea, Sky, HNMs, Ventures...
        / Currency, Items, Combat, Tools, Options), each heading's pages as sub-tabs. Sky's three pages are sub-tabs.
0.14.6: Venture Battles page (oc_vbattle.lua from omni_vbattle): bosses, pops, fights, drops, Populox upgrades.
0.14.5: JA Chat (oc_jachat.lua from omni_jachat): a party line per job ability, sent as a chat packet; omni's lines
        copied once to jachat.txt; /oc jachat.
0.14.4: Sky page (oc_sky.lua from omni_sky): Sky gods pop items + drops, Sky 2.0 and Pops from the server's !pops
        (kept out of chat when Omni Core asked). Tools can now keep a chat line out of chat (and get the raw line).
0.14.3: Happy Talks (oc_talks.lua from omni_talks; chatmon's events): spoken alerts with omni's voice packs.
0.14.2: Multisend page (oc_multisend.lua from omni_multisend): Follow Me, sim-cast / copy everything, quick buttons.
0.14.1: Sparks shop (oc_sparks.lua from omni_sparks + sparks_map.lua from the Sparks addon): search, buy n / max,
        Acheron Shield buy + sell loop. Tools can now keep an incoming packet from the game (the shop menu).
0.14.0: Jailers page (oc_jailers.lua from omni_jailers: the Sea pop chain, held pop items from every bag); Training
        regime on the bar (oc_training.lua from omni_training, trainmon's lines and names, MIT notice kept), /oc training.
0.13.9: the game's Casting Time bar (casttime) hidden; /oc castbar brings it back.
0.13.8: the bar steps aside (starts right of them) while the game's Status / main menu windows are up at the top left.
0.13.7: Pouches ported (oc_pouches.lua from omni_pouches, BSD notice kept): open-all per item, delay, /oc pouches.
0.13.6: Sell It ported (oc_sell.lua from omni_sell): sell list (sell_list.txt), /sellit one at a time, bag search.
0.13.5: Dynamis time + granules on the bar (oc_dynamis.lua from omni_dynamis); Mob info strip under the game's
        Target window (oc_mobinfo.lua from omni_mobinfo: mobdb's data files, + TH level) - Tools.overlays, /oc mobinfo.
0.13.4: Sneak / Invisible buttons (oc_stealth.lua from omni_stealth) and Nyzul Isle floor / objective / time
        (oc_nyzul.lua from omni_nyzul) on the main bar's left, after the moon (tools' t.bar, B.extras).
0.13.3: Happy Loot ported (oc_loot.lua from omni_loot; ImGui widget page in the theme): profiles, lot / pass
        lists, Find, the treasure pool, seen drops per zone, /oc loot. OFF by default per character; omni's profiles
        and seen drops copied in once. Tools can now draw with ImGui's own widgets (W.widget_page).
0.13.2: Roll Tracker ported (oc_rolls.lua from omni_rolls): /random pop order, Next / Post / Lock / New, /rolls
        commands, saved to rollorder.txt (omni's list taken over once), Corsair rolls said in /p with lucky / unlucky.
        Party lines go out 1.5 s apart (Tools.party).
0.13.1: Treasure Hunter ported (oc_th.lua + oc_action.lua from omni_th / omni_action): TH per monster from the
        party's 0x028 (603 / 608), party announce (on / only mine / off), defeated history (0x029), chat back-up.
0.13.0: ALL-IN-ONE starts: the Tools window (oc_tools.lua; a toolbox button on the bar beside the gear, /oc tools),
        omni's features ported in one by one as its pages. First: Currencies (oc_currency.lua from omni_currency: the
        0x113 balances, asked with 0x10F, grouped in two columns, refresh, show zeros).
0.12.11: every party layout has a TP bar you can see when empty (TP bars edged): crystal gets one under MP, royal
        gets full-width MP and TP rows; FF7 / neon / portrait / minimal TP bars edged; ATB, 16-bit, sci-fi keep their cells.
0.12.10: sci-fi layout: an MP line and a TP bar of three slanted cells (1000 each) with the TP number.
0.12.9: 16-bit layout: an MP bar under the HP bar (its three TP boxes fill as TP builds, 1000 a box).
0.12.8: the chat, battle log and Gear & Bags lifted 10 px off the screen's bottom edge (they were cut off).
0.12.7: the settings card in three columns (it was taller than the screen), its height fitted to what it holds.
0.12.6: minimal layout 15% shorter (190).
0.12.5: minimal layout bolder: bigger semibold names and HP with a dark outline, thicker HP bar, MP + TP bars,
        a dark edge under the bars.
0.12.4: 16-bit layout shorter (196), a thin HP bar, TP as three blocks of 1000 that fill up; buff icons bigger (one
        row: up to 20 px, at least 15).
0.12.3: party layouts shorter (ATB 222 wide with smaller ATB segments; FF7, crystal, neon, 16-bit, sci-fi, royal trimmed).
0.12.2: buff (and job) icons that fail to load are tried again every few seconds, the device / resource manager
        asked for each time (after a zone they showed as numbers).
0.12.1: map 20% smaller (scale 0.68) on the RIGHT just above half way (minimap.ini x 1731, y 456); ring 160 at
        (1828, 470); the action menu back at the chat's left edge (map_dock off).
0.12.0: the party list takes the theme's LAYOUT, not only its colours (the nine designs: FF7 window, ATB strips, crystal
        glass, neon boxes, portrait cards, minimal lines, 16-bit box, sci-fi segments, royal gold). Animated bars: values
        glide, damage leaves a fading ghost, a light sweeps along, TP glows from 1000, low HP pulses, new members slide in.
        Every game menu's buttons (Status, Job Levels...) and the main menu's in the theme's flat chips + True Font.
0.11.6: Omni Core no longer writes party.hide / party.background: the author's own HUD > Party List > Hide does it (it
        worked; Omni Core's write didn't, and its put-back on unload would have shown the list again).
0.11.5: the game's party list frame off too (party.background 0) - its edge still showed under the cards.
0.11.4: the game's party list also hidden by its windows' names (partywin, prty1).
0.11.3: the Target window placed just above the Gear & Bags panel (gameui move target_window: x its middle, y its top,
        %) - off the party cards; target_dock, /oc target. Given back on unload.
0.11.2: /oc party info (who hides party_list, party.hide, the game's windows that are up).
0.11.1: the game's party list hidden for sure: VanaCore's gameui hide of party_list (vanacore.json) as well as
        party.hide, which left it showing.
0.11.0: nine colour themes, one per party-bar style (FF7 classic, Remake ATB, Omni Core crystal, Neon, Portrait
        cards, Minimal lines, 16-bit, Sci-fi segments, Royal gold): every panel, pop-out, pop-up, the party bars and the
        game windows' glass / action buttons take its colours. Theme row in the settings card; /oc theme <name|next>.
0.10.9: MOVE & LOCK in the settings card: a chip per movable piece (top bar, chat, Gear & Bags, party list, compass)
        - click to lock / unlock; Lock all / Unlock all; /oc lock, /oc unlock do them all.
0.10.8: ring smaller (200) and centred on the round map (131, 815); map and ring 75 px lower (minimap.ini y 798), just
        above the battle log; the action menu opens right of the ring.
0.10.7: the ring moved up onto the map and right (115, 740), bigger (228) so it sits over the round map's edge; the
        map 24 px right (minimap.ini x 10) so nothing is cut off at the screen's edge.
0.10.6: the buff icons' right edge line no longer cut off.
0.10.5: the map round (minimap theme circle-minimal) with Omni Core's compass ring around it again: centred on the
        map (compass_x 91, compass_y 828, size 196), its own party / monster dots off (the map shows them).
0.10.4: the minimap plugin's map back, in the bottom-left corner above the battle log (its minimap.ini: x -14,
        y 723, scale 0.85 - placed for the chat's default spot at 1080p); the action menu opens to its right (map_dock).
0.10.3: party cards shorter (212); FFXI's job icons in the emblems (read from HXUI's assets\jobs\FFXI on this PC; the
        role icon if one can't be read); buffs in up to two rows a member (10 a row).
0.10.2: party cards smaller and neater (250 x 40): name + HP/MP/TP numbers on one line, HP bar, MP and TP bars
        side by side under it, a smaller emblem.
0.10.1: buffs edged green, debuffs red.
0.10.0: Omni Core's own party list (oc_party.lua, style 5 "portrait cards" from the designs canvas): a round emblem
        (role icon + job), name and job/level, bars for HP, MP and TP only; you in gold, your target edged cyan;
        bottom-right, drag by its top strip. The game's party list hidden (party.hide). Buffs sit beside the cards.
        /oc party.
0.9.10: party buffs inline: one line per member, centred on the member's block (name to the next name), icons no
        taller than about 60% of it.
0.9.9: buffs and debuffs to the LEFT of each member's row on the game's party list (oc_buffs.lua): yours from the
       game, the others' from the party-buff packet; the game's own icons, debuffs edged red, names on hover. /oc buffs.
0.9.8: Vana'diel day + time, weather and moon at the LEFT of the bar (after OMNI); the job off for now.
0.9.7: weather (its element's icon and colour; two for double weather) and the moon (lit disc, %, phase on hover)
       in the top bar beside the Vana'diel time and day; the game's clock line hidden (clock.hide; clock_line off).
0.9.6: Gear & Bags docked beside the chat at the chat windows' height (gear_dock; cells and squares sized to fit);
       dragging it undocks it, /oc gear dock docks it again.
0.9.5: Gear & Bags in the chat windows' glass; the chat windows shorter (130: about 6 lines).
0.9.4: drops in gold (found, lots, obtained, the treasure pool); the Gear & Bags panel's old code removed (it overrode
       the new one).
0.9.3: a reload forgets the parts' old code first (package.loaded): the Gear & Bags panel stayed the old one.

Install: VanaCore\addons\vanacore\omnicore\omnicore.lua (+ oc_look.lua, oc_bar.lua, oc_gear.lua, oc_chat.lua, oc_compass.lua, vanacore.json)
In game: /addon load omnicore vanacore   (add it to Vanacore\scripts\boot.txt to load it every time)

Commands:
  /oc                 settings card on/off
  /oc lock | unlock   stop / allow dragging the bar by its OMNI plate
  /oc reset           bar back to the bottom centre, default size
  /oc hide | show     the bar off / on
  /oc full            the bar full width along the top / its own size
  /oc helpbar         the game's help bar hidden / shown
  /oc gear            the Gear & Bags panel on/off
  /oc gil reset       start the gil tracker's session again
  /oc chat            the Omni Core chat on/off (the game's chat comes back while it's off)
  /oc chat reset      the chat back to its first place and size (the bottom-left corner)
  /oc compass         Omni Core's fancy compass on/off (off: the game's compass is back)
  /oc compass edit    drag the fancy compass (again when done)
  /oc clock           the game's clock (and compass) kept above the chat / back where you had them
  /oc typing          the game's typing line inside the chat / back where you had it
  /oc log             open / close Omni Core's full log (it also opens in place of the game's maximized chat)
  /oc log game        the game's maximized chat / Omni Core's full log in its place
  /oc theme <name>    colours: ff7, atb, crystal, neon, portrait, minimal, snes, scifi, royal (or next)
  /oc tools [name]    the Tools window (omni's features ported in): currency, th, rolls
  /oc rolls [new|next|post|lock|title <text>|cor on|off]   the Roll Tracker
  /oc loot on|off | profile <name> | lot | pass              Happy Loot (off by default)
  /oc training [on|off|always|reset]                          training regime kills on the bar
  /oc adeptus [on|off|reset|add <mob>|sub <mob>]              Adeptus trials box
  /oc grid [on|off]                                           the map square (F-7) under the compass
  /oc damage [reset | post [n] | meter on|off | hate on|off]  the damage meter above Gear & Bags
  /oc roe [on | off | zones on|off | drops on|off]            Records of Eminence put on by themselves
  /oc desc [on | off]                                         what a spell / ability does, while its menu is open
  /oc report                                                  version, errors, what's loaded (report.txt)
  /oc backup | backups | restore [date]                       settings backups (one a day, 7 kept)
  /oc boot                                                    add Omni Core to boot.txt
  /oc update [check | on | off | repo <owner/name>]            update from GitHub in game
  /oc jachat on|off|last|typed|packet                         a party line for each job ability
  /oc pouches [<item>|stop]                                   open a stack of pouches
  /oc castbar         the game's Casting Time bar hidden / back
  /oc timers          ability and spell recast timers in the top left corner
  /oc strip           the row under the bar: your buffs (times) and the target bar
  /oc mobinfo         the mob info strip under the target window (mobdb's facts, TH)
  /oc target          the Target window above Gear & Bags / where you had it
  /oc party           Omni Core's party list / the game's   (/oc party reset: back to its corner)
  /oc buffs           buffs and debuffs beside the party list / off
  /oc gear dock       Gear & Bags back beside the chat
  /oc net             Network numbers in the bar / the game's box
  /oc fps             frame rate in the bar / VanaCore's counter
  /oc swap            battle log left of the chat / right of it
  /oc windows         the game's windows in Omni Core glass / as you had them
  /oc compact         compact battle lines / the game's words
  /oc menus down <n>  the Items list n px under the top bar (6)
  /oc menu            the action menu above the chat in Omni Core's look / the game's
  /oc typing own      Omni Core draws the typing line itself / the game's line
  /oc typing color X  what you type: white, channel or #RRGGBB
  /oc typing clear    the typing bar see-through / the game's own look
  /oc typing look x   the typing bar's look: game, chat or clear
  /oc typing tab      the Say / Party / Linkshell tab over the typing bar shown / hidden
--]]

addon.name    = 'omnicore'
addon.author  = 'Happyfists'
addon.version = '1.3.33'
addon.desc    = 'Omni Core: a full HUD for CatsEyeXI, starting with the main bar.'

local imgui = vana.imgui
-- (a reload must take up the parts' new code too: their copies from the last load forgotten first)
for _, m in ipairs({ 'oc_look', 'oc_bar', 'oc_gear', 'oc_chat', 'oc_compass', 'oc_combat', 'oc_buffs', 'oc_party', 'oc_tools', 'oc_currency', 'oc_action', 'oc_th', 'oc_rolls', 'oc_loot', 'oc_stealth', 'oc_nyzul', 'oc_dynamis', 'oc_mobinfo', 'oc_sell', 'oc_pouches', 'oc_jailers', 'oc_training', 'oc_sparks', 'oc_multisend', 'oc_talks', 'oc_sky', 'oc_jachat', 'oc_vbattle', 'oc_damage', 'oc_ventures', 'oc_strip', 'oc_ultimates', 'oc_ashim', 'oc_pops', 'oc_omni', 'oc_bufftimes', 'oc_trove', 'oc_tdebuff', 'oc_lots', 'oc_adeptus', 'oc_health', 'oc_grid', 'oc_update', 'oc_roe', 'oc_roe_data', 'oc_desc', 'oc_dyna', 'oc_dyna_data', 'oc_trustjobs', 'oc_trust_data', 'oc_trusts', 'oc_marceo', 'oc_marceo_data' }) do package.loaded[m] = nil end
local H = require('oc_health') -- 1.2.1: errors kept per part, the startup check, backups, /oc report
local Upd = require('oc_update') -- in-game updates from GitHub (/oc update)
local L = require('oc_look')
local B = require('oc_bar')
local G = require('oc_gear')
local U = require('oc_buffs')
local Y = require('oc_party')
local Tools = require('oc_tools')
Tools.add(require('oc_currency'))
Tools.add(require('oc_th'))
do local R = require('oc_rolls') R.attach(Tools) Tools.add(R) end
do local Lt = require('oc_loot') Lt.attach(Tools) Tools.add(Lt) end
Tools.add(require('oc_stealth'))
Tools.add(require('oc_nyzul'))
Tools.add(require('oc_dynamis'))
do local Tr = require('oc_trusts') Tr.attach(Tools) Tools.add(Tr) end -- 1.3.25: Tools > Trusts
do local Se = require('oc_sell') Se.attach(Tools) Tools.add(Se)
    local Sp = require('oc_sparks') Sp.attach(Tools, Se) Tools.add(Sp) end
do local Po = require('oc_pouches') Po.attach(Tools) Tools.add(Po) end
Tools.add(require('oc_jailers'))
local MS = require('oc_multisend')
Tools.add(MS)
Tools.add(require('oc_talks'))
Tools.add(require('oc_sky'))
Tools.add(require('oc_vbattle'))
local Dmg = require('oc_damage')
Tools.add(Dmg)
Tools.add(require('oc_ventures'))
Tools.add(require('oc_ultimates'))
do local Po2 = require('oc_pops') Po2.attach(Tools) Tools.add(Po2) end
for _, t in ipairs(require('oc_omni').tools(Tools)) do Tools.add(t) end
for _, t in ipairs(require('oc_trove').tools(Tools)) do Tools.add(t) end
-- Options > General: Omni Core's own settings (omni's General page's place)
Tools.add({ id = 'general', name = 'General', icon = 'gear', widgets = function ()
    local imgui = vana.imgui
    imgui.TextColored({ 0.62, 0.66, 0.80, 1 }, "Omni Core's settings: themes, bar, chat, party list, what's locked, what's shown.")
    if imgui.Button('Open the settings##ocgen') and Tools.open_settings then Tools.open_settings() end
    imgui.SameLine(0, 8)
    imgui.TextColored({ 0.62, 0.66, 0.80, 1 }, '(also: click OMNI on the bar, or /oc)')
end })
do local Jc = require('oc_jachat') Jc.attach(Tools) Tools.add(Jc) end
do local Tr = require('oc_training') Tr.attach(Tools) Tools.add(Tr) end
local Mi = require('oc_mobinfo')
Mi.attach_th(require('oc_th'))
Tools.add(Mi)
B.extras = Tools.bar
-- omni's layout on the bar: Sneak / Invisible and FOLLOW at the right, the drop-down for the panel; the row under it
B.extras_right = Tools.bar_right
B.follow = { on = function () return MS.following() end, toggle = function () MS.toggle_follow() end }
B.tools_open = function () return Tools.open end
Tools.add({ id = 'xpchain', name = 'EXP chain', hidden = true, on_text = function (mode, msg) B.chain_text(msg) end })
local Strip = require('oc_strip')
local Lots = require('oc_lots')
Tools.add(Lots)
local Adeptus = require('oc_adeptus')
Adeptus.attach(Tools)
Tools.add(Adeptus)
local Roe = require('oc_roe')
Tools.add(Roe)
Tools.add(Roe.list_tool)
Tools.add(require('oc_desc'))
Tools.add(require('oc_dyna'))
Tools.add(require('oc_trustjobs')) -- 1.3.5: trusts' jobs in the game's Trust list
-- 1.2.25: Marceo's guttable fish (Items > Marceo Fish) - the author's own copy only
do local okA, A = pcall(require, 'oc_ashim') if okA and A.private and A.private() then Tools.add(require('oc_marceo')) end end
local Grid = require('oc_grid')
Grid.note = function (t) Tools.note(t) end
Tools.add(Grid)
require('oc_party').lots = Lots
local TDb = require('oc_tdebuff')
Tools.add(TDb)
Strip.attach(U, require('oc_th'), Mi, TDb)
local Bt = require('oc_bufftimes')
Bt.attach(Strip, U)
local Ch = require('oc_chat')
local K = require('oc_compass')
local P, F, S, u32 = L.P, L.F, L.S, L.u32

-------------------------------------------------------------------------------
-- Settings (per character)
-------------------------------------------------------------------------------

local DEFAULTS = {
    shown = true,
    bar_x = -1, bar_y = -1,  -- -1: bottom centre
    bar_width = 960,         -- at 1080p; scales with the screen
    size = 100,              -- percent on top of the screen scale
    opacity = 100,
    locked = false,
    clock24 = true,
    show_xp = true, show_net = true, show_fps = true, show_bag = true, show_gil = true, show_vana = true, show_moon = true, show_weather = true, hide_clock_line = true, hide_hpgauge = true, window_bg = true, show_dayname = true, show_earth = true,
    bar_full = true,         -- edge to edge along the top of the screen
    hide_helpbar = true,     -- hide the game's help bar (+ its title box) while Omni Core is loaded
    helpbar_prev = '',       -- the player's own values before Omni Core hid it ('' = not saved; '-' = was unset)
    helptitle_prev = '',
    chat_shown = true, hide_game_chat = true, chat_split = true, chat_time = true, chat_compact = true, chat_colours = true, mobinfo = true, hide_castbar = true, target_dock = true, theme = 'crystal', compass_locked = true, party_list = true, party_solo = true, party_x = -1, party_y = -1, party_locked = false, party_buffs = true, party_buff_size = 20, party_buff_max = 20, party_buff_row = 10, gear_dock = true, full_log = true, full_both = true, combat_left = true, window_look = true, chat_fade = true, chat_hold = 15,
    chat_locked = false, chat_save = false, chat_x = -1, chat_y = -1, chat_w = 640, chat_h = 130, combat_w = 520,
    chat_size = 15, chat_panel = 80, chat_tab = 1,
    chat_style = 'game',     -- 1.3.0: 'game' = the game's own chat in Omni Core's look; 'omni' = Omni Core draws it
    chat_v = 0,              -- layout version (1: the chat moved to the corner once, 0.5)
    fancy_compass = true,    -- Omni Core's compass ring over the minimap (the game's compass hidden)
    compass_x = -1, compass_y = -1, compass_size = 150, compass_left = true, compass_mobs = true, compass_off = true, map_dock = false, compass_range = 50, compass_turn = false, compass_marks = true,
    compass_hide_prev = '',  -- the player's compass.hide before Omni Core hid it ('' = not saved, '-' = unset)
    compass_dock = true,
    menu_dock = true,        -- the action menu above the chat's typing row, frameless (just its buttons)
    input_dock = true,       -- the game's typing line placed inside the Omni Core chat while you type
    input_clear = true,      -- its background and border see-through (VanaCore's input.match off, opacities 0)
    input_own = true,        -- Omni Core draws the typing line itself (the game's is hidden: VanaCore input.hide)
    typing_color = 'white',  -- what you type: 'white', 'channel' (party blue, LS green...) or '#RRGGBB'
    input_look = 'black',    -- 'black' (solid black, white text), 'clear' (Custom, see-through, tinted), 'chat' (VanaCore's chat-window look), 'game' (the game's)
    input_tab = false,       -- its Say / Party / Linkshell tab shown     -- the game's compass + clock kept just above the chat
    dock_prev = '',          -- the player's own compass / clock settings before Omni Core placed them ('' = not saved)
    gear_shown = true, gear_x = -1, gear_y = -1, gear_locked = false, show_giltrack = true,
    lots_x = -1, lots_y = -1, lots_locked = true, timers_x = -1, timers_y = -1, timers_locked = true, strip_x = -1, strip_y = -1, strip_locked = true,
    adeptus_shown = true, adeptus_x = -1, adeptus_y = -1, adeptus_locked = true,
    compass_grid = true,
    dmg_box = true, dmg_x = -1, dmg_y = -1, dmg_locked = true, dmg_rows = 6, dmg_hate = true,
    chat_hide_gil = true, chat_hide_roe = true,
    roe_auto = true, roe_zones = true, roe_drops = true, roe_bosses = true, roe_free = true, roe_quiet = false, roe_pins = '',
    desc_bar = true, desc_x = -1, desc_y = -1, desc_locked = true,
    loot_lw = true,
}
local store = vana.settings.register({ scope = 'character', defaults = DEFAULTS })
local cfg = store.data

local save_pending = false
local function save()
    local okid, id = pcall(vana.game.self)
    if not okid or id == nil then save_pending = true return end -- (no character in yet: saved once one is)
    save_pending = false
    local ok, why = store:save()
    if not ok and why then vana.log('omnicore save: ' .. tostring(why)) end
end

local function say(text)
    pcall(vana.chat.write, '[Omni Core] ' .. text, 106)
end
H.set_say(say)

-- fill in any setting a saved file is missing (a new version's)
local function fill_defaults()
    for k, v in pairs(DEFAULTS) do
        if cfg[k] == nil then cfg[k] = v end
    end
end

-------------------------------------------------------------------------------
-- The game's help bar (the long "Log Window | Press the confirm button..." strip at the top): VanaCore's own
-- client settings helpbar.hide and helptitle.hide, as the HUD Manager sets them. The player's values are kept and
-- put back when Omni Core lets go (switched off, or unloaded).
-------------------------------------------------------------------------------

local HELP_KEYS = { { 'helpbar.hide', 'helpbar_prev' }, { 'helptitle.hide', 'helptitle_prev' } }
local help_hidden = false
local help_prev = {} -- this session's copy of the player's values (a character switch swaps cfg)

local function hide_helpbar()
    if help_hidden then return end
    for _, k in ipairs(HELP_KEYS) do
        if cfg[k[2]] == '' then
            local ok, v = pcall(vana.config.get, 'client', k[1])
            cfg[k[2]] = (ok and v and v ~= '') and v or '-'
        end
        help_prev[k[1]] = help_prev[k[1]] or cfg[k[2]]
        pcall(vana.config.set, 'client', k[1], '1')
    end
    help_hidden = true
    save()
end

local function restore_helpbar()
    if not help_hidden then return end
    for _, k in ipairs(HELP_KEYS) do
        local prev = help_prev[k[1]] or cfg[k[2]]
        help_prev[k[1]] = nil
        if prev ~= '' then
            pcall(vana.config.set, 'client', k[1], prev ~= '-' and prev or nil)
        end
        cfg[k[2]] = ''
    end
    help_hidden = false
    save()
end

local function apply_helpbar()
    if cfg.hide_helpbar then hide_helpbar() else restore_helpbar() end
end

-------------------------------------------------------------------------------
-- The game's compass and clock (the "map" ring and "13:17 (H-7)") placed just above the Omni Core chat, by
-- VanaCore's own client settings (compass.move / compass.x / compass.y: its middle and bottom edge; clock.move /
-- clock.x / clock.y: its left and top edge, in % of the screen). The player's values are kept and put back.
-------------------------------------------------------------------------------

local CLOCK_KEYS = { 'compass.move', 'chat.compass', 'compass.x', 'compass.y', 'clock.move', 'clock.x', 'clock.y', 'clock.align' }
local INPUT_KEYS = { 'input.move', 'input.x', 'input.y', 'input.match', 'input.opacity', 'input.border.opacity', 'input.hidetab',
    'input.color', 'input.border.color', 'input.hide' }
-- the action menu (action.x / action.y: its left and TOP edge) and the lists it opens (menus.x / menus.y: left and
-- BOTTOM edge), in % of the screen; their frames off
local BTN_LOOK = {}
local WINDOW_LOOK = {}
local GAME_CHAT = {}
-- the game's action buttons and windows in the theme's colours (rebuilt when the theme changes)
local function build_looks()
    for k in pairs(BTN_LOOK) do BTN_LOOK[k] = nil end
    for k in pairs(WINDOW_LOOK) do WINDOW_LOOK[k] = nil end
    local T = {
        ['action.buttons'] = '1', ['action.buttons.style'] = 'flat',
        -- (1.3.7, the author: "they still look shitty"): a modern list - the rows melt into the window's glass (no boxes),
        -- the chosen row a solid bar in the theme's accent with white words; the words indented, a little apart
        -- (1.3.9, his pick: "Bold buttons") each option its own dark button with a gap between and a soft edge; the
        -- chosen one filled bright in the theme's accent with dark words
        ['action.buttons.color'] = L.P.glass2, ['action.buttons.selected.color'] = L.mix(L.P.glass2, L.P.accent, 0.5),
        ['action.buttons.text'] = '#FFFFFF', ['action.buttons.selected.text'] = '#FFFFFF',
        ['action.buttons.border'] = L.P.line or L.P.glass2, ['action.buttons.selected.border'] = L.P.accent2 or L.P.accent,
        ['action.buttons.opacity'] = '100', ['action.buttons.border.size'] = '1', ['action.buttons.spacing'] = '2',
        ['action.buttons.padding.x'] = '-2', ['action.buttons.padding.y'] = '-1', ['action.buttons.text.x'] = '6',
        ['action.buttons.text.y'] = '0', ['action.buttons.selected.nudge'] = '0',
        -- its letters: True Font, Segoe UI Semibold
        ['action.font'] = 'sharp', ['action.font.family'] = 'Segoe UI Semibold', ['action.font.size'] = '13', ['action.font.bold'] = '0',
        ['action.font.outline'] = '0',
    }
    for k, v in pairs(T) do BTN_LOOK[k] = v end
    local W_ = {
        ['window.color'] = L.P.glass, ['window.opacity'] = '90', ['window.border.color'] = L.P.accent,
        ['window.border.opacity'] = '45', ['window.border.solid'] = '1', ['window.corners'] = 'round', ['window.corners.size'] = '8',
    }
    -- every menu's buttons (Status, Job Levels...) and the main menu's: the same chips as the action menu, the theme's
    -- colours, a clean True Font
    for _, pre in ipairs({ 'buttons', 'mainmenu.buttons' }) do
        W_[pre .. '.style'] = 'flat'
        -- (1.3.7: the same modern list as the action menu)
        -- (1.3.9: the same bold buttons as the action menu)
        W_[pre .. '.color'] = L.P.glass2
        W_[pre .. '.selected.color'] = L.mix(L.P.glass2, L.P.accent, 0.5)
        W_[pre .. '.text'] = '#FFFFFF'
        W_[pre .. '.selected.text'] = '#FFFFFF'
        W_[pre .. '.border'] = L.P.line or L.P.glass2
        W_[pre .. '.selected.border'] = L.P.accent2 or L.P.accent
        W_[pre .. '.opacity'] = '100'
        W_[pre .. '.border.size'] = '1'
        W_[pre .. '.spacing'] = '2'
        W_[pre .. '.padding.x'] = '-3'
        W_[pre .. '.text.x'] = '6'
        W_[pre .. '.selected.nudge'] = '0'
    end
    W_['mainmenu.buttons'] = '1'
    W_['buttons.font'] = 'sharp'
    W_['buttons.font.family'] = 'Segoe UI Semibold'
    W_['mainmenu.font'] = 'sharp'
    W_['mainmenu.font.family'] = 'Segoe UI Semibold'
    -- 0.19.21: the menus' and lists' own words (Job Change's jobs, Main Job / Support Job...) in the same clean True
    -- Font as the buttons, instead of the game's squashed letters (Beastmaster, Puppetmaster); item lists and window
    -- titles too, so every menu matches
    W_['menu.font'] = 'sharp'
    W_['menu.font.family'] = 'Segoe UI Semibold'
    W_['menu.font.size'] = '13' -- (1.3.20: 15 squashed the long ones - Beastmaster, Puppetmaster, Rune Fencer)
    W_['items.font'] = 'sharp'
    W_['items.font.family'] = 'Segoe UI Semibold'
    W_['titles.font'] = 'sharp'
    W_['titles.font.family'] = 'Segoe UI Semibold'
    for k, v in pairs(W_) do WINDOW_LOOK[k] = v end
    -- 1.3.0 (the author: "rewrite the way the chat boxes work ... look like the new one but work as well as the original";
    -- his choice: the game's own chat, restyled): the game's chat log, Log Window 2 and typing line in Omni Core's
    -- glass, True Font letters with a dark edge, timestamps with seconds, flat tabs, rounded corners
    for k in pairs(GAME_CHAT) do GAME_CHAT[k] = nil end
    local G_ = {
        ['chat.match'] = '0', ['chat.color'] = L.P.glass, ['chat.opacity'] = '72',
        ['chat.border.color'] = L.P.accent, ['chat.border.opacity'] = '40', ['chat.border.solid'] = '1',
        ['chat.font'] = 'sharp', ['chat.font.family'] = 'Bahnschrift', ['chat.font.size'] = '16', ['chat.font.spacing'] = '0.3',
        ['chat.font.outline'] = '1', ['chat.shadow'] = '2', ['chat.shadow.opacity'] = '85',
        ['chat.lineheight'] = '18', ['chat.noindent'] = '1', ['chat.scrollback'] = '5000', ['chat.history'] = '50',
        ['chat.timestamps'] = '1', ['chat.timestamps.style'] = 'square', ['chat.timestamps.seconds'] = '1',
        ['chat.timestamps.color'] = L.mix(L.P.text2 or L.P.text, L.P.glass, 0.25), ['chat.timestamps.system'] = '1',
        ['chattabs.font'] = 'sharp', ['chattabs.font.family'] = 'Bahnschrift', ['chattabs.font.size'] = '12',
        ['chat.tabs.names'] = 'short', ['chat.tabs.background'] = 'flat', ['chat.tabs.width'] = 'fit', ['chat.tabs.gap'] = '2',
        ['chat.tabs.height'] = '15', ['chat.tabs.background.color'] = L.P.glass2,
        ['chat.tabs.background.selected.color'] = L.mix(L.P.glass2, L.P.accent, 0.45), ['chat.tabs.background.opacity'] = '90',
        ['chat.tabs.color'] = L.P.text, ['chat.tabs.selected.color'] = '#FFFFFF',
        ['input.match'] = 'off', ['input.color'] = L.P.glass, ['input.opacity'] = '92', ['input.border.color'] = L.P.accent,
        ['input.border.opacity'] = '0', ['input.border.solid'] = '1', ['input.hide'] = '0', ['input.move'] = '1',
        ['input.font'] = 'sharp', ['input.font.family'] = 'Bahnschrift', ['input.font.size'] = '16',
        ['phrases.font'] = 'sharp', ['phrases.font.family'] = 'Bahnschrift',
        ['chat.hide'] = '0', ['chat2.hide'] = '0', ['chat.compass'] = '1', ['chat.menus'] = '1',
        ['chat.move'] = '1', ['chat2.move'] = '1',
    }
    for k, v in pairs(G_) do GAME_CHAT[k] = v end
end
build_looks()
local function apply_theme()
    L.set_theme(cfg.theme or 'crystal')
    build_looks()
end
local LOOK_KEYS = {}
for k in pairs(WINDOW_LOOK) do LOOK_KEYS[#LOOK_KEYS + 1] = k end
local GCHAT_KEYS = { 'chat.x', 'chat.y', 'chat.width', 'chat2.x', 'chat2.y', 'chat2.width', 'input.x', 'input.y' }
for k in pairs(GAME_CHAT) do GCHAT_KEYS[#GCHAT_KEYS + 1] = k end
local FPS_KEYS = { 'fps.display' }
local NET_KEYS = { 'network.panel' }
local FULL_KEYS = { 'fulllog.hide' }
local CLOCKLINE_KEYS = { 'clock.hide' }
local HPGAUGE_KEYS = { 'hpgauge.hide' }
local WINBG_KEYS = { 'window.color', 'window.opacity', 'window.border.color' }
local SPELL_KEYS = { 'spellinfo.move', 'spellinfo.x', 'spellinfo.y' }
local TLOOK_KEYS = { 'target.label', 'target.name.align', 'target.padding.x', 'target.padding.y', 'target.spacing', 'target.bar.mask', 'target.lock', 'target.lock.color' }
local PARTY_KEYS = {}
local MENU_KEYS = { 'action.move', 'chat.action', 'action.x', 'action.y', 'action.background',
    'menus.move', 'chat.menus', 'menus.x', 'menus.y', 'menus.background' }
for k in pairs(BTN_LOOK) do MENU_KEYS[#MENU_KEYS + 1] = k end
local BTN_KEYS = {}
for k in pairs(BTN_LOOK) do BTN_KEYS[#BTN_KEYS + 1] = k end
local INV_KEYS = { 'inventory.move', 'inventory.x', 'inventory.y' }
local DOCK_KEYS = {}
for _, k in ipairs(INV_KEYS) do DOCK_KEYS[#DOCK_KEYS + 1] = k end
for _, k in ipairs(GCHAT_KEYS) do DOCK_KEYS[#DOCK_KEYS + 1] = k end
for _, k in ipairs(LOOK_KEYS) do DOCK_KEYS[#DOCK_KEYS + 1] = k end
for _, k in ipairs(FPS_KEYS) do DOCK_KEYS[#DOCK_KEYS + 1] = k end
for _, k in ipairs(NET_KEYS) do DOCK_KEYS[#DOCK_KEYS + 1] = k end
for _, k in ipairs(FULL_KEYS) do DOCK_KEYS[#DOCK_KEYS + 1] = k end
for _, k in ipairs(CLOCKLINE_KEYS) do DOCK_KEYS[#DOCK_KEYS + 1] = k end
for _, k in ipairs(PARTY_KEYS) do DOCK_KEYS[#DOCK_KEYS + 1] = k end
for _, k in ipairs(SPELL_KEYS) do DOCK_KEYS[#DOCK_KEYS + 1] = k end
for _, k in ipairs(TLOOK_KEYS) do DOCK_KEYS[#DOCK_KEYS + 1] = k end
for _, k in ipairs(MENU_KEYS) do DOCK_KEYS[#DOCK_KEYS + 1] = k end
for _, k in ipairs(CLOCK_KEYS) do DOCK_KEYS[#DOCK_KEYS + 1] = k end
for _, k in ipairs(INPUT_KEYS) do DOCK_KEYS[#DOCK_KEYS + 1] = k end
local dock = { last = {}, set = {} }
local net_hidden, net_blind, net_since = false, false, nil
local party_hidden = false
local party_rehide_at = 0
local target_at, target_h, target_w = nil, nil, nil
local full_pinned = false -- (/oc log: Omni Core's full log open by itself) -- last: what was written per part; set: parts Omni Core has placed

local function prev_table()
    local t = {}
    for pair in (cfg.dock_prev or ''):gmatch('[^|]+') do
        local k, v = pair:match('^(.-)=(.*)$')
        if k then t[k] = v end
    end
    return t
end

local function dock_save_prev()
    local t = prev_table()
    local parts, added = {}, false
    for _, k in ipairs(DOCK_KEYS) do
        if t[k] == nil then
            local ok, v = pcall(vana.config.get, 'client', k)
            t[k] = (ok and v and v ~= '') and v or '-'
            added = true
        end
        parts[#parts + 1] = k .. '=' .. t[k]
    end
    if added or cfg.dock_prev == '' then
        cfg.dock_prev = table.concat(parts, '|')
        save()
    end
end

-- one part's keys back as the player had them
local function restore_part(part, keys)
    if not dock.set[part] then return end
    local t = prev_table()
    for _, k in ipairs(keys) do
        local v = t[k]
        if v ~= nil then pcall(vana.config.set, 'client', k, v ~= '-' and v or nil) end
    end
    dock.set[part], dock.last[part] = nil, nil
end

local function undock()
    if cfg.dock_prev == '' then dock.set, dock.last = {}, {} return end
    dock.set.clock, dock.set.input, dock.set.menu, dock.set.look, dock.set.fps, dock.set.net, dock.set.full = true, true, true, true, true, true, true
    restore_part('net', NET_KEYS)
    restore_part('full', FULL_KEYS)
    dock.set.clockline = true
    dock.set.hpgauge = true
    dock.set.winbg = true
    restore_part('winbg', WINBG_KEYS)
    restore_part('hpgauge', HPGAUGE_KEYS)
    restore_part('clockline', CLOCKLINE_KEYS)
    dock.set.party = true
    restore_part('party', PARTY_KEYS)
    restore_part('fps', FPS_KEYS)
    restore_part('look', LOOK_KEYS)
    restore_part('menu', MENU_KEYS)
    dock.set.inv = true
    restore_part('inv', INV_KEYS)
    dock.set.gchat = true
    restore_part('gchat', GCHAT_KEYS)
    dock.set.btnlook = true
    restore_part('btnlook', BTN_KEYS)
    dock.set.spellinfo = true
    restore_part('spellinfo', SPELL_KEYS)
    dock.set.targetlook = true
    restore_part('targetlook', TLOOK_KEYS)
    restore_part('clock', CLOCK_KEYS)
    restore_part('input', INPUT_KEYS)
    cfg.dock_prev = ''
    save()
end

local function write_part(part, fixed, want)
    local sig = ''
    for _, v in ipairs(want) do sig = sig .. v[1] .. v[2] end
    if dock.last[part] == sig then return end
    dock_save_prev()
    for k, v in pairs(fixed) do pcall(vana.config.set, 'client', k, v) end
    for _, kv in ipairs(want) do
        if kv[1] ~= 'clear' then pcall(vana.config.set, 'client', kv[1], kv[2]) end
    end
    dock.set[part], dock.last[part] = true, sig
end

-- each frame (after the chat is drawn): the clock (and compass) above the chat, the typing line inside it
local function dock_compass()
    local r = Ch.st.rect
    local sw, sh = vana.ui.screen()
    local ready = r ~= nil and not Ch.st.busy and sw and sw > 0 and sh and sh > 0
    -- the clock and compass: above the LEFT window (the battle log when it's on the left)
    if cfg.compass_dock and cfg.chat_shown then
        local lr = Ch.st.rects and Ch.st.rects.combat
        if cfg.chat_split and cfg.combat_left ~= false and lr then r = lr end
        if ready then
            local cx = r[1] + S(62)
            local clock_top = r[2] - S(22)
            local cbot = clock_top - S(2)
            write_part('clock', { ['compass.move'] = '1', ['chat.compass'] = '0', ['clock.move'] = '1', ['clock.align'] = 'left' }, {
                { 'compass.x', string.format('%.1f', cx / sw * 100) }, { 'compass.y', string.format('%.1f', cbot / sh * 100) },
                { 'clock.x', string.format('%.1f', (r[1] + S(10)) / sw * 100) }, { 'clock.y', string.format('%.1f', clock_top / sh * 100) },
            })
        end
    else
        restore_part('clock', CLOCK_KEYS)
    end
    r = Ch.st.rect
    -- the frame rate is in the bar: VanaCore's own counter off
    if cfg.show_fps then
        write_part('fps', { ['fps.display'] = '0' }, { { 'clear', '1' } })
    else
        restore_part('fps', FPS_KEYS)
    end
    -- the game's Network box: its numbers are in the bar, the box itself taken away (VanaCore's own Hide)
    -- the game's Network box: switched off (VanaCore's own switch); the bar works its numbers out itself (0.18.5)
    if net_hidden then pcall(vana.gameui.show, 'netstat') net_hidden = false end
    if cfg.show_net then
        write_part('net', { ['network.panel'] = '0' }, { { 'clear', '1' } })
    else
        restore_part('net', NET_KEYS)
    end
    -- the game's party list: hidden while Omni Core's shows
    -- (party.hide is the player's own switch now - /vana HUD > Party List > Hide, which worked where Omni Core's
    -- writing it didn't; Omni Core leaves it alone so a reload or unload never shows the old list again)
    -- (and the game interface's own hide, in case the setting alone leaves it drawn)
    -- (the element, and the game's party windows by name - drawn into nothing - in case one route leaves it up)
    local want_hide = cfg.party_list ~= false
    if want_hide ~= party_hidden then
        local fn = want_hide and vana.gameui.hide or vana.gameui.show
        local any = false
        for _, el in ipairs({ 'party_list', 'partywin', 'prty1', 'alliance_lists' }) do
            if pcall(fn, el) then any = true end
        end
        if any then party_hidden = want_hide end
    end
    -- (1.1.1: the game puts its own party window back after a zone - your HP / MP / TP box over the recast timers at the
    -- top left - so it's hidden again every 2 seconds while Omni Core's list shows)
    if want_hide and party_hidden and os.clock() - (party_rehide_at or 0) > 2 then
        party_rehide_at = os.clock()
        for _, el in ipairs({ 'party_list', 'partywin', 'prty1', 'alliance_lists' }) do pcall(vana.gameui.hide, el) end
    end
    -- the game's clock line (time, position, weather icons): its time, weather and moon are in the bar
    if cfg.hide_clock_line then
        write_part('clockline', { ['clock.hide'] = '1' }, { { 'clear', '1' } })
    else
        restore_part('clockline', CLOCKLINE_KEYS)
    end
    -- 1.3.27: the game's HP Gauge (the little HP / MP / TP box the Commands menu shows in a fight) hidden
    if cfg.hide_hpgauge ~= false then
        write_part('hpgauge', { ['hpgauge.hide'] = '1' }, { { 'clear', '1' } })
    else
        restore_part('hpgauge', HPGAUGE_KEYS)
    end
    -- the game's maximized chat: hidden (Omni Core shows its own full log while it's open)
    if cfg.full_log and cfg.chat_shown then
        write_part('full', { ['fulllog.hide'] = '1' }, { { 'clear', '1' } })
    else
        restore_part('full', FULL_KEYS)
    end
    -- the game's windows in Omni Core's glass
    if cfg.window_look then
        write_part('look', WINDOW_LOOK, { { 'clear', 'v1320' }, { 'clear', L.theme } })
    else
        restore_part('look', LOOK_KEYS)
    end
    -- 1.3.28: just the game's window backgrounds (menus, lists, help) in the theme's colours - its frames and buttons the game's
    if cfg.window_bg ~= false and not cfg.window_look then
        local P = L.P
        write_part('winbg', {
            ['window.color'] = L.mix(P.glass2 or P.glass, P.accent, 0.30),
            ['window.opacity'] = '95',
            ['window.border.color'] = P.accent,
        }, { { 'clear', 'bg2' }, { 'clear', L.theme } })
    elseif not cfg.window_look then
        restore_part('winbg', WINBG_KEYS)
    end
    -- the action menu: ABOVE the chat window (right of the compass and clock), its buttons in Omni Core's look, no frame
    if cfg.menu_dock and cfg.chat_shown then
        if ready then
            -- its real size, learnt while it's open (the game's 'playermo' window), else about 8 buttons
            local ok, mw = pcall(vana.gameui.window, 'playermo')
            if ok and type(mw) == 'table' and not mw.hidden and (mw.h or 0) > 40 and (mw.w or 0) > 40 then
                dock.menu_w, dock.menu_h = mw.w, mw.h
            end
            -- (at the screen's left: above the left window - the battle log - right of the compass ring)
            local lr = Ch.st.rects and Ch.st.rects.combat
            if cfg.chat_split and cfg.combat_left ~= false and lr then r = lr end
            local mh = dock.menu_h or S(176)
            local mwid = dock.menu_w or S(124)
            -- (above the clock when it's docked there; right of the game's compass if that's showing too)
            local bottom, left
            if r == Ch.st.rect then
                bottom = r[2] - (cfg.compass_dock and S(26) or S(6))
                left = r[1] + ((cfg.compass_dock and not cfg.fancy_compass) and S(132) or S(6))
            else
                local ring = cfg.fancy_compass and not cfg.compass_off and cfg.compass_left and cfg.compass_x < 0
                bottom = r[2] - ((cfg.compass_dock and not ring and not cfg.hide_clock_line) and S(26) or S(6))
                left = r[1] + (ring and (S(cfg.compass_size) + S(40)) or (cfg.map_dock and S(244)) or S(6))
            end
            -- 1.1.13: a little higher - its bottom row sat over the chat's top line
            bottom = bottom - S(cfg.menu_lift or 16)
            local q = function (v) return string.format('%.1f', v) end
            local t = prev_table()
            local mb = t['menus.background']
            local fixed = { ['action.move'] = '1', ['chat.action'] = '0', ['action.background'] = '0',
                            ['menus.move'] = '1', ['chat.menus'] = '0' }
            for k, v in pairs(BTN_LOOK) do fixed[k] = v end
            write_part('menu', fixed, {
                { 'action.x', q(left / sw * 100) }, { 'action.y', q(math.max(0, bottom - mh) / sh * 100) },
                { 'menus.x', q((left + mwid + S(6)) / sw * 100) }, { 'menus.y', q(bottom / sh * 100) },
                { 'clear', 'v087' }, { 'clear', L.theme }
            })
            -- (0.8.2-0.8.3 turned the lists' frame off: back as the player had it, once)
            if not dock.menus_bg_back then
                dock.menus_bg_back = true
                pcall(vana.config.set, 'client', 'menus.background', (mb and mb ~= '-') and mb or nil)
            end
        end
    else
        restore_part('menu', MENU_KEYS)
    end
    -- 1.2.32 (the author: the Items list's count was under the top bar): with the bar at the top, the Items list (and
    -- its item descriptions) put just under it, at the left. inv_dock = false leaves it where the game puts it.
    local top = B.st and B.st.top_h
    if cfg.inv_dock ~= false and top and ready then
        local q = function (v) return string.format('%.1f', v) end
        write_part('inv', { ['inventory.move'] = '1' }, {
            { 'inventory.x', '0.6' }, { 'inventory.y', q((top + S(cfg.menus_drop or 6)) / sh * 100) },
        })
    else
        restore_part('inv', INV_KEYS)
    end
    -- 1.3.6 (the author: "make the menus look smarter, they look old"): with the game's own chat the action menu isn't
    -- moved, but it and the Magic / Abilities / Weapon Skills lists it opens keep Omni Core's look: flat theme chips,
    -- clean True Font letters
    if cfg.chat_style == 'game' and cfg.window_look and not (cfg.menu_dock and cfg.chat_shown) then
        write_part('btnlook', BTN_LOOK, { { 'clear', L.theme or '' }, { 'clear', 'v1320' } })
    else
        restore_part('btnlook', BTN_KEYS)
    end
    -- the typing line: its left edge and bottom edge in the chat's typing slot
    local slot = Ch.st.slot
    if cfg.input_dock and cfg.chat_shown then
        if ready and slot then
            -- centred across the chat once its width is known (learnt the first time it opens), else just inside
            local lw = Ch.st.line_w
            local lx = (lw and lw < slot.w - S(16)) and (slot.x + (slot.w - lw) / 2) or (slot.x + S(8))
            local pad_b = Ch.st.line_h and ((slot.h - Ch.st.line_h) / 2) or S(4)
            local fixed = { ['input.move'] = '1' }
            -- Omni Core draws it: the game's own line kept off the screen (typing still works); else as the player had it
            local own = cfg.input_own and Ch.can_read_input()
            local t0 = prev_table()
            local hide_back = t0['input.hide']
            fixed['input.hide'] = own and '1' or ((hide_back and hide_back ~= '-') and hide_back or '0')
            local t = prev_table()
            local function back(k) local v = t[k] if v == nil or v == '-' then return nil end return v end
            if cfg.input_clear and (cfg.input_look or 'black') == 'black' then
                -- solid black, whatever's behind it (the game writes its typed text in white)
                fixed['input.match'], fixed['input.opacity'], fixed['input.border.opacity'] = 'off', '100', '100'
                fixed['input.color'], fixed['input.border.color'] = '#000000', '#000000'
            elseif cfg.input_clear and cfg.input_look == 'chat' then
                fixed['input.match'] = 'chat'
            elseif cfg.input_clear and cfg.input_look == 'game' then
                fixed['input.match'] = 'windows'
            elseif cfg.input_clear then
                fixed['input.match'], fixed['input.opacity'], fixed['input.border.opacity'] = 'off', '0', '0'
                -- (its colours too: left unset in Custom it came out pale. Dark glass, so it's right see-through or not)
            end
            if cfg.input_clear and (cfg.input_look or 'clear') == 'clear' then
                -- dark, once (it's see-through; Omni Core's row under it carries the channel's colour - re-colouring
                -- the game's bar on each change made it flash)
                fixed['input.color'], fixed['input.border.color'] = '#0B0F14', '#1E2A36'
            end
            write_part('input', fixed, {
                { 'input.x', string.format('%.2f', lx / sw * 100) },
                { 'input.y', string.format('%.2f', (slot.bottom - pad_b) / sh * 100) },
                { 'input.hidetab', cfg.input_tab and (back('input.hidetab') or '0') or '1' },
                { 'clear', cfg.input_clear and '1' or '0' }, -- (a change of the switch writes again)
                { 'clear', cfg.input_look or 'black' },      -- (and of look)
                { 'clear', (cfg.input_own and Ch.can_read_input()) and 'own' or 'game' },
            })
            local custom = cfg.input_look == 'clear' or (cfg.input_look or 'black') == 'black'
            if (not cfg.input_clear or not custom) and dock.cleared then
                local keys = { 'input.opacity', 'input.border.opacity', 'input.color', 'input.border.color' }
                if not cfg.input_clear then keys[#keys + 1] = 'input.match' end -- (a look keeps its own match)
                for _, k in ipairs(keys) do
                    local v = t[k]
                    if v ~= nil then pcall(vana.config.set, 'client', k, v ~= '-' and v or nil) end
                end
            end
            dock.cleared = cfg.input_clear and custom
        end
    elseif cfg.chat_style == 'game' then
        dock.set.input = nil -- (1.3.16: the game chat's look owns the typing line's keys now; don't put them back)
    else
        restore_part('input', INPUT_KEYS)
    end
    -- 1.3.0: the game's own chat, restyled (Settings > Chat > "The game's chat, Omni Core look"). Main window on the
    -- right of the pair, Log Window 2 (the battle log, Config > Log) on the left, or the other way with combat_left off;
    -- sizes from the chat's own settings (chat_w, combat_w, in 1080p units)
    if cfg.chat_style == 'game' and sw and sw > 0 then
        -- 1.3.9 (the author: "the left window not as long and the middle one a little longer"): each window its own width
        -- (game_w1 / game_w2, 1080p units: Window 1 narrower, Window 2 wider), and the typing line in the WIDER one
        -- (the middle), centred along its bottom - Window 1 can then be narrower than the typing line
        local k = L.scale
        local q = function (v) return string.format('%.2f', v) end
        local w1 = (cfg.game_w1 or 460) * k / sw * 100
        local w2 = (cfg.game_w2 or 680) * k / sw * 100
        local gap = 6 * k / sw * 100
        local x0 = math.max(0, (cfg.chat_x or -1) >= 0 and (cfg.chat_x * k / sw * 100) or 0.3)
        -- (1.3.7: Window 1 on the left by default; /oc swap flips them)
        local one_left = cfg.game_win1_left ~= false
        local iw = Ch.st.input_w and (Ch.st.input_w / sw * 100) or nil
        local ih = (Ch.st.input_h or 28) / sh * 100
        local pad_x = 6 / sw * 100
        -- 1.3.12 (the author: "I want it to open at the bottom of the box", not under it): the typing line INSIDE its window,
        -- along the bottom, 4 px in from each side; the window made just that much wider than the line so it fills it
        -- (1.3.15: the windows keep their own widths - sizing them to the typing line made them jump when you typed;
        -- Omni Core now draws the line's glass across the whole window behind the game's line instead, see below)
        local in_two = w2 >= w1
        local edge = 4 / sw * 100
        local floor_y = 99.4
        local bottom = floor_y
        -- (1.3.16: something put the typing line's own keys back - input.move, input.x... gone from the ini, so the
        -- line followed Window 1 again: every 2 s it's checked, and the look written again if it's been undone)
        if L.t - (dock.gchat_check or 0) > 2 and dock.set.gchat then
            dock.gchat_check = L.t
            -- (1.3.19: on an alt the typing line was still hidden and black from Omni Core's own typing line -
            -- input.hide 1 - so every typing-line and chat key of the look is compared, not just two)
            for _, k in ipairs({ 'input.move', 'input.hide', 'input.match', 'chat.move',
                'chat2.move', 'chat.hide', 'chat2.hide' }) do
                local okk, v = pcall(vana.config.get, 'client', k)
                if okk and GAME_CHAT[k] and tostring(v) ~= tostring(GAME_CHAT[k]) then dock.last.gchat = nil break end
            end
        end
        local x1, x2
        if one_left then x1, x2 = x0, x0 + w1 + gap else x2, x1 = x0, x0 + w2 + gap end
        local tx, tw = (in_two and x2 or x1), (in_two and w2 or w1)
        local ix = tx + edge
        write_part('gchat', GAME_CHAT, {
            { 'chat.x', q(x1) }, { 'chat.y', q(bottom) }, { 'chat.width', q(w1) },
            { 'chat2.x', q(x2) }, { 'chat2.y', q(bottom) }, { 'chat2.width', q(w2) },
            { 'input.x', q(ix) }, { 'input.y', q(floor_y - 4 / sh * 100) },
            { 'clear', L.theme or '' }, { 'clear', 'v1315' },
        })
    else
        restore_part('gchat', GCHAT_KEYS)
    end
    if not dock.set.clock and not dock.set.gchat and not dock.set.btnlook and not dock.set.input and not dock.set.menu and not dock.set.look and not dock.set.fps and not dock.set.net and not dock.set.full and not dock.set.clockline and not dock.set.party
        and cfg.dock_prev ~= '' and not cfg.window_look and not cfg.show_fps and not cfg.show_net and not cfg.full_log and not cfg.hide_clock_line and not cfg.party_list and not (cfg.chat_shown and (cfg.compass_dock or cfg.input_dock or cfg.menu_dock)) and cfg.chat_style ~= 'game' then
        cfg.dock_prev = ''
        save()
    end
end

-- the game's own compass hidden while the fancy compass is on (VanaCore client compass.hide), put back after
local compass_hidden = false
local function apply_game_compass()
    local want = (cfg.fancy_compass or cfg.compass_off) and true or false
    if want == compass_hidden then return end
    if want then
        if cfg.compass_hide_prev == '' then
            local ok, v = pcall(vana.config.get, 'client', 'compass.hide')
            cfg.compass_hide_prev = (ok and v and v ~= '') and v or '-'
        end
        pcall(vana.config.set, 'client', 'compass.hide', '1')
    else
        local prev = cfg.compass_hide_prev
        if prev ~= '' then pcall(vana.config.set, 'client', 'compass.hide', prev ~= '-' and prev or nil) end
        cfg.compass_hide_prev = ''
    end
    compass_hidden = want
    save()
end

-------------------------------------------------------------------------------
-- The settings card (above the bar)
-------------------------------------------------------------------------------

local card = { open = false, anim = 0 }
Tools.open_settings = function () card.open = true end

local function draw_card()
    card.anim = L.lerp(card.anim, card.open and 1 or 0, math.min(1, L.dt * 12))
    if card.anim < 0.02 then card.anim = 0 return end
    local rect = B.st.rect
    if rect == nil then return end
    local sw, sh = vana.ui.screen()
    -- three columns (two made it taller than the screen); its height measured from what it drew last frame
    local w, h = S(900), card.h or S(900)
    h = math.min(h, sh - S(8))
    local x = math.max(S(4), math.min(sw - w - S(4), rect[1] + S(6)))
    local above = rect[2] - h - S(10)
    local y = above >= S(4) and above or (rect[2] + rect[4] + S(10))
    y = y + (1 - card.anim) * S(12)
    local saved_alpha = L.alpha
    L.alpha = card.anim

    imgui.SetNextWindowPos({ x, y }, 1)
    imgui.SetNextWindowSize({ w, h }, 1)
    if imgui.Begin('##omnicore_settings', nil, B.FLAGS - 4096) then
        local dl = imgui.GetWindowDrawList()
        local m = S(16)
        dl:PushClipRect({ x - m, y - m }, { x + w + m, y + h + m }, false)
        local ok, err = pcall(function ()
            L.shadow(dl, x, y, w, h, S(12), 1.4)
            L.panel(dl, x, y, w, h, S(12), 0.7)
            local col_w = (w - S(72)) / 3
            local colmax = 0
            local px, pw = x + S(18), col_w
            local yy = y + S(14)
            L.text(dl, px, yy, 'OMNI CORE', P.accent, F.semi, 17)
            L.text(dl, px + L.measure('OMNI CORE', F.semi, 17) + S(8), yy + S(3), 'v' .. addon.version, P.dim, F.text, 13)
            -- close
            local b = S(22)
            local pressed, _, hv = L.hit('##oc_close', x + w - S(14) - b, yy - S(1), b, b)
            L.icon(dl, x + w - S(14) - b / 2, yy - S(1) + b / 2, 'xmark', L.mix(P.dim, P.danger, hv), 13)
            if pressed then card.open = false end
            yy = yy + S(32)

            -- MOVE & LOCK: one chip per piece that can be moved - click to lock / unlock (unlocked: drag it)
            do
                local chips = {
                    { 'locked', 'Top bar' }, { 'chat_locked', 'Chat' }, { 'gear_locked', 'Gear & Bags' },
                    { 'party_locked', 'Party list' }, { 'compass_locked', 'Compass' },
                    -- 0.19.40: the rest of the boxes
                    { 'strip_locked', 'Buffs & target' }, { 'timers_locked', 'Recast timers' }, { 'lots_locked', 'Lots' }, { 'adeptus_locked', 'Adeptus' }, { 'dmg_locked', 'Damage' }, { 'desc_locked', 'Descriptions' },
                }
                L.text(dl, x + S(18), yy + S(2), 'MOVE & LOCK', P.dim, F.semi, 12)
                local all = true
                for _, c in ipairs(chips) do if not cfg[c[1]] then all = false end end
                local lab = all and 'Unlock all' or 'Lock all'
                local lw = L.measure(lab, F.semi, 12) + S(20)
                local lx = x + w - S(18) - lw
                local lp, _, lhv = L.hit('##oc_lockall', lx, yy - S(2), lw, S(20))
                dl:AddRectFilled({ lx, yy - S(2) }, { lx + lw, yy + S(18) }, u32(P.accent, 0.10 + 0.15 * lhv), S(5))
                L.text_center(dl, lx, yy + S(8), lw, lab, P.accent, F.semi, 12)
                if lp then
                    for _, c in ipairs(chips) do cfg[c[1]] = not all end
                    save()
                end
                yy = yy + S(24)
                local cx_ = x + S(18)
                local gapc = S(8)
                local per = 4 -- (chips a row)
                local cw_ = (w - S(36) - gapc * (per - 1)) / per
                for ci, c in ipairs(chips) do
                    if ci > 1 and (ci - 1) % per == 0 then cx_ = x + S(18) yy = yy + S(36) end
                    local key, label = c[1], c[2]
                    local on = cfg[key] and true or false
                    local pressed, hov, hv = L.hit('##oc_lk_' .. key, cx_, yy, cw_, S(30))
                    local col = on and P.dim or P.accent
                    dl:AddRectFilled({ cx_, yy }, { cx_ + cw_, yy + S(30) }, u32(on and '#0B0F14' or '#0F2E2C', 0.9), S(7))
                    dl:AddRect({ cx_, yy }, { cx_ + cw_, yy + S(30) }, u32(on and P.edge or P.accent, on and (0.8 + 0.2 * hv) or 1), S(7), 240, 1)
                    L.icon(dl, cx_ + S(14), yy + S(15), on and 'lock' or 'lock-open', col, 12)
                    L.text_mid(dl, cx_ + S(26), yy + S(15), label, on and P.text2 or P.text, F.semi, 12)
                    if hov then L.tooltip(on and (label .. ' is locked - click to unlock and move it') or (label .. ' is unlocked - drag it; click to lock')) end
                    if pressed then cfg[key] = not on save() end
                    cx_ = cx_ + cw_ + gapc
                end
                yy = yy + S(42)
            end
            -- THEME: the nine styles' colours, < > to go through them
            do
                local tw_ = w - S(36)
                L.text_mid(dl, x + S(18), yy + S(13), 'THEME', P.dim, F.semi, 12)
                local d = L.stepper_row(dl, '##oc_theme', x + S(90), yy, tw_ - S(72), L.theme_name(cfg.theme or 'crystal'), '')
                if d ~= 0 then
                    cfg.theme = L.next_theme(cfg.theme or 'crystal', d)
                    apply_theme()
                    save()
                end
                -- the theme's colours as a strip of swatches
                local sx_ = x + S(18)
                local sy_ = yy + S(30)
                local sws = { P.glass, P.glass2, P.edge, P.accent, P.accent2, P.gold, P.hp1, P.hp2, P.mp1, P.mp2, P.tp1, P.tp2, P.text }
                local swd = (tw_ - (#sws - 1) * S(3)) / #sws
                for i_, c_ in ipairs(sws) do
                    dl:AddRectFilled({ sx_, sy_ }, { sx_ + swd, sy_ + S(8) }, u32(c_, 1), S(2))
                    sx_ = sx_ + swd + S(3)
                end
                yy = yy + S(48)
            end
            local top = yy

            local changed = false
            local function sw_row(key, label)
                local v, c = L.switch_row(dl, '##oc_' .. key, px, yy, pw, label, cfg[key])
                if c then cfg[key] = v changed = true end
                yy = yy + S(28)
                return c
            end
            local function heading(label)
                L.text(dl, px, yy + S(4), label, P.dim, F.semi, 12)
                dl:AddRectFilled({ px, yy + S(22) }, { px + pw, yy + S(23) }, u32(P.line, 1))
                yy = yy + S(28)
            end
            local function stepper(key, label, shown, step, lo, hi)
                local d = L.stepper_row(dl, '##oc_' .. key, px, yy, pw, label, shown)
                if d ~= 0 then cfg[key] = math.max(lo, math.min(hi, cfg[key] + d * step)) changed = true end
                yy = yy + S(28)
            end

            -- left column: the bar
            heading('BAR')
            sw_row('bar_full', 'Full width along the top')
            if sw_row('hide_helpbar', "Hide the game's help bar") then apply_helpbar() end
            stepper('bar_width', 'Width', tostring(cfg.bar_width), 40, 480, 1900)
            stepper('size', 'Size', cfg.size .. '%', 5, 60, 200)
            stepper('opacity', 'Opacity', cfg.opacity .. '%', 10, 30, 100)
            yy = yy + S(4)
            heading('SHOW ON THE BAR')
            sw_row('show_xp', 'EXP / limit points')
            sw_row('show_bag', 'Inventory space')
            sw_row('show_net', 'Network (game box hidden)')
            sw_row('show_fps', 'Frame rate')
            sw_row('show_gil', 'Gil')
            sw_row('show_vana', "Vana'diel time")
            sw_row('show_dayname', "Vana'diel day name")
            sw_row('show_moon', 'Moon phase')
            sw_row('show_weather', 'Weather')
            sw_row('party_list', 'Omni Core party list')
            sw_row('party_buffs', 'Buffs beside the party list')
            sw_row('hide_clock_line', "Hide the game's clock line")
            sw_row('show_earth', 'Earth time')
            sw_row('clock24', '24-hour Earth clock')

            -- right column: the panels
            colmax = math.max(colmax, yy)
            px, yy = x + S(36) + col_w, top
            heading('CHAT')
            -- (1.3.0: off = the game's own chat in Omni Core's look - smooth typing and scrolling; on = Omni Core draws it)
            if sw_row('chat_shown', 'Own chat (off: game\'s)') then
                cfg.chat_style = cfg.chat_shown and 'omni' or 'game'
                Ch.apply_game_chat(cfg)
            end
            if sw_row('hide_game_chat', "Hide the game's chat") then Ch.apply_game_chat(cfg) end
            sw_row('chat_split', 'Combat log beside it')
            sw_row('compass_dock', 'Clock above it')
            sw_row('menu_dock', 'Action menu above the chat')
            sw_row('input_dock', 'Typing line inside it')
            sw_row('input_own', 'Omni Core draws the typing')
            do
                local v, c = L.switch_row(dl, '##oc_typing_color', px, yy, pw, 'Typed words in channel colour', cfg.typing_color == 'channel')
                if c then cfg.typing_color = v and 'channel' or 'white' changed = true end
                yy = yy + S(28)
            end
            sw_row('input_clear', 'Typing bar see-through')
            sw_row('chat_time', 'Times')
            sw_row('chat_compact', 'Compact battle lines')
            sw_row('chat_colours', 'Colourful chat')
            sw_row('chat_hide_gil', 'Hide gil from kills')
            sw_row('chat_hide_roe', 'Hide Records of Eminence progress')
            sw_row('combat_left', 'Battle log on the left')
            sw_row('full_log', 'Own full log (maximized chat)')
            sw_row('window_look', 'Game windows in Omni Core glass')
            sw_row('chat_fade', 'Fade old lines')
            sw_row('chat_save', 'Save chat logs')
            stepper('chat_size', 'Text size', tostring(cfg.chat_size), 1, 11, 24)
            stepper('chat_panel', 'Background', cfg.chat_panel .. '%', 10, 0, 100)
            colmax = math.max(colmax, yy)
            px, yy = x + S(54) + col_w * 2, top
            heading('COMPASS')
            if sw_row('compass_off', 'Map / compass off (for now)') then apply_game_compass() end
            if sw_row('fancy_compass', 'Fancy compass over the map') then apply_game_compass() end
            sw_row('compass_turn', 'Turns with the camera')
            sw_row('compass_marks', 'Party + target marks')
            stepper('compass_size', 'Size', tostring(cfg.compass_size), 10, 100, 400)
            sw_row('compass_left', 'At the left, above the chat')
            sw_row('compass_mobs', 'Monsters as red dots')
            stepper('compass_range', 'Range (yalms)', tostring(cfg.compass_range), 10, 20, 150)
            yy = yy + S(4)
            heading('GEAR & BAGS')
            sw_row('gear_shown', 'Show the panel')
            sw_row('show_giltrack', 'Gil tracker')
            colmax = math.max(colmax, yy)
            card.h = colmax - y + S(64)

            yy = y + h - S(44)
            px, pw = x + S(18), w - S(36)
            if L.button(dl, '##oc_reset', px, yy, pw, S(28), 'Reset places and sizes (bar, chat, compass, gear)', P.gold) then
                cfg.bar_x, cfg.bar_y, cfg.bar_width, cfg.size = -1, -1, DEFAULTS.bar_width, DEFAULTS.size
                cfg.gear_x, cfg.gear_y = -1, -1
                cfg.chat_x, cfg.chat_y, cfg.chat_w, cfg.chat_h, cfg.combat_w = -1, -1, DEFAULTS.chat_w, DEFAULTS.chat_h, DEFAULTS.combat_w
                cfg.compass_x, cfg.compass_y, cfg.compass_size = -1, -1, DEFAULTS.compass_size
                changed = true
            end
            if changed then save() end
        end)
        dl:PopClipRect()
        if not ok then vana.log('omnicore settings: ' .. tostring(err)) end
    end
    imgui.End()
    L.alpha = saved_alpha
end

-------------------------------------------------------------------------------
-- Frame
-------------------------------------------------------------------------------

local function in_world()
    local ok, id = pcall(vana.game.self)
    if not ok or id == nil then return false end
    local zok, zoning = pcall(vana.game.zoning)
    if zok and zoning then return false end
    return true
end

local function frame()
    if save_pending then save() end
    if not cfg.shown or not in_world() then return end
    if vana.ui.interface_hidden and vana.ui.interface_hidden() then return end
    local sw, sh = vana.ui.screen()
    local screen = (sh and sh > 0) and (sh / 1080) or 1
    if not L.frame(screen * cfg.size / 100) then return end -- fonts load on the first frame
    L.alpha = cfg.opacity / 100
    H.run('the game chat', Ch.apply_game_chat, cfg)
    if cfg.chat_style == 'game' then
        if cfg.chat_shown then cfg.chat_shown = false end
        Ch.cfg_ref = cfg
        H.run('the battle lines', Ch.battle_flush)
        -- 1.3.15 (the author: "when the chat opens up its not the full size of the chat box"): the game's typing line can't be
        -- made wider, so while you type Omni Core draws the same glass, with the accent edge, right across the bottom
        -- of its window; the game's line sits on it at the left, so it reads as one bar the box's full width
        H.run('the typing bar', function ()
            if not Ch.st.typing then return end
            local rs = Ch.st.rects or {}
            local w2r = (cfg.game_w2 or 680) >= (cfg.game_w1 or 460) and rs.combat or rs.chat
            if not w2r then return end
            local okl, ln = pcall(vana.gameui.window, 'inline')
            local ly, lh, lx, lw = nil, nil, nil, nil
            if okl and type(ln) == 'table' and tonumber(ln.h) and ln.h > 8 and ln.h < 120 then ly, lh, lx, lw = ln.y, ln.h, ln.x, ln.w end
            if not (ly and lx and lw) then return end
            if lx < w2r[1] - 2 or lx > w2r[1] + w2r[3] then return end -- (1.3.19: the line isn't in this window yet)
            local okd, dl = pcall(imgui.GetBackgroundDrawList)
            if not okd or not dl then return end
            local x0, x1 = w2r[1] + L.S(4), w2r[1] + w2r[3] - L.S(4)
            -- (1.3.18, the author: "I can't see what I'm typing, it's under the bar": Omni Core's glass is drawn over the
            -- game's line, so it's filled only to the RIGHT of the game's line; the edge goes round the whole width as
            -- thin lines only, which never cover the words)
            if lx + lw < x1 - 2 then
                dl:AddRectFilled({ lx + lw, ly }, { x1, ly + lh }, L.u32(L.P.glass, 0.92), L.S(6), 10)
            end
            dl:AddRect({ math.min(x0, lx), ly }, { x1, ly + lh }, L.u32(L.P.accent, 0.75), L.S(6), 0, 1)
        end)
        H.run('the game chat', Ch.game_rects)
        -- 1.3.3 (the author: "unless its not used for 45 seconds then it fades to transparent"): the game chat's glass and
        -- edge fade out after chat_idle seconds with no new line and no typing, and come straight back with the next
        -- one (VanaCore's chat.opacity / chat.border.opacity, which apply at once). Its words stay the game's.
        H.run('the game chat fade', function ()
            local st = Ch.st
            local idle = os.clock() - (st.used_at or os.clock())
            if st.typing then idle = 0 end
            local want = (cfg.chat_fade ~= false and idle > (cfg.chat_idle or 45)) and 0 or 1
            -- (1.3.22, the author - a screenshot of the faded chat: "make the chat boxes look like this, I like it"): no glass
            -- and no edge at all, ever - just the words with their dark outline; chat_glass = true brings the glass back
            -- (1.3.23: but while you type the glass comes back - the typing line's pop-up lists (sent lines, commands)
            -- are drawn as chat windows, and see-through they were unreadable over the chat)
            if cfg.chat_glass ~= true then
                if st.typing then want = 1 else want = 0 st.fade_v = 0 end
            end
            st.fade_v = st.fade_v or 1
            if want > st.fade_v then st.fade_v = 1 -- (back at once)
            elseif want < st.fade_v then st.fade_v = math.max(0, st.fade_v - L.dt / 1.5) end
            local step = math.floor(st.fade_v * 10 + 0.5)
            if step ~= st.fade_step and dock.set.gchat then
                st.fade_step = step
                local f = step / 10
                pcall(vana.config.set, 'client', 'chat.opacity', tostring(math.floor(72 * f + 0.5)))
                pcall(vana.config.set, 'client', 'chat.border.opacity', tostring(math.floor(40 * f + 0.5)))
            end
        end)
    end
    if cfg.chat_shown then
        if H.run('the chat', Ch.draw, cfg) then save() end
        if cfg.full_log and (H.run('the full log', Ch.full_open) or full_pinned) then H.run('the full log', Ch.draw_full, cfg) end
    end
    H.run('the compass dock', dock_compass)
    H.run('the compass dock', apply_game_compass)
    K.st.edit = not cfg.compass_locked -- (unlocked: the ring can be dragged)
    if cfg.fancy_compass and not cfg.compass_off then
        local rs = Ch.st.rects or {}
        local lw = (cfg.chat_style == 'game' and rs.left) or (cfg.chat_split and cfg.combat_left ~= false and rs.combat) or Ch.st.rect
        K.anchor = ((cfg.chat_shown or cfg.chat_style == 'game') and lw) and { lw[1], lw[2] } or nil
        if H.run('the compass', K.draw, cfg) then save() end
    end
    if H.run('the bar', B.draw, cfg, function () card.open = not card.open end, function () Tools.open = not Tools.open end) then save() end
    H.run('the buffs and target row', Strip.draw, cfg, B.st and B.st.mid)
    H.run('the recast timers', Bt.draw, cfg, B.st and B.st.rect)
    H.run('the Lots box', Lots.draw, cfg)
    H.run('the Adeptus box', Adeptus.box, cfg)
    H.run('updates', Upd.tick)
    if Lots.moved or Bt.moved or Strip.moved or Adeptus.moved or Dmg.moved then Lots.moved, Bt.moved, Strip.moved, Adeptus.moved, Dmg.moved = nil, nil, nil, nil, nil save() end
    if H.run('the tools', Tools.tick, cfg) then save() end
    H.run('the tools', Tools.overlays, cfg)
    -- (the panel drops down under the bar and the row under it)
    -- (centred under the middle of the bar, below the buffs / target row)
    local br = B.st and B.st.rect
    local bottom = Strip.st.bottom or (br and (br[2] + br[4] + ((cfg.show_strip ~= false) and L.S(42) or 0)))
    Tools.anchor = br and { br[1], br[2], br[3], (bottom or br[2] + br[4]) - br[2] } or nil
    local mid = B.st and B.st.mid
    Tools.center_x = mid and (mid[1] + mid[2]) / 2 or nil
    if H.run('the drop-down', Tools.draw, cfg) then save() end
    if H.run('the party list', Y.draw, cfg) then save() end
    U.ext = (cfg.party_list ~= false) and Y.st.rows or nil
    H.run('the buffs', U.draw, cfg)
    if cfg.gear_shown then
        G.anchor = ((cfg.chat_shown or cfg.chat_style == 'game') and Ch.st.rect) or nil
        if H.run('Gear & Bags', G.draw, cfg) then save() end
    end
    -- 1.2.2: the damage meter where the Target window was (above Gear & Bags)
    H.run('the damage meter', Dmg.box, cfg, cfg.gear_shown and G.st.rect or nil)
    -- the game's Target window: centred just above Gear & Bags (its height learnt while it's open)
    H.run('the target window dock', function ()
        -- (1.2.2: just above Omni Core's party list - the author's choice; above Gear & Bags if the party list is off)
        local gr = (cfg.party_list ~= false and Y.st.rect) or (cfg.gear_shown and G.st.rect) or nil
        local sw, sh = vana.ui.screen()
        if cfg.target_dock and gr and sw and sw > 0 then
            local okr, l, t, r_, b = pcall(vana.gameui.rect, 'target_window')
            if okr and l and b then target_h = b - t end
            if okr and l and r_ then target_w = r_ - l end
            local th_ = target_h or S(40)
            -- 0.19.35: the Target window and the spell box (MP Cost / Next, beside the Magic and Abilities lists) side by
            -- side, the pair centred above Gear & Bags, their bottoms level
            local tw_, sw_, sh_, gap_ = target_w or S(110), S(118), S(38), S(8)
            local both = cfg.spell_dock ~= false
            local cx_ = gr[1] + gr[3] / 2
            local left_ = both and (cx_ - (tw_ + gap_ + sw_) / 2) or (cx_ - tw_ / 2)
            -- (kept on the screen: the party list sits at the right edge)
            local pair_w = both and (tw_ + gap_ + sw_) or tw_
            if left_ + pair_w > sw - S(6) then left_ = sw - S(6) - pair_w end
            local bottom_ = gr[2] - S(6)
            local want = string.format('%.1f|%.1f', (left_ + tw_ / 2) / sw * 100, math.max(0, bottom_ - th_) / sh * 100)
            -- (1.1.6: the Target window tidied while it's docked here: no "Target" title sitting on its edge, the name in
            -- the middle, a little room round it, no white outline on the bar, a red glow when locked on)
            write_part('targetlook', { ['target.label'] = '0', ['target.name.align'] = 'centre', ['target.padding.x'] = '5',
                ['target.padding.y'] = '3', ['target.spacing'] = '2', ['target.bar.mask'] = '0', ['target.lock'] = 'glow',
                ['target.lock.color'] = 'FF4A5A' }, { { 'clear', '1' } })
            if both then
                write_part('spellinfo', { ['spellinfo.move'] = '1' }, {
                    { 'spellinfo.x', string.format('%.1f', (left_ + tw_ + gap_ + sw_) / sw * 100) },
                    { 'spellinfo.y', string.format('%.1f', math.max(0, bottom_ - sh_) / sh * 100) },
                })
            else
                restore_part('spellinfo', SPELL_KEYS)
            end
            if want ~= target_at then
                local a_, b_ = want:match('^(.-)|(.-)$')
                if pcall(vana.gameui.move, 'target_window', tonumber(a_), tonumber(b_)) then target_at = want end
            end
        elseif target_at then
            pcall(vana.gameui.move, 'target_window')
            target_at = nil
            restore_part('spellinfo', SPELL_KEYS)
            restore_part('targetlook', TLOOK_KEYS)
        end
    end)
    L.alpha = 1
    H.run('the settings', draw_card)
end
vana.events.on('present', function () H.run('the frame', frame) end)

-------------------------------------------------------------------------------
-- Commands
-------------------------------------------------------------------------------

vana.events.on('command', function (e)
    local cmd = e.command:lower()
    local word, rest = cmd:match('^/(%S+)%s*(.-)%s*$')
    if word ~= 'oc' and word ~= 'omnicore' then return end
    -- a tool's own commands: /oc rolls next ... (not /rolls, which omni still answers while it's loaded)
    do
        local tw, trest = rest:match('^(%S+)%s*(.-)$')
        if tw and tw ~= 'tools' and Tools.command(tw, trest) then return true end
    end
    -- updates from GitHub: /oc update [check | repo owner/name | on | off]
    do
        local uw, urest = rest:match('^(%S+)%s*(.-)$')
        if uw == 'update' or uw == 'updates' then
            local args = {}
            for a in urest:gmatch('%S+') do args[#args + 1] = a end
            H.run('updates', Upd.command, args, save)
            return true
        end
    end
    if rest == '' or rest == 'settings' then
        card.open = not card.open
        if card.open and not cfg.shown then cfg.shown = true save() end
    elseif rest == 'lock' or rest == 'unlock' then
        local v = rest == 'lock'
        cfg.locked, cfg.chat_locked, cfg.gear_locked, cfg.party_locked, cfg.compass_locked = v, v, v, v, v
        cfg.strip_locked, cfg.timers_locked, cfg.lots_locked, cfg.adeptus_locked, cfg.dmg_locked, cfg.desc_locked = v, v, v, v, v, v
        save()
        say(v and 'Everything locked.' or 'Everything unlocked: drag the bar, chat, Gear & Bags, party list, compass, buffs & target, recast timers and Lots (by the grip at their top right).')
    elseif rest == 'report' then
        -- 1.2.1: what to send when something's wrong (also written to report.txt beside Omni Core)
        local lines, path = H.write_report(addon.version)
        for _, l in ipairs(lines) do say(l) end
        say('(also saved as ' .. path .. ' - send that file)')
    elseif rest == 'backup' then
        local ok_, n = H.backup(true)
        say(ok_ and ('Backed up: ' .. tostring(n) .. ' settings files (settings\\addons\\omnicore\\_backups\\' .. os.date('%Y-%m-%d') .. '). The last 7 days are kept.') or 'The backup could not be made.')
    elseif rest == 'backups' then
        local all = H.backups()
        say(#all == 0 and 'No backups yet (one is made each day when Omni Core loads; /oc backup makes one now).' or ('Backups: ' .. table.concat(all, ', ') .. '  -  /oc restore <date> puts one back.'))
    elseif rest:match('^restore') then
        local which = rest:match('^restore%s*(.-)$')
        local okme, p = pcall(vana.game.player)
        local me = okme and p and p.name or nil
        local ok_, n, mine, name = H.restore(which, me)
        if not ok_ then say('Restore: ' .. tostring(n))
        else
            if mine then
                for k, v in pairs(mine) do if DEFAULTS[k] ~= nil then cfg[k] = v end end
                fill_defaults()
                save()
            end
            say(('Restored the %s backup (%d files; what you had is kept as a backup too). Type /addon reload omnicore so everything reads it.'):format(name, n))
        end
    elseif rest == 'boot' then
        local ok_, why = H.add_to_boot()
        say(ok_ and ('boot.txt: ' .. why .. ' - Omni Core loads every time the game starts.') or ('boot.txt: ' .. why))
    elseif rest == 'reset' then
        cfg.bar_x, cfg.bar_y, cfg.bar_width, cfg.size = -1, -1, DEFAULTS.bar_width, DEFAULTS.size
        save()
        say('Bar back at the bottom centre.')
    elseif rest == 'hide' or rest == 'show' then
        cfg.shown = rest == 'show'
        if not cfg.shown then card.open = false end
        save()
        say(cfg.shown and 'Bar shown.' or 'Bar hidden (/oc show to bring it back).')
    elseif rest == 'full' then
        cfg.bar_full = not cfg.bar_full
        save()
        say(cfg.bar_full and 'Bar: full width along the top.' or 'Bar: its own size again (drag it by OMNI).')
    elseif rest == 'helpbar' then
        cfg.hide_helpbar = not cfg.hide_helpbar
        apply_helpbar()
        say(cfg.hide_helpbar and "The game's help bar is hidden." or "The game's help bar is back.")
    elseif rest == 'chat' then
        cfg.chat_shown = not cfg.chat_shown
        cfg.chat_style = cfg.chat_shown and 'omni' or 'game'
        Ch.apply_game_chat(cfg)
        save()
        say(cfg.chat_shown and 'Omni Core draws the chat.' or "The game's own chat, in Omni Core's look.")
    elseif rest == 'compass' then
        if cfg.compass_off then cfg.compass_off, cfg.fancy_compass = false, false end
        cfg.fancy_compass = not cfg.fancy_compass
        if not cfg.fancy_compass then K.st.edit = false end
        apply_game_compass()
        save()
        say(cfg.fancy_compass and 'Fancy compass on (over the map).' or "Fancy compass off - the game's compass is back.")
    elseif rest == 'compass edit' then
        cfg.compass_locked = not cfg.compass_locked
        K.st.edit = not cfg.compass_locked
        save()
        if K.st.edit and not cfg.fancy_compass then cfg.fancy_compass = true apply_game_compass() end
        say(K.st.edit and 'Drag the compass where you want it, then /oc compass edit again.' or 'Compass placed.')
    elseif rest == 'typing info' then
        local ok, w = pcall(vana.gameui.window, 'inline')
        if ok and type(w) == 'table' then
            say(string.format('typing line: x %s y %s w %s h %s scale %s drawn %s', tostring(w.x), tostring(w.y), tostring(w.w), tostring(w.h), tostring(w.scale), tostring(w.drawn)))
        else
            say('typing line: not open (open it, then type /oc typing info)')
        end
        local sl = Ch.st.slot
        if sl then say(string.format('chat slot: x %d bottom %d w %d', sl.x, sl.bottom, sl.w)) end
        if ok and type(w) == 'table' and type(w.lines) == 'table' then
            local t = {}
            for _, ln in ipairs(w.lines) do t[#t + 1] = tostring(type(ln) == 'table' and ln.text or ln) end
            say('typing line text: ' .. table.concat(t, ' | '))
        end
        local op, rw, cr = Ch.read_input()
        say('read from the chat manager: ' .. (op == nil and 'not available' or (tostring(op) .. ' "' .. Ch.shown(rw or '') .. '" caret ' .. tostring(cr))))
        say('channel: ' .. tostring(Ch.st.mode) .. ' (last sent: ' .. tostring(Ch.st.last_sent) .. ')  look: ' .. tostring(cfg.input_look))
        local parts = {}
        for _, k in ipairs({ 'input.match', 'input.opacity', 'input.color', 'input.border.opacity', 'input.border.color', 'input.hidetab', 'input.move', 'input.x', 'input.y' }) do
            local okc, v = pcall(vana.config.get, 'client', k)
            parts[#parts + 1] = k .. '=' .. tostring(okc and v or '?')
        end
        say('settings: ' .. table.concat(parts, '  '))
        local oki, inf = pcall(vana.config.info)
        if oki and type(inf) == 'table' then say('file: ' .. tostring(inf.file) .. '  changed: ' .. tostring(inf.changed) .. '  upstream: ' .. tostring(inf.upstream)) end
    elseif rest:match('^typing look') then
        local look = rest:match('^typing look%s+(%a+)')
        if look == 'game' or look == 'chat' or look == 'clear' or look == 'black' then
            cfg.input_look, cfg.input_clear = look, true
            save()
            say('Typing bar look: ' .. look .. ' (open the typing line to see it).')
        else
            say('/oc typing look black  |  game  |  chat  |  clear   (now: ' .. tostring(cfg.input_look) .. ')')
        end
    elseif rest:match('^typing colou?r') then
        local c = rest:match('^typing colou?r%s+(%S+)')
        c = c and c:lower()
        if c == 'white' or c == 'channel' or (c and c:match('^#%x%x%x%x%x%x$')) then
            cfg.typing_color = c
            save()
            say('Typing text colour: ' .. c .. '.')
        else
            say('/oc typing color white  |  channel  |  #RRGGBB   (now: ' .. tostring(cfg.typing_color) .. ')')
        end
    elseif rest == 'log' then
        full_pinned = not full_pinned
        say(full_pinned and 'Full log open (/oc log again to close).' or 'Full log closed.')
    elseif rest == 'log game' then
        cfg.full_log = not cfg.full_log
        save()
        say(cfg.full_log and "The game's maximized chat: Omni Core's full log in its place." or "The game's maximized chat again.")
    elseif rest == 'net' then
        cfg.show_net = not cfg.show_net
        save()
        say(cfg.show_net and 'Network in the bar (the game box hidden).' or "Network: the game's box again.")
    elseif rest == 'fps' then
        cfg.show_fps = not cfg.show_fps
        save()
        say(cfg.show_fps and 'Frame rate in the bar.' or "Frame rate: VanaCore's counter again.")
    elseif rest == 'colortest' then
        Ch.colortest(cfg)
    elseif rest == 'swap' then
        if cfg.chat_style == 'game' then
            cfg.game_win1_left = cfg.game_win1_left == false
            save()
            say(cfg.game_win1_left and 'Window 1 on the left, Window 2 beside it.' or 'Window 2 on the left, Window 1 beside it.')
        else
            cfg.combat_left = not cfg.combat_left
            save()
            say(cfg.combat_left and 'Battle log on the left, chat beside it.' or 'Chat on the left, battle log beside it.')
        end
    elseif rest == 'windows' then
        cfg.window_look = not cfg.window_look
        save()
        say(cfg.window_look and "The game's windows: Omni Core glass." or "The game's windows: as you had them.")
    elseif rest:match('^menus down %-?%d+$') then
        cfg.menus_drop = tonumber(rest:match('(%-?%d+)$'))
        save()
        say(("The game's lists (inventory...) now %d px under the top bar."):format(cfg.menus_drop))
    elseif rest == 'compact' then
        cfg.chat_compact = not cfg.chat_compact
        save()
        say(cfg.chat_compact and 'Battle lines: compact (new lines from now).' or "Battle lines: the game's words.")
    elseif rest == 'menu' then
        cfg.menu_dock = not cfg.menu_dock
        save()
        say(cfg.menu_dock and 'Action menu: above the chat, Omni Core look.' or 'Action menu: where the game puts it.')
    elseif rest == 'typing own' then
        cfg.input_own = not cfg.input_own
        save()
        say(cfg.input_own and 'Omni Core draws the typing line (coloured by channel).' or "The game's typing line again.")
    elseif rest == 'typing clear' then
        cfg.input_clear = not cfg.input_clear
        save()
        say(cfg.input_clear and 'Typing bar see-through.' or "Typing bar: the game's own look again.")
    elseif rest == 'typing tab' then
        cfg.input_tab = not cfg.input_tab
        save()
        say(cfg.input_tab and 'The Say / Party / Linkshell tab shows over the typing bar.' or 'The Say / Party / Linkshell tab is hidden.')
    elseif rest == 'typing' then
        cfg.input_dock = not cfg.input_dock
        save()
        say(cfg.input_dock and 'The typing line opens inside the chat.' or 'The typing line is back where you had it.')
    elseif rest == 'clock' then
        cfg.compass_dock = not cfg.compass_dock
        save()
        say(cfg.compass_dock and 'Clock kept above the chat.' or 'Clock back where you had it.')
    elseif rest == 'chat reset' then
        cfg.chat_x, cfg.chat_y, cfg.chat_w, cfg.chat_h, cfg.combat_w = -1, -1, DEFAULTS.chat_w, DEFAULTS.chat_h, DEFAULTS.combat_w
        save()
        say('Chat back to its first place and size.')
    elseif rest:match('^theme') then
        local want = rest:match('^theme%s+(.+)$')
        if want == nil or want == 'next' then
            cfg.theme = L.next_theme(cfg.theme or 'crystal', 1)
        else
            local found
            for _, t in ipairs(L.THEMES) do
                if t.id == want:lower() or t.name:lower() == want:lower() then found = t.id end
            end
            if not found then
                local names = {}
                for _, t in ipairs(L.THEMES) do names[#names + 1] = t.id end
                say('Themes: ' .. table.concat(names, ', ') .. '   (now: ' .. tostring(cfg.theme) .. ')')
                return true
            end
            cfg.theme = found
        end
        apply_theme()
        save()
        say('Theme: ' .. L.theme_name(cfg.theme) .. '.')
    elseif rest == 'party' then
        cfg.party_list = not cfg.party_list
        save()
        say(cfg.party_list and 'Omni Core party list (the game\'s hidden).' or "The game's party list again.")
    elseif rest == 'castbar' then
        cfg.hide_castbar = (cfg.hide_castbar == false)
        save()
        local fn = cfg.hide_castbar and vana.gameui.hide or vana.gameui.show
        local ok, r = pcall(fn, 'castbar')
        if not ok or r == false then pcall(fn, 'casttime') end
        say(cfg.hide_castbar and "The game's casting bar hidden." or "The game's casting bar back.")
    elseif rest == 'menubg' then
        cfg.window_bg = (cfg.window_bg == false)
        save()
        say(cfg.window_bg and "The game's menus in the theme's colours." or "The game's own menu colours again.")
    elseif rest == 'tpbox' then
        cfg.hide_hpgauge = (cfg.hide_hpgauge == false)
        save()
        say(cfg.hide_hpgauge and "The game's TP box hidden." or "The game's TP box back.")
    elseif rest == 'timers' then
        cfg.show_timers = (cfg.show_timers == false)
        save()
        say(cfg.show_timers and 'Recast timers in the top left.' or 'Recast timers off.')
    elseif rest == 'strip' then
        cfg.show_strip = (cfg.show_strip == false)
        save()
        pcall(cfg.show_strip and vana.gameui.hide or vana.gameui.show, 'status_icons')
        say(cfg.show_strip and 'Buffs and target bar under the bar.' or 'Buffs and target bar off.')
    elseif rest == 'mobinfo' then
        cfg.mobinfo = not cfg.mobinfo
        save()
        say(cfg.mobinfo and 'Mob info under the target window.' or 'Mob info off.')
    elseif rest == 'tools' or rest:match('^tools%s') then
        local which = rest:match('^tools%s+(.+)$')
        if which then
            local t, sub = Tools.find(which)
            if t then Tools.goto_tool(cfg, t, sub) save() Tools.open = true else say('No tool called ' .. which .. '.') end
        else
            Tools.open = not Tools.open
        end
    elseif rest == 'target' then
        cfg.target_dock = not cfg.target_dock
        save()
        say(cfg.target_dock and 'Target window: above Gear & Bags.' or 'Target window: where you had it.')
    elseif rest == 'party info' then
        local okh, who = pcall(vana.gameui.hidden, 'party_list')
        say('party_list hidden by: ' .. tostring(okh and who or ('error ' .. tostring(who))))
        local okc, v = pcall(vana.config.get, 'client', 'party.hide')
        say('[client] party.hide = ' .. tostring(okc and v or '?') .. '   party_hidden = ' .. tostring(party_hidden))
        local okw, list = pcall(vana.gameui.windows)
        if okw and type(list) == 'table' then
            local names = {}
            for k, w_ in pairs(list) do names[#names + 1] = type(w_) == 'string' and w_ or tostring(type(w_) == 'table' and (w_.name or w_[1]) or k) end
            say('windows up: ' .. table.concat(names, ', '))
        end
    elseif rest == 'party reset' then
        cfg.party_x, cfg.party_y = -1, -1
        save()
        say('Party list back in the bottom-right corner.')
    elseif rest == 'buffs' then
        cfg.party_buffs = not cfg.party_buffs
        save()
        say(cfg.party_buffs and 'Buffs and debuffs beside the party list.' or 'Party buffs off.')
    elseif rest == 'gear dock' then
        cfg.gear_dock, cfg.gear_shown = true, true
        save()
        say('Gear & Bags: beside the chat, the same height.')
    elseif rest == 'gear' then
        cfg.gear_shown = not cfg.gear_shown
        save()
        say(cfg.gear_shown and 'Gear & Bags shown.' or 'Gear & Bags hidden.')
    elseif rest == 'gil reset' then
        G.reset_gil()
        say('Gil tracker started again.')
    elseif rest == 'day' then
        local h, m, wd = B.vana_time()
        say(string.format("Vana'diel: %s %02d:%02d", L.DAYS[wd + 1][1], h, m))
    else
        say('/oc  |  /oc full  |  /oc helpbar  |  /oc chat  |  /oc chat reset  |  /oc compass  |  /oc compass edit  |  /oc clock  |  /oc gear  |  /oc gil reset  |  /oc lock  |  /oc reset  |  /oc hide  |  /oc show')
    end
    return true
end)

local function migrate()
    if (cfg.chat_v or 0) < 1 then
        cfg.chat_x, cfg.chat_y, cfg.chat_v = -1, -1, 1
        save()
    end
    if (cfg.chat_v or 0) < 3 then
        -- 0.8.7: the compass smaller, at the left above the battle log (the author)
        cfg.compass_size, cfg.compass_left, cfg.compass_x, cfg.compass_y = 150, true, -1, -1
        cfg.compass_mobs = true
    end
    if (cfg.chat_v or 0) < 2 then
        -- 0.8.1: the typing line black with white text (the author: safer than see-through)
        cfg.input_look, cfg.input_clear, cfg.typing_color, cfg.chat_v = 'black', true, 'white', 2
        save()
    end
    if (cfg.chat_v or 0) < 3 then cfg.chat_v = 3 save() end
    if (cfg.chat_v or 0) < 5 then
        -- 0.9.5: fewer lines on show (the author)
        if (cfg.chat_h or 200) > 130 then cfg.chat_h = 130 end
    end
    if (cfg.chat_v or 0) < 4 then
        -- 0.9.0: map and compass off for now (the author will redo the map)
        cfg.compass_off, cfg.chat_v = true, 4
        save()
    end
    if (cfg.chat_v or 0) < 5 then cfg.chat_v = 5 save() end
    if (cfg.chat_v or 0) < 6 then cfg.gear_dock, cfg.chat_v = true, 6 save() end
    if cfg.chat_style == 'game' then cfg.chat_shown = false end
    -- 1.3.24 (the author, 28 Nov: "take all the pop up menus back to default and we can start again"): the game's menus and
    -- windows as the game draws them (Omni Core's window look and button look off, once; /oc windows turns it back on).
    -- The trust job badges off too - FancyTrusts already does them (trust_jobs = true brings Omni Core's back).
    if not cfg.menus_reset_1324 then
        cfg.menus_reset_1324 = true
        cfg.window_look = false
        cfg.trust_jobs = false
        save()
    end
    if (cfg.chat_v or 0) < 11 and (cfg.chat_v or 0) >= 10 then
        -- 1.3.0 (the author, 27 Nov: the game's own chat, restyled - it types and scrolls like the game because it IS the game's)
        cfg.chat_style, cfg.chat_shown, cfg.chat_v = 'game', false, 11
        save()
    end
    if (cfg.chat_v or 0) < 10 then
        -- 0.12.1: the map smaller, on the right just above half way (the author)
        cfg.compass_x, cfg.compass_y, cfg.compass_size, cfg.chat_v = 1828, 470, 160, 10
        cfg.compass_off, cfg.fancy_compass, cfg.compass_marks, cfg.compass_mobs, cfg.map_dock = false, true, false, false, false
        save()
    end
    if (cfg.chat_v or 0) < 9 then
        -- 0.10.8: the ring smaller, centred on the map, both lower (the author)
        cfg.compass_x, cfg.compass_y, cfg.compass_size, cfg.chat_v = 131, 815, 200, 9
        cfg.compass_off, cfg.fancy_compass, cfg.compass_marks, cfg.compass_mobs = false, true, false, false
        save()
    end
    if (cfg.chat_v or 0) < 8 then
        -- 0.10.7: the ring over the map's edge (the author: overlapping, a little right)
        cfg.compass_x, cfg.compass_y, cfg.compass_size, cfg.chat_v = 115, 740, 228, 8
        cfg.compass_off, cfg.fancy_compass, cfg.compass_marks, cfg.compass_mobs = false, true, false, false
        save()
    end
    if (cfg.chat_v or 0) < 7 then
        -- 0.10.5: the compass ring around the round minimap at the bottom left (the author)
        cfg.compass_off, cfg.fancy_compass = false, true
        cfg.compass_x, cfg.compass_y, cfg.compass_size = 91, 828, 196
        cfg.compass_marks, cfg.compass_mobs, cfg.chat_v = false, false, 7
        save()
    end
    -- 1.3.30: the public version keeps the game's own compass (minimap) - it was hidden out of the box with nothing in its
    -- place (the author's own setup). Once, for anyone who already has it hidden; /oc compass still turns the ring on.
    if not cfg.compass_public_1330 then
        cfg.compass_public_1330 = true
        local okA, A = pcall(require, 'oc_ashim')
        if not (okA and A.private and A.private()) then
            cfg.compass_off, cfg.fancy_compass = false, false
            local prev = cfg.compass_hide_prev
            pcall(vana.config.set, 'client', 'compass.hide', (prev ~= '' and prev ~= '-') and prev or nil)
            cfg.compass_hide_prev = ''
        end
        save()
    end
end

vana.events.on('load', function ()
    -- the game's own windows (the typing line in the chat's slot) drawn over Omni Core's where they meet
    pcall(function (...) return vana.ui.game_on_top(...) end, true)
    fill_defaults()
    migrate()
    apply_theme()
    apply_helpbar()
    -- the game's own "Casting Time" bar (window casttime) hidden: the author will make his own (/oc castbar brings it back)
    -- (0.19.1: as the element 'castbar' - hiding the window by its name left an empty grey box; the name only if the
    -- element isn't known)
    -- the game's own buff icons at the top left: hidden - they're on Omni Core's bar (/oc strip)
    if cfg.show_strip ~= false then pcall(vana.gameui.hide, 'status_icons') end
    if cfg.hide_castbar ~= false then
        local ok, r = pcall(vana.gameui.hide, 'castbar')
        if not ok or r == false then pcall(vana.gameui.hide, 'casttime') end
    end
    say('v' .. addon.version .. ' loaded. Click OMNI on the bar (or type /oc) for settings.')
    H.run('the startup check', H.check, addon.version)
    H.run('updates', Upd.setup, cfg)
    H.run('the daily backup', H.backup)
end)

vana.events.on('login', function ()
    H.run('the daily backup', H.backup)
    fill_defaults() -- a per-character store reloads on a character switch
    apply_theme()
    migrate()
    apply_helpbar()
end)

vana.events.on('unload', function ()
    pcall(function () local Tj = package.loaded['oc_trustjobs'] if Tj and Tj.release then Tj.release() end end)
    G.release() -- the item icon textures
    U.release() -- the status icon textures
    if party_hidden then
        for _, el in ipairs({ 'party_list', 'partywin', 'prty1', 'alliance_lists', 'raid1', 'raid2' }) do pcall(vana.gameui.show, el) end
        party_hidden = false
    end
    Y.release() -- the job icon textures
    restore_helpbar() -- the game's help bar back as the player had it
    Ch.release()      -- the game's chat back, the log file closed
    undock()          -- the compass and clock back where the player had them
    if compass_hidden then
        local prev = cfg.compass_hide_prev
        if prev ~= '' then pcall(vana.config.set, 'client', 'compass.hide', prev ~= '-' and prev or nil) end
        cfg.compass_hide_prev = ''
        compass_hidden = false
        save()
    end
end)

-- every line coming into the chat log (kept even while the chat is off, so turning it on shows what came before)
vana.events.on('packet_in', function (e)
    if type(e) == 'table' and e.id and type(e.data) == 'string' then
        pcall(B.packet, false, #e.data)
        if Strip.on_packet then pcall(Strip.on_packet, e.id, e.data) end
        if Tools.on_packet(e.id, e.data) then e.blocked = true return true end
    end
end)

vana.events.on('packet_out', function (e)
    if type(e) == 'table' and e.id and type(e.data) == 'string' then
        pcall(B.packet, true, #e.data)
        Tools.on_packet_out(e.id, e.data)
    end
end)

-- 0.19.17: lines written to the chat from inside Omni Core (Happy Translate's translated lines, put back with
-- AddChatMessage -> vana.chat.write) don't come back through text_in to the addon that wrote them, so they never
-- reached Omni Core's chat. Each write is added to it here; if the game does hand it back, that copy is skipped.
local written = {}
do
    local chat = vana.chat
    local real_write = chat and chat.write
    if real_write and not chat.__oc_wrapped then
        local okw = pcall(function () chat.write = function (text, mode, ...)
            local r = { real_write(text, mode, ...) }
            if type(text) == 'string' then
                written[text] = os.clock()
                local ok, err = pcall(Ch.add, cfg, tonumber(mode) or 1, text, true)
                if not ok then H.note('the chat (a line written)', err) end
            end
            return (unpack or table.unpack)(r)
        end end)
        if okw then pcall(function () chat.__oc_wrapped = real_write end) end
    end
end

vana.events.on('text_in', function (e)
    if type(e.message) == 'string' and written[e.message] then
        local at = written[e.message]
        written[e.message] = nil
        if os.clock() - at < 5 then return end
    end
    -- the tools first (cleaned, one line; and the raw line): one can keep a line out of chat (Sky's !pops answer)
    if type(e.message) == 'string' then
        local okc, clean = pcall(Ch.clean, e.message)
        if okc and clean and Tools.on_text((e.mode or 0) % 256, clean, e.message) then
            e.blocked = true
            return true
        end
    end
    -- (1.3.0: with the game's own chat, the lines you asked not to see are kept out of it)
    if cfg.chat_style == 'game' and type(e.message) == 'string' then
        local okh, hide = pcall(Ch.hidden, cfg, e.message)
        if okh and hide then e.blocked = true else Ch.st.used_at = os.clock() end
        -- (1.3.14: battle lines short, others' plain attacks kept out)
        if not e.blocked then
            local okb, took = pcall(Ch.game_battle, cfg, e.mode or 0, e.message)
            if okb and took then e.blocked = true end
        end
    end
    local ok, err = pcall(Ch.add, cfg, e.mode or 0, e.message)
    if not ok then H.note('the chat (a line coming in)', err) end
end)

-- the game's chat line opening and closing: the chat opens its typing slot
vana.events.on('chat_input_open', function () Ch.st.typing = true Ch.st.used_at = os.clock() end)
vana.events.on('chat_input_close', function () Ch.st.typing = false Ch.st.typed_mode = nil end)

-- a line you sent: the channel you're on (for the typing bar's colour)
vana.events.on('text_out', function (e)
    pcall(Ch.sent, e and e.mode)
end)

-- a channel picked in the game's Chat menu (the action menu's Chat > Say / Tell / Party / Linkshell...)
vana.events.on('load', function ()
    pcall(vana.gameui.on, '*', 'select', function (e)
        if type(e) == 'table' then pcall(Ch.picked, e.name or e.item) end
    end)
end)
