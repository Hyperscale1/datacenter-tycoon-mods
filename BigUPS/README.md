# Big UPS

> **Unofficial, not verified.** A community mod for Data Center Tycoon (UE4SS + DCT ModKit). Not made or checked by
> the game's developer.

The two UPS units get a bigger capacity value and charge faster.

| | Game | This mod (default) |
|---|---|---|
| UPS 8 kW, capacity (`CapacityKW`) | 8 kW | 40 kW |
| UPS 30 kW, capacity (`CapacityKW`) | 30 kW | 150 kW |
| Charge power (`ChargeKW`) | 1 kW / 3 kW | x5 (each type, setting) = 5 kW / 15 kW |

**Not changed:** the backup time (`BackupSeconds`, 90 s / 120 s) and the battery wear.

## What was measured

Game build 27393617, DCT ModKit 0.8.2, single player, 17 December 2026. Values read from the running game:

- **The values are set live:** capacity 8 -> 40 and 30 -> 150, charge power 1 -> 5 and 3 -> 15 (the game's own values
  were read from the class defaults: 8 / 1 and 30 / 3).
- **Capacity divides the discharge.** The battery loses `battery draw / CapacityKW / BackupSeconds` of its charge per
  second (three measurements with 40 kW capacity: 0.3 kW, 8.2e-5 per second measured, 8.3e-5 calculated; 2.9 kW,
  8.16e-4 measured, 8.06e-4 calculated; 8.8 kW, 2.61e-3 measured, 2.44e-3 calculated). With the same load the battery therefore lasts **5 times as long** as
  with the game's 8 kW (and with 30 -> 150 kW as well). The basis is the power drawn from the battery, not the whole load.
- **Charging does not get 5 times as fast.** x5 charge power gave about **x2.5**: 6.8e-4 per second at 5 kW against
  2.76e-4 per second at 1 kW. The game stops at a charge of about 0.999 ("full"). Only two points were measured, so the
  exact formula is not known: the factor is not "x charge speed".
- A UPS draws from its battery when the load is bigger than what the input gives. Example: a diesel generator of
  3 kW and 5.9 kW load: 3.0 kW from the generator, 2.9 kW from the battery.
- **A load above the game's 8 kW:** with 40 kW capacity the small UPS carried 11.8 kW (8.8 kW from the battery, 3 kW from
  the generator). The racks behind it ran normally and the game showed no overload warning. The discharge was
  2.61e-3 per second; the formula above gives 2.44e-3, so it holds to about 8 %, not exactly.
- **Empty battery under that load:** after 168 s the charge was 0.0045 and the UPS switched itself off (it does not
  go down to 0). It did not charge again while the load was bigger than what the generator gives. The generator
  (3 kW) was then overloaded and the racks were throttled, as in the game without a UPS.

## Not measured yet

- **Whether `CapacityKW` is also the overload limit of the UPS.** At 40 kW the game showed no overload at 11.8 kW,
  but the same load was not tried with the game's 8 kW (the comparison was not finished), so it is not known whether
  the game would have overloaded it. Treat the capacity as the discharge divisor only.
- **That the values survive saving and loading.** The mod sets them again after loading and every two seconds; this
  was not tested.
- **Co-op** and the **large UPS (30 kW) under a real load**: only its values were read, it had no input and no load.

## Settings

`ups_kw`, `ups_large_kw` (never below the game, at most 10 times), `ups_charge_factor`, `ups_large_charge_factor`
(1 to 10, 1 = game). Change them in the DCT Launcher or in `config.json`; Ctrl+F7 reloads them.

## Co-op

`multiplayer: any`. The host decides and calculates, so the values apply to everyone. The host needs the mod, guests
should have it too (same version): a guest's mod then shows the **host's** capacity on that PC, its own settings are not
used. A guest without the mod can play along but may still see 8 / 30 kW (not measured). When another player is in the
game, the host gets one notice (toast and log line) per world. **Not tested with real players yet**, only with simulated ones (`tests/`).

A guest who joins later or again gets the settings when joining. Whether a setting the host changes meanwhile arrives at once is not measured; joining again helps.

In co-op the host's save gets one extra text entry (`Mod_BigUPS_Coop1_…`) that hands the settings to guests. The game keeps names it does not know, so the save works without the mod too; a single player save never gets it.

## Notes

- The values are not saved in the save game. The mod sets them again after loading.
- Distributors behind the UPS keep their own limit (20 / 50 / 200 / 400 kW). With a big UPS you may want
  *Power Strip Plus* too (not required).
- The mod writes what it finds and sets to `UE4SS.log` (line "Big UPS: ..."). If a UPS has another value than the
  game's, it says so (WARN).
- Remove the mod and everything is as in the game again.

Requires DCT ModKit 0.6.0 or newer. MIT license.
