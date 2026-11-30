# Omni Core

A full HUD and all-in-one toolkit for **Final Fantasy XI on CatsEyeXI**, written for **VanaCore** (not an Ashita addon).

- **The bar** along the top: Vana'diel day, time, weather and moon, your job, XP and XP/hour, HP / MP / TP, gil,
  network and FPS. Buffs (hover for what they do, right-click to cancel) and a target bar with the target's debuffs.
- **Party list** in nine designs, alliance included, with buffs and each member's lot on the treasure pool.
- **Chat and battle log** with colours for who's talking, NPCs, warnings, loot and quest progress; translations inline.
- **Gear & Bags**, compass ring for the minimap, recast timers, a compact treasure pool with Lot / Pass.
- **The drop-down** (chevron on the bar): Abyssea, Sea, Sky, HNMs, Ventures, Dailies, Codex, Quests, Character, Gear,
  Currency, Items, Combat, Tools (SideKick UI, Multisend, Happy Translate, Roll Tracker) and Options.
- **Move & Lock** every box, nine themes.

## Install

1. Download **https://github.com/Happyfists/Omni/archive/refs/heads/omnicore.zip** and unzip it.
2. Inside, copy the `omnicore` folder into `Vanacore\addons\vanacore\` (so you have `Vanacore\addons\vanacore\omnicore\omnicore.lua`).
3. In game: `/addon load omnicore vanacore` (add it to `Vanacore\scripts\boot.txt` to load it every time).
4. `/oc` opens the settings.

## Updating

In game: **`/oc update`**. It downloads only what changed, never your settings or saved data, then reloads Omni Core.
Omni Core also checks quietly when it loads and tells you in the chat when there's a new version.

- `/oc update check` - only check
- `/oc update off` / `on` - stop / start the check when it loads
- `/oc update repo <owner/name>` - update from a different repo (a fork)

## Commands

`/oc` settings - `/oc tools <name>` open a page - `/oc lock` / `unlock` every box - `/oc theme <name>` - `/oc reset` -
`/oc timers`, `/oc strip`, `/oc mobinfo`, `/oc castbar` - `/oc update` - `/oc grid` (map square under the compass) -
`/oc adeptus`

## If something goes wrong

- A part that breaks doesn't take the rest with it: Omni Core says so once in the chat and carries on.
- **`/oc report`** writes `report.txt` beside Omni Core: the versions, what's loaded and the errors this session. Send
  that file with your bug report.
- **Backups:** your settings (every character), Omni Core's saved files and the bundled addons' settings are copied
  once a day to `Vanacore\settings\addons\omnicore\_backups\`; the last 7 are kept. `/oc backups` lists them,
  `/oc restore <date>` puts one back (what you had is backed up first), `/oc backup` makes one now.
- Omni Core gone after a restart? `/addon load omnicore`, then **`/oc boot`** adds it to `boot.txt`.

## Happy Pops and Ventures

Happy Pops (HNMs): type in the ToD with **Add ToD** (or `/oc pops add <hnm> 21:35`) and every window is worked out
from it. The Ventures page shows the server's report when you type `/say !ventures`.

## Licence

Omni Core's own code: MIT (see `LICENSE`). It carries other people's work under their own licences - see
`THIRD_PARTY_NOTICES.md`.

## For whoever makes a release

Change `addon.version` in your own `omnicore.lua` (and add a line at the top saying what changed - players see it
after `/oc update`), run `powershell -ExecutionPolicy Bypass -File tools\release.ps1` (it copies the code from your
own Omni Core with your names taken out, the pictures and sounds from your omni addon, and writes `manifest.json`),
then commit and push. Players get it with `/oc update`.