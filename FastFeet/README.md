# Fast Feet

*Data Center Tycoon mod for the DCT ModKit · version 1.1.0 · [Deutsch](README.de.md)*

Your own character walks and sprints faster. Default **x1.5** (walking 160 → 240 cm/s, sprinting 400 → 600 cm/s),
adjustable from x1.0 to x2.0. It only changes the character you control yourself; as co-op host you can
let guests run as fast as you (setting `coop_guests`).

## What it does

| Speed | Game | Mod default (x1.5) | At the maximum (x2.0) |
|---|---|---|---|
| Walking | 160 cm/s | 240 cm/s | 320 cm/s |
| Sprinting | 400 cm/s | 600 cm/s | 800 cm/s |

- The drink boost stacks on top (coffee is x1.2 in the game, so x1.5 × 1.2 with coffee).
- Nothing is written to your save.
- <kbd>F8</kbd> switches the mod on and off while you play, to compare (not saved: after a restart it is on again).
  F10 is not used because it opens the UE4SS console.

## Settings (`config.json`)

Optional: without `config.json` the mod uses the same values as the shipped file.

| Key | Meaning | Default | Allowed |
|---|---|---|---|
| `speed_factor` | How much faster you walk and sprint | `1.5` | 1.0 – 2.0 |
| `coop_host` | Also active as co-op host. Off: only while nobody else is in your game | `true` | `true` / `false` |
| `coop_guests` | Only counts on the host's PC: guests run as fast as you. Every guest needs this mod (same version) | `false` | `true` / `false` |
| `toggle_key` | Key that switches the mod on/off while playing | `F8` | a UE4SS key name (the launcher offers F1–F12, letters, digits, a few more) |

- A factor outside 1.0 – 2.0 is set to the nearest allowed value and written to `UE4SS.log` as a `WARN` line.
- <kbd>Ctrl</kbd>+<kbd>F7</kbd> (DCT ModKit) reads `config.json` again without a game restart. The key is only bound at game start.
- The [DCT Launcher](https://github.com/MajinBarx/DCT-Launcher) 0.3.0 or newer shows these settings in a settings window
  (they are described in `mod.json`).

## How it works (read from the game's code, checked in the game on 14 Dec 2026)

The game's `UDCTCharacterMovementComponent` blends `MaxWalkSpeed` (walking, 160) and `SprintSpeed` (sprinting, 400),
then multiplies by a strafe / backward factor and by the drink boost. The character's own tick reads the same two
values for the head bob and the sprint field of view. The mod multiplies exactly these two values on your own
character by `speed_factor`, once a second, so everything stays in step.

- A value the game changes itself is taken as the new base value, so the factor never stacks on top of itself.
- Switching off (key, `coop_host` off while someone else is in the game, co-op guest) puts the game's values back.
- At x1.5 `UE4SS.log` shows `[FastFeet] own character: walking 160 -> 240, sprinting 400 -> 600 cm/s (x1.5)`;
  switching off and on again gave the same line, so the game's values come back.

## Co-op

`multiplayer: any`. As shipped, only the host needs it: the mod only changes **your own** character, and as a co-op guest
it does nothing.

As host it is on by default (`coop_host`: `true`), so **you walk faster than your guests**; tell your co-op players
before you use it. Set `coop_host` to `false` and it only works while nobody else is in your game.

**Guests as fast as you (`coop_guests`, new in 1.1.0, off by default):** the host turns it on, and **every** guest needs the
mod in the same version. The host calculates every guest's walking too and corrects the guest when the speeds differ, so a
guest cannot be faster on its own, and a guest *without* the mod would be thrown back while walking when this is on. The
host's speeds count (at most x2.0); a guest's own `speed_factor` and key do nothing. **Not tested with real players yet**, only with simulated ones (`tests/`).
With `coop_guests` on, the host's save gets one extra text entry (`Mod_FastFeet_Coop1_…`) that hands the two speeds to
guests; the game keeps names it does not know, so the save works without the mod too.

How "somebody else is in your game" is detected: the game's own session flag is true in single player too, and single
player has two player-state objects (both host, one without a character), so neither tells single player from co-op. The
mod therefore looks for a player state with `bIsHost = false` or a character that is not controlled locally. In single
player this was measured (`game ready: … others present=false`). **Not tested with a real guest yet.** If the mod cannot
read it, it counts as "somebody is there".

## Not checked yet

- How the walking animation looks at high factors (third person, co-op view).
- Co-op with other players (host and guest), including the settings `coop_host` and `coop_guests` with a real guest.
- Whether the game ever sets the two values itself while you play. The mod follows such a change and logs it (at most 6
  lines `the game changed a speed value itself`).

## Install

Needs UE4SS 4.0.0 and DCT ModKit 0.2.1 or newer (see the [main README](../README.md#installation)).

1. Copy the folder to `DataCenter Tycoon\DCTMods\FastFeet`, so that `DCTMods\FastFeet\mod.json` exists.
2. Restart the game (Lua code is not reloaded while the game runs).
3. `ue4ss\UE4SS.log` shows `[FastFeet] Fast Feet 1.0.0 loaded`, and after loading a save `own character: walking 160 -> 240 …`.

## Turn off / remove

- Off while playing: <kbd>F8</kbd>.
- Off for good: in `DCTMods\load_order.txt` add the line `-FastFeet`, restart the game.
- Remove: delete the folder `DCTMods\FastFeet`. The game's own speed is back at once, nothing is stored in the save.

## Problems

Turn all mods off before reporting game bugs. Problems with this mod: [GitHub issues](https://github.com/shinobiofgloom/datacenter-tycoon-mods/issues) or the
mod-support channel of the game's Discord.

## License

[MIT](../LICENSE)
