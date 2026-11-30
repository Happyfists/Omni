# Third-party notices

Omni Core's own code is MIT licensed (LICENSE, Copyright (c) 2026 Happyfists). It also carries other people's work,
each under its own licence, listed here. The full licence texts are in `omnicore/omni/` (the `*_LICENSE` files).

| What | Where | Whose | Licence |
|---|---|---|---|
| SideKick UI's engine | `omnicore/omni_sidekick.lua`, `omnicore/omni/lib/` | Sidekick by Seekey (seekey13) | MIT (`SIDEKICK_LICENSE`) |
| Trove screens (Dailies, Codex, Sea, Profile, Magic, Points, VNM Armor) | `omnicore/omni/trove_host.lua`, `core/`, `plugins/`, `utils/`, `themes/` | Trove by Loxley / Trove Contributors | MIT (`TROVE_LICENSE`) |
| Quests data and pictures | `omnicore/omni/qdata/`, `images/covers/` | FFXI Journal by AndreYMods (AndreWesleyPS) | MIT (`JOURNAL_LICENSE`) |
| AV page | `omnicore/omni/omni_av.lua` | AVHelper by ClutchHawks | MIT (`AVHELPER_LICENSE`) |
| Job pictures | `omnicore/omni/assets/jobs/`, `assets/jobicons.png` | from HXUI (Tirem) | MIT (`HXUI_LICENSE`) |
| Sky map picture | `omnicore/omni/images/sky_map.png` | Remapster project (remapster.com), markers added | CC BY-SA 4.0 (`REMAPSTER_LICENSE`) |
| Craftbook recipes; Atma and Empyrean data | `omnicore/omni/craft_recipes.lua`, `abydata/atma_data.lua`, `abydata/empy_data.lua` | from the LandSandBoat server database | GNU GPL v3 (`GPL-3.0_LICENSE`) - these data files stay under the GPL |
| Records of Eminence objectives (which zone / drop starts which) | `omnicore/oc_roe_data.lua` | from the LandSandBoat server's roe_records.lua and item list | GNU GPL v3 (`omnicore/omni/GPL-3.0_LICENSE`) - this data file stays under the GPL |
| Trusts' jobs | `omnicore/oc_trust_data.lua` | from the LandSandBoat server's mob_pools.sql | GNU GPL v3 (`omnicore/omni/GPL-3.0_LICENSE`) - this data file stays under the GPL |
| Abyssea drop data | `omnicore/omni/abydata/catseye_drops.lua` | from BG-Wiki's CatsEyeXI Content/Abyssea page | BG-Wiki's content licence; credit to BG-Wiki |
| Happy Talks voices | `omnicore/omni/assets/alerts/` | made for omni with the Kokoro text-to-speech model | Kokoro: Apache 2.0 |

**Not included:** the Abyssea NM Pops data (Abyssea Tracker - CatsEyeXI Edition by IntegReady) has no licence to share
it, so that page is hidden in this version. Players who have the data can put it at `omnicore/omni/abydata/abyssea_data.lua`.

**Read from other addons on your PC (not included):** mobdb's monster data for the mob info line (Thorny's mobdb), and
HXUI's job pictures if HXUI is installed.

**Facts first gathered by others (thanks):** the Sparks of Eminence shop list (the 'Sparks' addon - Brax, Sammeh, Towbes,
Winter Solstice); venture bosses and monsters (the 'ventures' addon - Commandobill, Seekey, Phatty - and BG-Wiki); roll
numbers (RollTracker by Daniel_H, Ashita v4 port by sippius / Lumaro); Abyssea message numbers (Abyssea Tracker by
IntegReady). Ideas from easyTH (Arielfy), Pouches (Omnys), the points addon (Shinzaku), metrics, HXUI and chatmon (atom0s).
None of their code is in Omni Core.

- Dynamis drops (`oc_dyna_data.lua`): relic armour zones from the 75-era tables (Horizon wiki's Relic Armor page); CatsEyeXI's GEO / RUN relic, Dynamis 2.0 bosses, NMs, pop items and drops from BG-Wiki's CatsEyeXI Content/Dynamis page. Facts only, written in Omni Core's own form - credit to both wikis.
