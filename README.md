<div align="center">

# Data Center Tycoon Mods

**Seven Lua mods for [Data Center Tycoon](https://store.steampowered.com/app/5458740/) on top of UE4SS and the DCT ModKit.**
See *why* your cloud SLAs break, fit more cables into your server room, let power distributors carry more, give UPS units a bigger capacity, run faster, answer poaching offers automatically, and connect up to 96 racks to one fiber cabinet.

![UE4SS 4.0.0](https://img.shields.io/badge/UE4SS-4.0.0-2b6cb0)
![DCT ModKit 0.2.1 / 0.6.0](https://img.shields.io/badge/DCT%20ModKit-0.2.1%20%2F%200.6.0-2f855a)
![Unreal Engine 5.8](https://img.shields.io/badge/Unreal%20Engine-5.8-555)
![License: MIT](https://img.shields.io/badge/license-MIT-yellow)

*Unofficial mods for Data Center Tycoon. Not verified by the developer.*

[Mods](#mods) · [Install](#installation) · [Co-op](#co-op) · [Compatibility](#compatibility) · [Known limits](#known-limits) · [Problems?](#reporting-problems) · [Uninstall](#uninstall) · [Changelog](CHANGELOG.md) · [Deutsch](#deutsch)

</div>

<p align="center">
  <img src="screenshots/cable-management-tower.jpg" alt="Two floor cable shelves stacked on top of each other, with cables on both the lower and the upper shelf" width="100%">
  <br><sub><b>Cable Management:</b> two floor shelves stacked, cables on both levels (game UI in German)</sub>
</p>

## Mods

| Mod | What it does | Changes game values? | Co-op |
|---|---|---|---|
| [**SLA Diagnose**](SlaDiagnose/) `1.0.4` | Explains in game *why* a cloud customer's SLA is at risk or broken, plus a full report on <kbd>F6</kbd>. | No, read-only | Works as host and as guest |
| [**Cable Management**](CableManagement/) `1.1.0` | More cables per shelf, floor shelves stackable 2 high, <kbd>Page Up</kbd>/<kbd>Page Down</kbd> moves a cable to the upper/lower shelf. | Yes | Host, guests should have it too |
| [**Power Strip Plus**](PowerStripPlus/) `1.2.0` | Power distributors carry more: the largest size takes 1200 kW instead of 400 kW, every size adjustable. Optional: up to 10 inputs on power, MV and HV combiners, higher transformer and substation limits. | Yes | Host, guests should have it too |
| [**Big UPS**](BigUPS/) `1.1.0` | The two UPS types get a bigger capacity value (40 / 150 kW instead of 8 / 30 kW, so the battery lasts longer under the same load) and a higher charge power. | Yes | Host, guests should have it too |
| [**Fast Feet**](FastFeet/) `1.1.0` | Your own character walks and sprints faster, x1.5 by default (x1.0 to x2.0), <kbd>F8</kbd> switches it on and off. | Yes, your own movement speed | Host; guests optional (`coop_guests`) |
| [**Auto Counteroffer**](AutoCounter/) `1.0.1` | Answers a rival company's poaching offer with the game's own counteroffer (+25 % salary each time), so you do not have to click the banner within 90 seconds. | Yes, salaries (the game's own counteroffer) | Host only |
| [**Fiber Cabinet**](GlasfaserSchrank/) `2.1.0` | A network cabinet that is a real rack of the game: install a power supply, an uplink module and up to six port modules (8, 12 or 16 sockets) in the game's rack menu, up to 96 sockets. | Adds a buildable and five parts | Everybody needs it |

### SLA Diagnose

Stop guessing why a contract fails. The mod watches your cloud contracts and racks and tells you the cause.

- **Toasts in game** (the game's own notification system):
  - a cloud rack went down or is throttled, with cause and device, e.g. *"Mainframe 09: rack cooling loop needs service – delivers 63 %"*
  - a rack is fully back (with how long it was out)
  - a checkpoint was lost (how much training progress must be redone)
  - SLA at risk / breached / contract terminated, with the main cause
- **<kbd>F6</kbd> report** on all running contracts and those finished in this session (toasts + UE4SS console + a text file in `SlaDiagnose/reports/`): availability vs. target, allowed and used downtime seconds, time left, every rack with its delivery share, downtime causes in seconds, game warnings (marked when they affect a cloud rack).
- **Read-only:** never writes game values or your save.
- English and German (follows the game language).

→ [Full description, settings, how the game computes SLAs](SlaDiagnose/README.md)

### Cable Management

- **More cables per shelf** (cable and pipe shelves, floor and wall): cable lane per shelf cell 20 → 25 cm and no gap between cables (0.4 → 0 cm). Computed from the game values: power about 6 → 8, pipes 3 → 4 per 25 cm cell and level (+33 %).
- **Stackable floor shelves** (cable shelf and pipe shelf, also the 25 cm ones): one on top of another, **at most 2 high**.
- **Cables on the upper shelf:** look at a cable on a stack and press <kbd>Page Up</kbd> to put that cable segment on the upper shelf, <kbd>Page Down</kbd> to put it back on the lower one. The game itself only routes cables on the lower shelf.
- Hints in English and German.

→ [Full description, measurements, settings](CableManagement/README.md)

### Power Strip Plus

- **More power per distributor:** the game limits a distributor by its size (20 / 50 / 200 / 400 kW). The mod raises size 4 to **1200 kW**; all four sizes are adjustable (20–4000 kW, never below the game's value).
- **Same table for all distributors:** the game uses these limits for every kind of distributor, so network switches of the same size get the new value too (measured), probably coolant and water manifolds as well.
- Checked in game: the distributor shows the new limit, and the overload warning moves with it. The distributor limits are not written to your save.
- **Combiners (1.1.0, optional):** power, MV and HV combiners get up to **10 inputs** instead of 5 (default 5). Inputs 6 and 7 sit on the two ends, 8–10 at the back. The game counts them, shows them on the combiner's screen and keeps their cables in the save. Without the mod, cables on inputs 6–10 are unplugged when the save loads.
- **Transformers (1.1.0, optional):** limits of the 50 kW and 160 kW transformers and the substation adjustable up to 10 times the game's value (default = game). In the game code a combiner has no kW limit of its own (in game only tested without load), so the transformer behind it is the bottleneck.
- **Version 1.1.0 needs DCT ModKit 0.6.0 or newer: update the ModKit first** (DCT Launcher: *Update ModKit*). With an older ModKit the mod does not load, and distributors fall back to 400 kW.
- Settings window in the DCT Launcher 0.3.0 or newer.

→ [Full description, measurements, settings](PowerStripPlus/README.md)

### Big UPS

- **Bigger capacity:** the UPS 8 kW gets a capacity value of **40 kW**, the UPS 30 kW **150 kW** (adjustable up to 10 times the game's value). Measured in game: the battery's discharge is divided by this value, so the same load empties the battery **5 times slower**.
- **Faster charging:** the charge power is multiplied by a factor, default x5. Measured: this charges only about **2.5 times as fast**.
- **Not changed:** backup time and battery wear.
- **Also measured:** with 11.8 kW (more than the game's 8 kW) the small UPS ran on battery without an overload warning, switched itself off at a charge of about 0.0045 after 168 s, and the generator behind it was then overloaded.
- **Not measured yet:** whether the capacity value is also the overload limit of the UPS (not compared with the game's 8 kW), that the values survive saving and loading, co-op, and the large UPS under a real load.

 [Full description, measurements, settings](BigUPS/README.md)

### Auto Counteroffer

- **What it does:** a poaching offer from a rival company gets the game's own counteroffer at once, as if you had pressed the banner's button. One second later it tells you who stays and the new salary.
- **What it costs:** the game's raise, **+25 % salary every time**, for good. Every offer gets the counteroffer (no limit, no choice of employees). Switch it off with the setting or <kbd>F9</kbd> if you want to decide yourself.
- **Measured:** the answer call, its effect on salary and mood, and the mod answering a test offer within 2 seconds. **Not measured:** the game's own offers (none came in during the test, the test offers were written by a script), a refused counteroffer, and co-op.

 [Full description, settings](AutoCounter/README.md)

### Fast Feet

- **Faster on foot:** your own character's walking and sprinting speed is multiplied by a factor. Default **x1.5** (walking 160 → 240 cm/s, sprinting 400 → 600 cm/s), adjustable from x1.0 to x2.0. The drink boost (coffee) stacks on top.
- **Only your own character** (guests only with `coop_guests`). Nothing is written to your save; switching off puts the game's values back.
- <kbd>F8</kbd> switches the mod on and off while playing (to compare). Settings window in the DCT Launcher 0.3.0 or newer.
- **Co-op:** as host it is on by default, so you are faster than your guests. The setting `coop_host` = `false` limits it to the times nobody else is in your game; `coop_guests` = `true` lets guests with the mod run as fast as you.

→ [Full description, how it works, settings](FastFeet/README.md)

### Fiber Cabinet

<p align="center">
  <img src="screenshots/fiber-cabinet-overview.jpg" alt="A Fiber Cabinet with six port modules and a power supply between storage racks; its screen shows Running" width="100%">
  <br><sub><b>Fiber Cabinet:</b> six port modules, 96 sockets (game UI in English)</sub>
</p>

- **A real rack of the game** (a copy of the storage array): build it empty in the tab *Cable management* (15,000 $, level 5), then open the game's own rack menu with <kbd>E</kbd> and install a power supply, an uplink module and up to six port modules, like drives.
- **Port modules** with 8, 12 or 16 sockets on their front, up to **96 sockets** per cabinet, for racks or switches. **Uplink modules** 1G and 10G set how many racks the cabinet carries (capacity class 2 or 3 of the game's switch table).
- **Like any rack:** the uplink goes into the cabinet's network socket, <kbd>G</kbd> moves it with all cables, holding <kbd>X</kbd> sells it with its contents for the full price. Without power, power supply or uplink module, everything behind it shows *No Network*.
- **Before removing the mod, turn on the removal switch** (`remove_all`): it sells every cabinet with its contents. Without it, a save loaded without the mod loses its cabinets without money back.
- Needs **DCT ModKit 0.6.0 or newer**. Self-check in `UE4SS.log`. English and German.

→ [Full description, parts, limits, settings](GlasfaserSchrank/README.md)

## Requirements

| | Version | Where |
|---|---|---|
| Data Center Tycoon | Steam | [Store page](https://store.steampowered.com/app/5458740/) |
| UE4SS | **4.0.0** (first version with UE 5.8 support) | [RE-UE4SS v4.0.0 release](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0) |
| DCT ModKit | **0.2.1** or newer (by MajinBarx); **0.6.0** or newer for Power Strip Plus 1.1.0 and Fiber Cabinet; tested with 0.6.1 | [DCT ModKit v0.2.1 release](https://github.com/MajinBarx/DCTModKit/releases/tag/v0.2.1) · [v0.6.0 release](https://github.com/MajinBarx/DCTModKit/releases/tag/v0.6.0) |

SLA Diagnose and Cable Management declare `min_modkit 0.1.0`; they were developed with ModKit 0.2.0, versions 1.0.3 were tested with 0.6.1. Fast Feet declares `min_modkit 0.2.1` and was tested with 0.2.1; with 0.6.1 it loads and changes the speed (log). **Power Strip Plus 1.1.0 needs DCT ModKit 0.6.0** (`min_modkit 0.6.0`, it uses `DCT.on_begin_play`) and was tested with 0.6.0. **Fiber Cabinet 2.0.0 needs DCT ModKit 0.6.0** (`min_modkit 0.6.0`: buildables, extra outputs, `DCT.on_begin_play`) and was tested with 0.6.1 and 0.8.1.

## Installation

> [!IMPORTANT]
> **Back up your saves first.** They are in `%LOCALAPPDATA%\AITycoon\Saved\SaveGames`.

1. **Install UE4SS and the DCT ModKit** as described in the [ModKit README](https://github.com/MajinBarx/DCTModKit#installation).
   When it works, `ue4ss\UE4SS.log` (next to the game's `.exe` in `AITycoon\Binaries\Win64`) shows `[DCTModKit] ready`.
2. **Download this repository:** green **Code** button → **Download ZIP**, then extract it.
3. **Copy the mod folders** you want (`SlaDiagnose`, `CableManagement`, `PowerStripPlus`, `BigUPS`, `FastFeet`, `GlasfaserSchrank`) into the `DCTMods` folder of your game:
   ```
   DataCenter Tycoon/
     DCTMods/
       SlaDiagnose/
       CableManagement/
       PowerStripPlus/
       BigUPS/
       FastFeet/
       GlasfaserSchrank/
   ```
   Your game folder: Steam → right-click the game → **Manage** → **Browse local files**.
4. **Start the game.** `UE4SS.log` now shows lines like `[DCTModKit] loaded SlaDiagnose 1.0.4`.

Each mod has a `config.json` with its settings, explained in the mod's README. It is optional: without it, the mods use the same values.

## Co-op

The host always decides; a guest's own settings are never used. **None of this is tested with real players yet**: it is
checked with simulated players only (see [tests](tests/README.md)). Everybody should use the **same version** of a mod.

| Mod | Host | Guests | In co-op |
|---|---|---|---|
| SLA Diagnose | optional | optional | `any`. Read-only. As a guest it shows what your own game knows about the contracts (the host sends the cloud data). |
| Cable Management | needs it | should have it | `any`. **Changes game values for everyone in the session.** Guests with the mod use the host's lane width and stacking rules; without it they probably cannot stack and see lifted cables at about 1 m. Only the host moves cables with <kbd>Page Up</kbd>/<kbd>Page Down</kbd>. |
| Power Strip Plus | needs it | should have it | `any`. **Changes game values for everyone in the session.** Guests with the mod see the host's limits and the extra combiner inputs in their places; without it they may see the game's limits. |
| Big UPS | needs it | should have it | `any`. **Changes game values for everyone in the session.** Guests with the mod see the host's capacity; without it they may see the game's. |
| Fast Feet | needs it | only with `coop_guests` | `any`. By default only the host is faster (`coop_host` = `false`: only while nobody else is in your game). With `coop_guests` = `true` guests run as fast as the host, and then **every** guest needs the mod. |
| Auto Counteroffer | needs it | no | `host_only`. Answers for the whole company with the game's counteroffer. |
| Fiber Cabinet | needs it | **need it** | `any`. The host runs the cabinets, a guest's mod only sets the look and the sockets on that PC. |

Tell your co-op players before you use mods that change values for everyone. How guests get the host's settings: the host's
mod keeps one text entry in a list the game sends to every player (and saves). Single player saves never get it, and the
game keeps names it does not know, so saves still work without the mods. If the host removes such a mod, the entry stays in
the save, and a guest who still has the mod would keep using it: remove the mod on every PC.

## Compatibility

- Developed and tested on **12–14 December 2026** with the Steam build of those days, **UE4SS 4.0.0** and **DCT ModKit 0.2.0 / 0.2.1**. Power Strip Plus 1.1.0: tested on **15 December 2026** with game build 27393617 and **DCT ModKit 0.6.0**.
- **16 December 2026**, game build 27393617, **DCT ModKit 0.6.1**: SLA Diagnose 1.0.3 and Cable Management 1.0.3 tested in game; Power Strip Plus 1.1.0 and Fast Feet 1.0.0 load and set their values (`UE4SS.log`).
- **16 December 2026**, game build 27393617: Fiber Cabinet 2.0.0 tested in game with **DCT ModKit 0.6.1**, and again with **DCT ModKit 0.8.1** (single player).
- **17 December 2026**, game build 27393617, **DCT ModKit 0.8.2**: Big UPS 1.0.0 tested in game (single player), see its README for what was measured and what was not.
- **17 December 2026**, game build 27393617, **DCT ModKit 0.8.3**: Auto Counteroffer 1.0.0 tested in game (single player) with test offers, see its README for what was measured and what was not.
- The co-op versions of 25 December 2026 (see the [changelog](CHANGELOG.md)) were checked **outside the game only**, with simulated players; they have not been run in the game yet.
- The game is brand new (released 10 December 2026). A game update can change the values and classes these mods rely on. If something breaks after an update, see [Reporting problems](#reporting-problems).

## Known limits

The full, honest lists are in each mod's README. The most important ones:

**Cable Management**

- **Removing the upper shelf of a stack:** the game drops *all* cables of that spot onto the floor, including those on the lower shelf, and the lower shelf counts as "not there" for cables. **Fix: save once and reload**, then the game uses the lower shelf again (checked in game). The dropped cables have to be laid again (cable tool, hold <kbd>Q</kbd> = automatic route).
- Re-planning a cable (cable tool, moving corners, automatic route) can bring an upper cable back down. Just press <kbd>Page Up</kbd> again.
- At most 2 shelves per stack: the game can only draw cables on the lowest and the top shelf of a stack.
- The "more cables" value is computed from the game values, not measured up to the limit.
- 40 cm lanes looked fine but crashed the game shortly after, so the mod uses 25 cm.
- Co-op not tested with real players.

**SLA Diagnose**

- As a co-op guest it only knows what the host sends to your game.

**Power Strip Plus**

- The new limits also apply to network switches (and probably coolant and water manifolds) of the same size: the game uses one table for all distributors.
- Not tested with a real load above 400 kW on one distributor (the test save had at most 157 kW); the game took the new value at once and showed it.
- Without the mod, distributors carrying more than the game's limit are overloaded again and hold racks back.
- Extra combiner inputs (1.1.0): leave room at the ends and behind a combiner, or the cable finds no way there. Without the mod (or with fewer inputs) cables on inputs 6–10 are unplugged when the save loads; tested in game, no crash.
- Transformer limits (1.1.0) were measured by the power a transformer offers, not under a real load; the 160 kW transformer and the substation were not built in the test.
- With more than 5 combiner inputs the mod listens to a call the game makes for every distributor on every build, also while a save loads. Only tested in a small save; large saves may load more slowly.
- Co-op not tested with real players.

**Auto Counteroffer**

- Tested only with offers written into the game's offer field by a script; no real offer came in during the test. A refused counteroffer (for example with too little money) and co-op were not tested. Every offer gets the counteroffer, so salaries grow by 25 % each time.

**Big UPS**

- Charging is not x5 faster: x5 charge power measured about x2.5, and the exact formula is unknown (two points).
- Whether the capacity value is also the UPS's overload limit (not compared with the game's 8 kW), and saving and loading, were not measured yet. The large UPS was only read, not tested under a load.
- With an empty battery the UPS switches itself off at a charge of about 0.0045 and does not charge while the load is bigger than the input gives.
- The game's backup time and battery wear are unchanged. Co-op not tested with real players.

**Fast Feet**

- Tested in single player only: the log shows walking 160 → 240 and sprinting 400 → 600 cm/s at x1.5, and <kbd>F8</kbd> puts the game's values back.
- Not tested in co-op. The check "is somebody else in my game" (`coop_host` = `false`) is measured in single player only; with a real guest it should say yes, but that has not been seen.
- How the walking animation looks at high factors is not checked.
- <kbd>F8</kbd> is the default key because F10 opens the UE4SS console.

**Fiber Cabinet**

- **Without the mod the cabinets are gone:** a save loaded without it loses its cabinets, modules and power supplies without money back, and the racks behind them lose their network. Turn on the removal switch first (see [Uninstall](#uninstall)).
- The modules look like drive sleds, and the rack menu still says *Controller* and *Bay*. The menu's part filter is a workaround: rows may flash for a moment.
- Aiming at a socket, the card shows the game's *Cannot be removed*; holding <kbd>X</kbd> still sells the cabinet. <kbd>G</kbd> and <kbd>X</kbd> at a socket follow the default keys only.
- The cabinet takes one place of its own capacity class.
- Co-op not tested with real players.

**All**

- With DCT ModKit 0.2.0 the ModKit twice found no mods at all at game start; fixed in DCT ModKit 0.2.1. If `UE4SS.log` shows `DCT ModKit ready` without any `loaded …` lines, update the ModKit.

## Uninstall

- **Turn a mod off:** in `DCTMods\load_order.txt` write `-SlaDiagnose`, `-CableManagement`, `-PowerStripPlus`, `-BigUPS`, `-FastFeet` or `-GlasfaserSchrank` (minus in front), restart the game.
- **Fiber Cabinet: turn on the removal switch first.** Set *Removal switch: sell all cabinets* (launcher settings, or `"remove_all": true` in `GlasfaserSchrank\config.json`), load each save that has cabinets, save, quit, then turn the mod off or remove it. Otherwise those saves lose their cabinets without money back. Details in the [Fiber Cabinet README](GlasfaserSchrank/README.md#removing-the-mod-removal-switch).
- **Remove a mod:** delete its folder in `DCTMods`.
- **Without Cable Management, saves still load** (checked on a copy): stacked shelves stay where they are, cables on the lower shelf are normal, cables on the upper shelf keep their points but are drawn at about 1 m height (looks only). Details in the [Cable Management README](CableManagement/README.md#save-without-the-mod).
- Remove UE4SS and the ModKit as described in the [ModKit README](https://github.com/MajinBarx/DCTModKit#installation).

## Reporting problems

- **Game bug?** Turn **all** mods off first (see [Uninstall](#uninstall)). Only if it still happens without mods, report it to the game developer. Bugs caused by mods are not game bugs.
- **Problem with one of these mods?** Open an [issue here](https://github.com/shinobiofgloom/datacenter-tycoon-mods/issues) or post in the **mod-support** channel of the game's Discord. Please add your `UE4SS.log`.

## Disclaimer

These are **unofficial mods** for Data Center Tycoon, **not verified by the developer** and not made or supported by them. The developer allowed showing these mods on the game's Discord and on Steam and linking this repository (12 December 2026). Use them at your own risk and back up your saves.

## Credits

- [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) by the RE-UE4SS team
- [DCT ModKit](https://github.com/MajinBarx/DCTModKit) by MajinBarx (including its native code-patch DLL)
- Idea for Cable Management: Ben2610 from the game's Discord
- Cooperative multiplayer compatibility: [hyperscale1](https://github.com/hyperscale1)

## License

[MIT](LICENSE) © 2026 shinobiofgloom

## Deutsch

Jede Mod hat eine deutsche Anleitung: [SLA Diagnose](SlaDiagnose/README.de.md) · [Cable Management](CableManagement/README.de.md) · [Power Strip Plus](PowerStripPlus/README.de.md) · [Big UPS](BigUPS/README.de.md) · [Auto-Gegenangebot](AutoCounter/README.de.md) · [Fast Feet](FastFeet/README.de.md) · [Glasfaser-Schrank](GlasfaserSchrank/README.de.md).
SLA Diagnose und Cable Management zeigen ihre Hinweise auf Deutsch, wenn das Spiel auf Deutsch läuft.
Inoffizielle Mods, nicht vom Entwickler geprüft. Vor Fehlermeldungen ans Spiel alle Mods ausschalten; Probleme mit diesen Mods bitte als GitHub-Issue oder im Kanal mod-support im Discord des Spiels.
