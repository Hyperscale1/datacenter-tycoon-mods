# Power Strip Plus

*Data Center Tycoon mod for the DCT ModKit · version 1.0.0 · [Deutsch](README.de.md)*

Power distributors (power strips) carry more: the largest size takes **1200 kW instead of 400 kW**,
and every size is adjustable. Changes game values, so it only acts as host or in single player
(`multiplayer: host_only`).

## What it does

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

## How the game limits distributors (measured in the game, 12 Dec 2026)

- The limits are `DCTCableSettings.SplitterSizes` = 20 / 50 / 200 / 400 kW. A distributor itself has no
  kW value of its own; it only stores its size (1 to 4).
- The game reads the table live:
  - Size 4 set to **100 kW**: a chain carrying 157 kW was overloaded (the game's own warning, 6 racks held back).
  - Set to **1200 kW**: free again, and the distributor shows 1200 kW as its limit.
  - Set to 1 kW: a network switch of size 4 also held racks back, at 100 kW it did not. That is how we know
    the table applies to network switches too (in their own unit).
- A save only stores each distributor's size, not the kW. The mod does not write anything into the save.

**Not tested:** a real load above 400 kW on one distributor (the test save had at most 157 kW on one chain),
and co-op with other players.

## Settings (`config.json`)

Optional: without `config.json` the mod uses the same values as the shipped file.

| Key | Meaning |
|---|---|
| `tier1_kw` … `tier4_kw` | Limit of size 1 to 4 in kW (default 20 / 50 / 200 / 1200) |

- Values outside the allowed range (table above) are set to the nearest allowed value.
- A size is never smaller than the size below it (otherwise an upgrade would lower the limit).
- Every such correction is written to `UE4SS.log` as a `WARN` line.
- <kbd>Ctrl</kbd>+<kbd>F7</kbd> (DCT ModKit) reads `config.json` again without a game restart.
- After loading a game, `UE4SS.log` shows the values the game really uses, e.g.
  `[PowerStripPlus] game uses 20 / 50 / 200 / 1200 kW`.

The [DCT Launcher](https://github.com/MajinBarx/DCT-Launcher) 0.3.0 or newer shows these settings in a
settings window (they are described in `mod.json`).

## Co-op

`multiplayer: host_only`. Only the host needs it; as a guest the mod does nothing. **It changes game values
for everyone in the session**, so tell your co-op players before you use it. **Not tested with other players yet.**

## Turn off / remove

- Off: in `DCTMods\load_order.txt` add the line `-PowerStripPlus`, restart the game.
- Remove: delete the folder `DCTMods\PowerStripPlus`.
- Without the mod the game's limits apply again (400 kW for size 4). Distributors that carry more than that
  are then overloaded and hold racks back, so spread the load or turn racks off first.

## Problems

Turn all mods off before reporting game bugs. Problems with this mod: [GitHub issues](https://github.com/shinobiofgloom/datacenter-tycoon-mods/issues) or the
mod-support channel of the game's Discord.

## License

[MIT](../LICENSE)
