# SLA Diagnose

*Data Center Tycoon mod for the DCT ModKit · version 1.0.4 · [Deutsch](README.de.md)*

Shows **why** a cloud customer's SLA breaks, instead of leaving you to guess.
**Read-only:** it never changes game values or your save.

## What it shows

- **Automatically** (toast at the top of the screen, through the game's own notification system):
  - cloud rack down / throttled, with cause and device, e.g.
    *"Mainframe 09: rack cooling loop needs service – delivers 63 %"*
  - rack fully back (with how long it was out)
  - checkpoint lost (how much training progress has to be computed again)
  - SLA at risk / breached / contract terminated, with the main cause
- **<kbd>F6</kbd>**: report on all running contracts and those finished in this session
  (toasts in game + UE4SS console + a file in `reports\`): availability vs. target,
  allowed and used downtime seconds, time left, every rack with its delivery share,
  downtime causes in seconds, game warnings ("affects cloud rack" is marked).

## How the game computes SLAs (measured in the game)

- Availability = average of the delivery shares of all racks in the contract, in 0.5 s steps.
- A **throttled rack counts as "running" but still costs SLA**, in proportion to the missing performance
  (e.g. "no cooling" → delivers 32 % → counts as 68 % downtime).
- 99.5 % over 8.5 minutes = only 2.5 s of downtime allowed.
- In training runs a failure also costs a checkpoint (measured: 2:00 min of progress).

## Settings (`config.json`)

Optional: without `config.json` the mod uses the same values as listed in the shipped file.

| Key | Meaning |
|---|---|
| `lang` | `auto` (game language), `en` or `de` |
| `toasts` | toasts in game on/off |
| `toast_rack_down` / `toast_rack_up` | toasts when a rack fails/is throttled, and when it recovers |
| `toast_gap_s` | at most one toast per rack and cause within this time (seconds, 5–300) |
| `report_toasts` | how many contracts <kbd>F6</kbd> shows as toasts (0–10) |
| `report_file` | <kbd>F6</kbd> writes `reports\sla_report_*.txt` |
| `report_key` | key for the report (needs a game restart) |
| `sample_ms` | how often contracts and racks are checked (milliseconds, 250–10000, default 1000) |
| `dev` | developer channel `_dev\cmd.txt`, only for development; leave `false` (the `_dev` folder is not part of this repo) |

- Changes apply at the next game start.
- Numbers outside the allowed range are set to the nearest allowed value, anything that is not a number
  falls back to the default. Every such correction is written to `UE4SS.log` as a `WARN` line.

The [DCT Launcher](https://github.com/MajinBarx/DCT-Launcher) 0.3.0 or newer shows these settings in a
settings window (they are described in `mod.json`); `sample_ms` and `dev` stay hidden there.

## Co-op

`multiplayer: any`: the mod also works as a guest, because it only reads. As a guest it shows
what your own game knows about the contracts (the host sends the cloud data). Every player who wants the
toasts and the report installs it; nobody else needs it, and the versions may differ.

Since 1.0.4 a guest gets no toasts for events from before joining, and a rack whose data has not arrived yet is
shown as *"no data from the host about this rack"* instead of *"rack no longer exists"*. **Not tested with real players yet**, only with simulated ones (`tests/`).

## Privacy note

The report files stay on your PC. If you share one, check it first: it contains your device and rack names.

## Turn off / remove

- Off: in `DCTMods\load_order.txt` add the line `-SlaDiagnose` (or change `SlaDiagnose` to `-SlaDiagnose`), restart the game.
- Remove: delete the folder `DCTMods\SlaDiagnose`.

## Problems

Turn all mods off before reporting game bugs. Problems with this mod: [GitHub issues](https://github.com/shinobiofgloom/datacenter-tycoon-mods/issues) or the
mod-support channel of the game's Discord.

## License

[MIT](../LICENSE)
