# Power Strip Plus

*Data Center Tycoon mod for the DCT ModKit · version 1.2.0 · [Deutsch](README.de.md)*

Power distributors (power strips) carry more: the largest size takes **1200 kW instead of 400 kW**,
and every size is adjustable. Optional, off by default: **up to 10 inputs on power, MV and HV combiners**
and **higher limits for transformers and substations**. Changes game values: in co-op the
host's settings count (see [Co-op](#co-op)). Needs the DCT ModKit 0.6.0 or newer.

> [!IMPORTANT]
> **Update the DCT ModKit first** (DCT Launcher: *Update ModKit*), then this mod. With an older ModKit,
> version 1.1.0 does not load at all: your distributors fall back to the game's 400 kW until the ModKit is updated.

## What it does

### Distributors

In the game you upgrade a distributor to one of four sizes. Each size has a limit; above it the
distributor is overloaded and holds racks back. This mod sets these four limits:

| Size | Game | Mod default | Allowed in the settings |
|---|---|---|---|
| 1 | 20 kW | 20 kW | 20 – 200 kW |
| 2 | 50 kW | 50 kW | 50 – 500 kW |
| 3 | 200 kW | 200 kW | 200 – 2000 kW |
| 4 | 400 kW | **1200 kW** | 400 – 4000 kW |

Upgrade costs stay as in the game.

> [!IMPORTANT]
> **The game uses one table for every kind of distributor.** So the new value also applies to network
> switches of the same size (measured), and probably to coolant and water manifolds of that size too
> (not measured). With the defaults only size 4 changes.

### Combiners (new in 1.1.0)

Power, MV and HV combiners take five sources in the game. With `combiner_inputs` they get up to **10 inputs**
(default 5 = as in the game). Air and water combiners keep five.

- Inputs 1–5 stay at the front. **Input 6 and 7 sit on the two ends, 8 and 9 at the back on the outside,
  10 at the back next to the output.** Leave room at the ends and behind the combiner, or the cable finds
  no way there ("No way: … blocks it").
- The game treats the extra inputs like its own: they are named "Power Combiner · input 6" and so on, the
  combiner counts their power, its screen shows e.g. "1 / 10 IN", they move with the combiner and go away
  when you sell it, and the save keeps their cables.
- **No kW limit of a combiner** was found in the game code, and in the test it passed on the sum of its sources
  (measured without load, up to 100 kW). So there is no kW setting for combiners: what limits the power behind
  one is the next device, e.g. a transformer or substation (next section).

### Transformers and substations (new in 1.1.0)

| Device | Game | Mod default | Allowed in the settings |
|---|---|---|---|
| Transformer 50 kW | 50 kW | 50 kW | 50 – 500 kW |
| Transformer 160 kW | 160 kW | 160 kW | 160 – 1600 kW |
| Substation | 800 kW | 800 kW | 800 – 8000 kW |

The defaults are the game's values, so nothing changes until you raise them.

## How the game does it (measured in the game)

**Distributors (12 Dec 2026):**

- The limits are `DCTCableSettings.SplitterSizes` = 20 / 50 / 200 / 400 kW. A distributor itself has no
  kW value of its own; it only stores its size (1 to 4).
- The game reads the table live:
  - Size 4 set to **100 kW**: a chain carrying 157 kW was overloaded (the game's own warning, 6 racks held back).
  - Set to **1200 kW**: free again, and the distributor shows 1200 kW as its limit.
  - Set to 1 kW: a network switch of size 4 also held racks back, at 100 kW it did not. That is how we know
    the table applies to network switches too (in their own unit).
- A save only stores each distributor's size, not the kW: the distributor limits are never saved.

**Combiners (15 Dec 2026, game build 27393617):**

- Each input of a combiner is a small object of its own (`ADCTCombinerInlet`). The game makes five of them when
  the combiner starts, one for each of five fixed places. The mod makes inputs 6–10 the same way and puts them on
  their own places.
- A diesel generator on input 6 of a power combiner: the combiner gave its 3 kW. Two gas turbines (50 kW each)
  on input 1 and input 6 of an MV combiner: it gave 100 kW. With the mod's own inputs: generator and turbine on
  input 7, saved, loaded again: both cables were plugged in again (3 kW and 100 kW).
- With the size 1 limit set to 1 kW the power combiner still offered the full 3 kW of its generator. Like all
  combiner measurements this was **without load**: a limit that only acts under load would not show here.
- An HV combiner built in the running game got its 10 inputs at once; selling it removed all 10 (full refund).
- **Without the mod** (and with fewer inputs) the game loads such a save without problems, the combiners have five
  inputs again, and **cables on inputs 6–10 are unplugged** (the generators stay where they are). Checked by
  loading the same save with the mod turned off.

**Transformers (15 Dec 2026):** a transformer passes on at most its own `CapacityKW`. A 50 kW transformer behind
two gas turbines (100 kW) offered 50 kW; set to 80 kW it offered 80 kW at once, set to 200 kW the full 100 kW. The
value is not saved; the mod sets it again after loading (seen in the game) and looks for new transformers every
two seconds (not tested separately).

**Not tested:** a real load above the old limits (the test save has almost no racks, so the transformer was only
measured by the power it offers, not under load), the large transformer and the substation themselves (same
kind of device as the transformer, but too big for the test room), changing the settings with
<kbd>Ctrl</kbd>+<kbd>F7</kbd> while a game runs, co-op with other players, and **large saves with more than 5
combiner inputs**: the mod then listens to a call the game makes for every distributor on every build, also while a
save loads. It was only tested in a small save; loading a large one may take longer.

## Settings (`config.json`)

Optional: without `config.json` the mod uses the same values as the shipped file.

| Key | Meaning |
|---|---|
| `tier1_kw` … `tier4_kw` | Limit of distributor size 1 to 4 in kW (default 20 / 50 / 200 / 1200) |
| `combiner_inputs` | Inputs of power, MV and HV combiners, 5–10 (default 5) |
| `transformer_kw` | Limit of the transformer 50 kW (default 50) |
| `transformer_large_kw` | Limit of the transformer 160 kW (default 160) |
| `substation_kw` | Limit of the substation (default 800) |

- Values outside the allowed range (tables above) are set to the nearest allowed value; inputs are whole numbers.
- A distributor size is never smaller than the size below it (otherwise an upgrade would lower the limit).
- Every such correction is written to `UE4SS.log` as a `WARN` line.
- <kbd>Ctrl</kbd>+<kbd>F7</kbd> (DCT ModKit) reads `config.json` again without a game restart. More combiner inputs
  are added at once; fewer inputs take effect after loading a save (inputs are never taken away in a running game).
- After loading a game, `UE4SS.log` shows what the game really uses, e.g.
  `[PowerStripPlus] game uses 20 / 50 / 200 / 1200 kW; combiners: 2, 10 inputs each, extra inputs made while loading 10, now 0; transformers set: 1`
  (with 5 inputs: `combiners as in the game (5 inputs)`).

The [DCT Launcher](https://github.com/MajinBarx/DCT-Launcher) 0.3.0 or newer shows these settings in a
settings window (they are described in `mod.json`).

## Co-op

`multiplayer: any`. The host needs it, guests should have it too (same version). **The host's settings change game
values for everyone in the session**, so tell your co-op players before you use it.

| | What happens |
|---|---|
| Host | Decides and calculates: limits, transformers, extra combiner inputs. |
| Guest with the mod | Shows the host's limits and puts the combiner inputs 6–10 in their places on that PC. Its own settings are not used; without the host's settings everything stays as in the game. |
| Guest without the mod | Can play along, but may see the game's limits and probably sees inputs 6–10 where input 5 is (from the game code). |

**Not tested with real players yet**, only with simulated ones (`tests/`). In the first seconds after joining, a guest may still use its own limits. Until this is tested,
keep the combiner inputs at 5 in co-op. With another player in the game, the host gets one notice (toast and log line)
per world.

A guest who joins later or again gets the settings when joining. Whether a setting the host changes meanwhile arrives at once is not measured; joining again helps.

In co-op the host's save gets one extra text entry (`Mod_PowerStripPlus_Coop1_…`) that hands the settings to guests. The game keeps names it does not know, so the save works without the mod too; a single player save never gets it.

## Turn off / remove

- Off: in `DCTMods\load_order.txt` add the line `-PowerStripPlus`, restart the game.
- Remove: delete the folder `DCTMods\PowerStripPlus`.
- Without the mod the game's limits apply again (400 kW for size 4, 50 / 160 / 800 kW for transformers and
  substations). Distributors and transformers that carry more are then overloaded, so spread the load or turn
  racks off first.
- **Combiners have five inputs again.** Cables on inputs 6–10 are unplugged when the save loads. Move these
  sources to other combiners first, or plug them in again afterwards.

## Problems

Turn all mods off before reporting game bugs. Problems with this mod: [GitHub issues](https://github.com/shinobiofgloom/datacenter-tycoon-mods/issues) or the
mod-support channel of the game's Discord.

## License

[MIT](../LICENSE)
