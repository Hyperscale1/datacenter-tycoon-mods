# Cable Management

*Data Center Tycoon mod for the DCT ModKit · version 1.1.0 · [Deutsch](README.de.md)*

More cables per shelf and stackable floor shelves. Idea from Ben2610 from the game's Discord.
Changes game values: in co-op the host's settings count (see [Co-op](#co-op)).

![Two floor cable shelves stacked on top of each other, with cables on both the lower and the upper shelf](../screenshots/cable-management-tower.jpg)

## What it does

1. **More cables per shelf** (cable and pipe shelves, floor and wall): cable lane per shelf cell
   20 → 25 cm (as wide as the shelf) and no gap between cables (0.4 → 0 cm).
   Computed from the game values: power about 6 → 8, pipes 3 → 4 per 25 cm cell and level (+33 %).
   **Not measured up to the limit**, see below.
2. **Stackable floor shelves** (cable shelf, pipe shelf, also the 25 cm ones): one on top of another, **at most 2 high**.
3. **Cables on the upper shelf**: look at a cable on a stack and press <kbd>Page Up</kbd> → that cable segment
   lies on the upper shelf. <kbd>Page Down</kbd> → back onto the lower one. The game itself only puts cables
   on the lower shelf; the upper one is only reachable with this key. The whole cable segment needs a stack of
   the same height underneath, otherwise you get a hint.
4. **Warning**: when the upper shelf of a stack is removed, the mod shows a hint (see known limits).
   This warning is built in but has not been seen in game yet.

## How the game handles shelves and cables (measured in the game, 12 Dec 2026)

- **Shelf limit = lane width**: `DCTCableSettings.ShelfLaneWidth` 3 instead of 20 → no cable fits on the shelf
  any more; 6.4 cm → only 2 power cables side by side. **Not** the limit: `TrayCapacity`
  (with 2, cables still fit) and `ShelfMaxRows` (6 rows changed nothing at 6.4 cm).
- A 40 cm lane also worked and looked good, but shortly after the game crashed **in its own code**.
  Suspicion (not proven): the lane is then wider than the game's 25 cm grid. Hence 25 cm.
- **Stacking**: build aiming uses the visibility channel, the hull (`Bounds`) of a floor shelf ignores it,
  and only solid world counts as ground. The mod lets the hull block the visibility channel, **but only
  while you hold a floor shelf to place**. Otherwise cables no longer go onto shelves
  (the cable tool aims with the same channel). Plus `bAllowStacking`/`bSupportsBuilding` on and
  `bRequireGround` off for the four floor shelf definitions.
- **Height limit**: the top shelf of a full stack does not block the visibility channel, so there is
  nothing to build on. (Toggling `bAllowStacking` while aiming was not enough.)
- **Cables in a stack**: the game keeps only *one* shelf per spot. Its cable planning uses the lower one;
  it keeps raised cable points (they are also saved). But cables are **drawn** at the nearest height the
  game knows: floor shelf levels 6/22/38 cm, wall shelves 94/204 cm plus those levels. A cable at 70.6 cm
  was therefore drawn at ~1 m. The mod adds 48 cm as an extra wall shelf height
  (`WallShelfHeights` 94, 204 → 94, 204, 48); then it lies visibly in the right place.
  The game cannot draw a middle shelf (3-high stack) properly, hence at most 2.
- **Why** (read in the exe and measured in game memory, 12 Dec 2026): the cable subsystem keeps a cell table
  keyed by (x, y, level slot). Slots 0–1 are ceiling trays, 3–5 the three floor shelf levels, from 6 on three
  slots per entry in `WallShelfHeights` (in list order!). A floor shelf always has slots 3–5, however high it
  stands. So the upper shelf of a stack **overwrites** the entries of the lower one when built, and the game
  deletes them when it is removed (measured: all 12 entries of the lower shelf belonged to the upper one).

## Known limits

- **1×1 floor shelves** are handled like the large ones only since 1.0.3 (before, the mod did not recognize their
  class). Tested on 16 Dec 2026 with 1×1 cable shelves built and stacked by script; aiming at a 1×1 shelf in build
  mode and moving cables on a 1×1 stack were not tried by hand, 1×1 pipe shelves not at all.
- **Removing the upper shelf** → the game drops all cables of that spot onto the floor, including those of the
  lower shelf, and the lower shelf counts as "not there" for cables. **Fix: save once and reload**, then the game
  uses the lower shelf again (checked in game). The dropped cables have to be laid again (cable tool, hold <kbd>Q</kbd> =
  automatic route). Floor cables can cause tripping/faults in the game.
- **Re-planning a cable** (cable tool, moving corners, automatic route) can bring an upper cable back down.
  Just press <kbd>Page Up</kbd> again.
- Side effect of the 48 cm wall shelf height: wall shelves can probably also be built at 48 cm (not checked).
  During development (up to 0.10.1), 48 was sorted in **first** (48, 94, 204). Because the game assigns wall shelf slots by list index and
  wall shelves register while loading, before "game ready", the slots of the 94 cm wall shelves then pointed to
  48 cm (effect not measured). Since 0.11.0 (and in all 1.x versions), 48 is **appended** (94, 204, 48) and set right at mod start.
- The "more cables" value is **computed**, not measured up to the limit.
- With DCT ModKit 0.2.0 the ModKit twice found **no mods at all** at game start (its folder listing via `cmd`
  came back empty). Fixed in DCT ModKit 0.2.1, which reads the folders without `cmd`: update the ModKit if you see
  "DCT ModKit ready" in the UE4SS log without any "loaded …" lines.

## Save without the mod

Checked on a copy of a save, 12 Dec 2026:

- Stacked shelves **stay** (loaded from the save at 0.6 and 48.6 cm).
- Cables on the lower shelf lie normally.
- Cables on the upper shelf keep their points, but without the mod they are drawn at **about 1 m height**
  (floating above the stack). Looks only; with the mod they lie correctly again.
- Without the mod you cannot stack or lift cables any more; shelves have a 20 cm lane again.
- A shelf filled with more cables than allowed without the mod was **not** tested.

## Co-op

`multiplayer: any`. The host needs it, and guests should have it too (same version): when a guest builds a shelf or lays
a cable, that PC checks the rules first and the host checks them again, so both need the same values. **The host's
settings change game values for everyone in the session**, so tell your co-op players before you use it.

| | What happens |
|---|---|
| Host | Everything as in single player. |
| Guest with the mod | Uses the host's lane width, gap and stacking rules and draws lifted cables on the upper shelf. Its own settings are not used; without the host's settings nothing is changed. |
| Guest without the mod | Can play along and sees stacks, but probably cannot stack and sees lifted cables at ~1 m (as "without the mod"). |

Only the host can move cables with <kbd>Page Up</kbd>/<kbd>Page Down</kbd>; no tested way is known for a guest's mod to
ask the host for it. If a guest removes the upper shelf of a stack, its cables fall to the floor. When another player is
in the game, the host gets one notice (toast and log line) per world. **Not tested with real players yet**, only with simulated ones (`tests/`).

A guest who joins later or again gets the settings when joining. Whether a setting the host changes meanwhile arrives at once is not measured; joining again helps.

In co-op the host's save gets one extra text entry (`Mod_CableManagement_Coop1_…`) that hands the settings to guests. The game keeps names it does not know, so the save works without the mod too; a single player save never gets it.

## Settings (`config.json`)

Optional: without `config.json` the mod uses the same values as listed in the shipped file.

| Key | Meaning |
|---|---|
| `more_cables` | part 1 on/off |
| `cable_values` | fixed values for `DCTCableSettings`: only `ShelfLaneWidth` (20–25, default 25) and `BundleGap` (0–0.4, default 0); other keys are ignored |
| `stacking`, `max_stack` | part 2 on/off, at most this many on top of each other (1–2, default 2) |
| `stack_wall_heights` | append the heights of upper shelves as wall shelf heights (correct cable height) |
| `stack_levels` | failed attempt (more levels per shelf), only active with `true`; leave `false` |
| `cable_lift`, `lift_up_key`, `lift_down_key` | part 3 on/off, keys (UE4SS names, default `PAGE_UP`/`PAGE_DOWN`) |
| `lang` | hints: `auto` (game language), `de`, `en` |
| `dev` | developer channel `_dev\cmd.txt`, only for development; leave `false` (the `_dev` folder and its measurement scripts are not part of this repo) |

<kbd>Ctrl</kbd>+<kbd>F7</kbd> reloads `config.json` (ModKit key). Changed key bindings need a game restart.

- Numbers outside the allowed range are set to the nearest allowed value, anything that is not a number falls back
  to the default. Every such correction is written to `UE4SS.log` as a `WARN` line. So a hand-edited `config.json`
  can no longer set a lane wider than 25 cm.
- `cable_levers` / `cable_factor` were removed in 1.0.2 (they could multiply any cable value, the lane width too).

The [DCT Launcher](https://github.com/MajinBarx/DCT-Launcher) 0.3.0 or newer shows these settings in a
settings window (they are described in `mod.json`); `max_stack`, `stack_wall_heights`, `stack_levels` and `dev`
stay hidden there.

## Turn off / remove

- Off: in `DCTMods\load_order.txt` add the line `-CableManagement` (or change `CableManagement` to `-CableManagement`), restart the game.
- Remove: delete the folder `DCTMods\CableManagement`. Saves still load (see above).

## Note for modders

The code checks for an optional code patch (`patches/tower_levels.json`, DCT ModKit 0.2.0) that is **not** part of
this repository. Without it the mod behaves exactly as described here.

## Problems

Turn all mods off before reporting game bugs. Problems with this mod: [GitHub issues](https://github.com/shinobiofgloom/datacenter-tycoon-mods/issues) or the
mod-support channel of the game's Discord.

## License

[MIT](../LICENSE)
