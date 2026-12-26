# Changelog

Versions follow `MAJOR.MINOR.PATCH`. Each mod has its own version (see its `mod.json`).

## SLA Diagnose

### 1.0.4 – 2026-12-25

- Co-op guest: no more toasts for all old events of the save right after joining.
- Co-op guest: a rack whose data has not arrived yet shows "no data from the host about this rack" instead of "rack no
  longer exists", and gives no toasts.
- Nothing changes for single player and the host.
- Contributed by [hyperscale1](https://github.com/hyperscale1). Checked with simulated players only, not in the game.

### 1.0.3 – 2026-12-16

- Checked with game build 27393617 and DCT ModKit 0.6.1: the game values the mod reads (contract, rack and supply
  states, field names) are unchanged, so nothing had to change for them.
- Fixed: right after a save loaded, the mod reset its statistics a second time one second later.
- `sample_ms` (only in `config.json`) is now checked: 250–10000 ms. Before, a value that is not a number stopped the
  checks.

### 1.0.2 – 2026-12-13

- Settings list in `mod.json` for the settings window of the DCT Launcher 0.3.0 or newer: language, toasts on/off,
  rack down/up toasts, gap between repeated toasts, report key, contracts shown as toasts, report file.
- Numbers in `config.json` are checked in the mod too: outside the allowed range they are set to the nearest allowed
  value, anything that is not a number falls back to the default (a `WARN` line in `UE4SS.log`).

### 1.0.1 – 2026-12-12

- The <kbd>F6</kbd> report file now also works when the `reports` folder is missing (e.g. a ZIP packed without empty folders): the mod creates it.
- Default language without `config.json` is now `auto` everywhere (game language), like the shipped config.

### 1.0.0 – 2026-12-12

First public release (development versions up to 0.4.0).

- Toasts when a cloud rack goes down or is throttled (cause and device), when it is fully back, when a checkpoint is lost,
  and when an SLA is at risk, breached or the contract is terminated.
- <kbd>F6</kbd> report on all contracts (toasts, UE4SS console, `reports/` file).
- Read-only, works as host and as guest. English and German.

## Cable Management

### 1.1.0 – 2026-12-25

- Co-op: guests with the mod now use the host's lane width, gap and stacking rules, and draw lifted cables on the upper
  shelf. Their own settings are not used. `multiplayer` is now `any`.
- Co-op: the message after removing a shelf from a stack tells a guest that the host has to save and load.
- Moving cables by key stays with the host. Nothing changes for single player.
- Contributed by [hyperscale1](https://github.com/hyperscale1). Checked with simulated players only, not in the game.

### 1.0.4 – 2026-12-17

- Co-op: when another player is in the game, the host gets one notice (toast and log line) per world: guests without
  the mod may see raised cables at about 1 m, and a guest who removes the upper shelf of a stack drops its cables to the
  floor. Not tested with other players yet; the README says so.
- No change to the cable values, stacking or the keys.

### 1.0.3 – 2026-12-16

- Shelves that appear at about the same time are handled together, once. Loading a save while a game runs spawns all
  its shelves; before, every one of them made the mod go through all shelves three times, so the work grew with the
  square of the number of shelves. Measured on 16 Dec 2026 with 26 shelves: 116 ms one by one, 5 ms together (not
  measured in a large save). DCT ModKit 0.5.1 and newer checks every object it finds, which made each pass slower.
- A loaded save now writes one summary line to `UE4SS.log` instead of one line per stacked shelf.
- Fixed: the 1×1 floor shelves have a class name of their own, and the mod did not recognize them. Aiming for stacking
  in build mode, the height limit, moving cables and the warning after removing a shelf now include them. Tested with
  1×1 cable shelves built and stacked by script; not tried by hand.
- README: the "ModKit found no mods" problem was fixed in DCT ModKit 0.2.1.

### 1.0.2 – 2026-12-13

- Settings list in `mod.json` for the settings window of the DCT Launcher 0.3.0 or newer: more cables on/off,
  cable lane width (20–25 cm), gap between cables (0–0.4), stacking on/off, cable lift on/off and its keys, language.
- Limits are also checked in the mod, because `config.json` can be edited by hand: the lane is never wider than 25 cm
  (40 cm crashed the game), `BundleGap` stays within 0–0.4, `max_stack` within 1–2. Corrections are logged as `WARN`.
- Only `ShelfLaneWidth` and `BundleGap` are changed; other keys in `cable_values` are ignored.
- Removed `cable_levers` / `cable_factor` (empty by default): they could multiply any cable value, the lane width too.

### 1.0.1 – 2026-12-12

- `config.json` is now optional: the built-in defaults are the same as the shipped file. Before, without it the mod did almost nothing.
- The failed `stack_levels` experiment only runs when set to `true` explicitly. Before, a config without this key turned it on.

### 1.0.0 – 2026-12-12

First public release (development versions up to 0.11.0).

- More cables per shelf: lane 20 → 25 cm, no gap between cables.
- Floor cable and pipe shelves stackable 2 high.
- <kbd>Page Up</kbd>/<kbd>Page Down</kbd> moves a cable segment to the upper/lower shelf of a stack.
- Host only. English and German hints.

## Power Strip Plus

### 1.2.0 – 2026-12-25

- Co-op: guests with the mod now see the host's distributor and transformer limits, and combiner inputs 6–10 in their
  places. Their own settings are not used. `multiplayer` is now `any`.
- Nothing changes for single player.
- Contributed by [hyperscale1](https://github.com/hyperscale1). Checked with simulated players only, not in the game.

### 1.1.1 – 2026-12-17

- Co-op: when another player is in the game, the host gets one notice (toast and log line) per world: guests without
  the mod may still see the game's limits, and inputs 6-10 of a combiner may sit in the wrong place for them. The README
  now advises keeping the combiner inputs at 5 in co-op until this is tested with other players.
- No change to the limits, combiners or transformers.

### 1.1.0 – 2026-12-15

- **Combiners:** new setting `combiner_inputs` (5–10, default 5 = as in the game): power, MV and HV combiners get up
  to 10 inputs. Inputs 6 and 7 sit on the two ends, 8–10 at the back. The mod makes them the way the game makes its
  own five, so the game counts their power, shows them on the combiner's screen ("1 / 10 IN"), they move with the
  combiner, go away when it is sold, and the save keeps their cables. Air and water combiners keep five.
- Without the mod or with fewer inputs, cables on the extra inputs are unplugged when a save loads (tested, no crash).
- **Transformers:** new settings `transformer_kw` (50–500), `transformer_large_kw` (160–1600) and `substation_kw`
  (800–8000), default = the game's 50 / 160 / 800 kW. The game reads a transformer's limit live from the device.
- No kW limit of a combiner was found in the game code (in the game only measured without load), so there is no
  kW setting for combiners.
- Needs DCT ModKit 0.6.0 (`min_modkit` 0.6.0): **update the ModKit first**, or the mod does not load and
  distributors fall back to the game's 400 kW. Without the ModKit's BeginPlay hook the extra inputs stay off.
- The log line after loading also shows the combiners and transformers; distributor sizes are read without going
  past the end of the game's table.

### 1.0.0 – 2026-12-13

First public release.

- Sets the limits of the four distributor sizes (game: 20 / 50 / 200 / 400 kW). Default: size 4 takes 1200 kW, the others stay as in the game.
- Every size adjustable in `config.json` (20–4000 kW, never below the game's value), with a settings list for the DCT Launcher 0.3.0 or newer.
- The game uses the same table for all distributors, so network switches of the same size get the new value too.
- Host only.

## Fast Feet

### 1.1.0 – 2026-12-25

- New setting `coop_guests` (off by default): the host lets guests with this mod run at the host's speeds.
- <kbd>F8</kbd> as a co-op guest only shows that the host decides. `multiplayer` is now `any`.
- Nothing changes for single player.
- Contributed by [hyperscale1](https://github.com/hyperscale1). Checked with simulated players only, not in the game.

### 1.0.0 – 2026-12-14

First public release (development versions up to 0.1.2).

- Your own character walks and sprints faster: `MaxWalkSpeed` (160) and `SprintSpeed` (400) are multiplied by a factor, default x1.5 (walking 240, sprinting 600 cm/s), adjustable x1.0 to x2.0. The drink boost stacks on top.
- Only your own character, only with host authority; nothing is written to the save. Switching off puts the game's values back.
- <kbd>F8</kbd> switches the mod on and off while playing. Setting `coop_host` (default on): off = only active while nobody else is in your game.
- Settings list for the DCT Launcher 0.3.0 or newer. Host only. English and German.
- Tested in single player only; not tested with a real co-op guest.

## Fiber Cabinet

### 2.1.0 – 2026-12-25

- Co-op: a guest's mod now sets the look and the sockets of the cabinets on that PC, without changing the game's state.
  Every player needs the mod in the same version. `multiplayer` is now `any`.
- Co-op: the host now hands over the real uplink cable for every player, not only for itself.
- Nothing changes for single player.
- Contributed by [hyperscale1](https://github.com/hyperscale1). Checked with simulated players only, not in the game.

### 2.0.1 – 2026-12-17

- Co-op: the mod now also asks the game state whether this PC is the host (the ModKit answers yes while the world is
  not known yet, e.g. while a guest joins). With another player in the game the host gets one notice per world.
- Co-op: actions at the cabinet's network socket (E, hold E) are only handled when they come from the host's own
  player; before, the host's camera and carried cable were also used for a guest's action. Not tested with other
  players yet; the README says what is not known.
- No change to the cabinet, modules, power rule or saves.

### 2.0.0 – 2026-12-16

First public release. Versions 1.x were development versions (a switch with its own menu) and were never released;
2.0.0 is built from the ground up as a real rack of the game.

- Build the cabinet empty (15,000 $, level 5, tab *Cable management*) and install a power supply, an uplink module and up
  to six port modules in the game's own rack menu, like drives. Swapping, taking out and the price difference are the
  game's own.
- Port modules with 8, 12 or 16 sockets on their front (up to 96 per cabinet); uplink modules 1G (capacity class 2) and
  10G (class 3). Unlock levels 5 / 7 / 8 (port modules) and 5 / 7 (uplink modules).
- The uplink goes into the cabinet's network socket like at any rack. Without power, power supply or uplink module, when
  switched off or on a network failure, everything behind it shows *No Network*.
- Cables on sockets that are gone (module taken out or swapped for a smaller one) are unplugged, like at a removed switch.
- Moving with G and selling with X (*sell rack with its contents*, full price back) work like at any rack, also while
  aiming at a socket (default keys only).
- The cabinet's rack menu offers only its modules and power supplies; normal storage arrays do not offer the modules.
- Removal switch (`remove_all`) sells every cabinet with its contents before the mod is removed. Without it, a save loaded
  without the mod loses its cabinets without money back.
- Self-check in `UE4SS.log` once per loaded world. Settings list in `mod.json` (language, removal switch).
- Needs DCT ModKit 0.6.0 or newer. Tested in single player with game build 27393617 and DCT ModKit 0.6.1 and 0.8.1; co-op
  not tested (host only).

## Big UPS

### 1.1.0 – 2026-12-25

- Co-op: guests with the mod now see the host's capacity. Their own settings are not used. `multiplayer` is now `any`.
- Nothing changes for single player.
- Contributed by [hyperscale1](https://github.com/hyperscale1). Checked with simulated players only, not in the game.

### 1.0.1 – 2026-12-17

- Co-op: when another player is in the game, the host gets one notice (toast and log line) per world: the values are set
  on the host, and guests without the mod may still see 8 / 30 kW. Not tested with other players yet.
- No change to the values.

### 1.0.0 - 2026-12-17

First release.

- The capacity value (`CapacityKW`) of the two UPS types is raised: UPS 8 kW to 40 kW, UPS 30 kW to 150 kW (settings).
  Measured in game: the battery's discharge is divided by it, so the same load empties the battery 5 times slower.
- The charge power (`ChargeKW`) is multiplied by a factor, default x5. Measured: this charges about 2.5 times as fast,
  not 5 times.
- Backup time and battery wear are not changed. Host only.
- Measured with a load of 11.8 kW (more than the game's 8 kW) on the small UPS at 40 kW: it carried it without an
  overload warning, and switched itself off at a charge of about 0.0045 after 168 s; the generator behind was then
  overloaded and the racks throttled.
- Not measured yet: whether `CapacityKW` is also the UPS's overload limit (not compared with the game's 8 kW), that
  the values survive saving and loading, co-op, and the large UPS under a real load.

## Auto Counteroffer

### 1.0.1 – 2026-12-25

- Co-op: when another player answered the offer first and the salary did not change, the host is told so instead of
  "stays".
- Fixed: the check one second after an answer could still run in the next loaded save and answer an offer there again.
- Contributed by [hyperscale1](https://github.com/hyperscale1). Checked with simulated players only, not in the game.

### 1.0.0 – 2026-12-17

First release.

- A rival company's poaching offer is answered with the game's own counteroffer (`ServerAnswerPoach(true)` on the host's controller), once per offer. One second later the mod checks the result and tells you who stays and the new salary.
- Costs what the game charges: +25 % salary every time (`PoachCounterRaise`), mood target +10, loyal for 60 minutes. Every offer gets the counteroffer; no limit, no choice of employees.
- Settings: on/off, message on/off, key (default F9), language. Host only.
- Measured in single player (game build 27393617, DCT ModKit 0.8.3): the answer call and its effect, and the mod answering a test offer within 2 seconds. Not measured: the game's own offers (the test offers were written by a script), a refused counteroffer, co-op.
