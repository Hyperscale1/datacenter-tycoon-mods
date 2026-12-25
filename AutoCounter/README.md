# Auto Counteroffer

*Data Center Tycoon mod for the DCT ModKit · version 1.0.1 · [Deutsch](README.de.md)*
*Unofficial mod, not verified by the developer of Data Center Tycoon.*

When a rival company wants to poach one of your employees, the game shows a banner and gives you 90 seconds to answer.
This mod answers for you with the game's own **counteroffer**, the same as the "Counteroffer" button.

## What it does

- Every second (host only) it looks at the game's open poaching offer. A new offer is answered **once** with the
  counteroffer. One second later it checks that the offer is gone, and tells you who stays and what the salary is now
  (toast and `UE4SS.log`).
- If the offer is still open after the answer, it asks once more and then leaves the offer to you (with a message).
- It does nothing else: no salary limit, no choice of employees. Every offer gets the counteroffer.

**What it costs (the game's own rules, nothing made up):** the employee's salary goes up by the game's raise
(`PoachCounterRaise` 0.25 = **+25 %**) **every time**, for good. Their mood target rises by 10 and the game marks
them loyal for 60 minutes. With many offers, wages grow quickly. If you want to
decide yourself, turn the mod off (setting, or the key).

## Settings

In the DCT Launcher (0.3.0 or newer) or in `config.json`:

| Setting | Default | |
|---|---|---|
| `enabled` | on | Answer offers automatically. Off: the mod does nothing. |
| `notify` | on | Message with name and new salary after each counteroffer. |
| `toggle_key` | <kbd>F9</kbd> | Switches the automatic answer on and off while playing (not saved). |
| `lang` | auto | `auto` (like the game), `en` or `de`. |

## What was measured, and what was not

Game build 27393617, DCT ModKit 0.8.3, single player (as host), 17 December 2026.

- With no offer the game's `Poach` has `EmployeeId -1`. The offer's time limit is on the staff clock.
- `ServerAnswerPoach(true)` on the host's controller is the counteroffer. Measured with a test offer: the salary
  became the offered `CounterSalary` (182 -> 227.50, then 227.50 -> 284.38 with the mod running), the mood target rose
  by 10, loyalty was set 3600 s ahead, and the offer was empty again at once.
- The mod loaded into the running game answered such a test offer within 2 seconds, once, and logged it.
- **Not measured:** the game's own offers. The test offers were written into the game's offer field by a script,
  because no real offer came in the minutes I waited (the time between offers is 25 minutes on average). The mod reads
  the same field, so it should behave the same, but this was not seen with a real offer.
- **Not measured:** what happens if the game refuses the counteroffer (for example with too little money), and the
  message text on screen (the toast call returned no error).
- Not tested in co-op.

## Co-op

`multiplayer: host_only`. Only the host needs it; as a guest it does nothing. It answers with the **host's** controller,
so a guest can still use the banner by hand, but the mod will usually have answered first. If a guest was faster and
the salary did not change, the host is told so. **Not tested with real players yet**, only with simulated ones (`tests/`).

## Turn off / remove

- Off: setting `enabled`, the key, or add `-AutoCounter` to `DCTMods\load_order.txt` and restart the game.
- Remove: delete the folder `DCTMods\AutoCounter`. Nothing is kept in the save. Raised salaries stay.

## Problems

Turn all mods off before reporting game bugs. Problems with this mod:
[GitHub issues](https://github.com/shinobiofgloom/datacenter-tycoon-mods/issues) or the mod-support channel of the
game's Discord. Please add the lines with `AutoCounter` from `UE4SS.log`.

Requires UE4SS 4.0.0 and DCT ModKit 0.6.0 or newer. MIT license.
