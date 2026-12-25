# Fiber Cabinet

*Data Center Tycoon mod for the DCT ModKit · version 2.1.0 · [Deutsch](README.de.md)*

*Unofficial mod, not verified by the developer of Data Center Tycoon.*

A network cabinet that **is a real rack of the game**: a copy of the storage array. You build it empty, open the
game's own rack menu with <kbd>E</kbd> and install a power supply, an uplink module and up to six port modules,
exactly like drives. Every port module gives the cabinet 8, 12 or 16 network sockets on its front, for racks or
switches. In co-op every player needs the mod (see [Co-op](#co-op)). Needs the DCT ModKit 0.6.0 or newer.

<p align="center">
  <img src="../screenshots/fiber-cabinet-overview.jpg" alt="A Fiber Cabinet with six port modules and a power supply between storage racks; its screen shows Running" width="100%">
  <br><sub>A Fiber Cabinet with six port modules (game UI in English)</sub>
</p>

Tested on 16 December 2026 with game build 27393617, UE4SS 4.0.0 and DCT ModKit 0.6.1 and 0.8.1, in single player.

## Parts

| Part | Place in the rack menu | Effect | Price | Power | From level |
|---|---|---|--:|--:|--:|
| Fiber Cabinet | build menu, tab *Cable management* | empty rack, base load 250 W | 15,000 $ | 250 W | 5 |
| Power supply | power supply | the game's six power supplies | 120 … 9,000 $ | – | 1 … 8 |
| Uplink Module 1G | controller | needed; capacity class 2 | 800 $ | 15 W | 5 |
| Uplink Module 10G | controller | capacity class 3 | 30,000 $ | 25 W | 7 |
| Port Module 8 | bay 1–6 | 8 sockets (2 rows of 4) | 900 $ | 40 W | 5 |
| Port Module 12 | bay 1–6 | 12 sockets (2 rows of 6) | 2,400 $ | 70 W | 7 |
| Port Module 16 | bay 1–6 | 16 sockets (2 rows of 8) | 4,800 $ | 100 W | 8 |

<p align="center">
  <img src="../screenshots/fiber-cabinet-front.jpg" alt="Front of a Fiber Cabinet: six port modules with 16 sockets each, numbered 1 to 6" width="100%">
  <br><sub>Six Port Modules 16: 96 sockets</sub>
</p>

A full cabinet has up to 96 sockets. Prices and power are what the rack menu charges in the cabinet (a bay of the
storage array takes two drives, so the parts file holds half of it). The modules never fail and store nothing.
The sockets of the 12 and 16 modules are smaller copies of the game's socket (2/3 and 1/2 size), so they fit on
the module's front.

## How to use it

1. Build the cabinet. It is empty: no modules, no sockets.
2. <kbd>E</kbd> on the cabinet opens the game's rack menu. Install a power supply, an uplink module and port modules.
   The cabinet's menu offers only these (and power supplies); normal storage arrays do not offer the cabinet's modules.
3. Plug the power cable and the uplink into the cabinet's sockets at the back, as at any rack.
4. Take a cable at one of the sockets on the front (<kbd>E</kbd>) and plug it into a rack or switch.

### Power rule

When the cabinet does not run (switched off, no power, power supply overloaded, no uplink module, a network failure),
everything behind it shows *No Network*. The rack menu shows the game's own reason. When it runs again, so does
everything behind it.

### Capacity

The cabinet works like a network switch: how many racks it carries depends on its **capacity class**, the same classes
a switch reaches with <kbd>U</kbd>. Uplink 1G = class 2, Uplink 10G = class 3. The number of racks per class comes from
the game's table (20 / 50 / 200 / 400 racks for classes 1–4). Too many racks behind it: the game holds racks back, as at
any switch. The cabinet itself takes one of these places (it gets its own network from them). <kbd>U</kbd> does nothing on
the cabinet; the uplink module is its upgrade.

**With Power Strip Plus:** that mod changes the game's table for **every** distributor, network switches included.
The Fiber Cabinet only chooses the class, so the cabinet follows whatever the table says: with Power Strip Plus'
defaults (20 / 50 / 200 / 1200) nothing changes for classes 2 and 3; with higher values (e.g. 200 / 500 / 2000 / 4000)
the cabinet carries 500 racks with 1G and 2000 with 10G. The two mods work with or without each other.

### Swapping and taking out modules

Swap and take out modules in the rack menu like drives: the game pays the price back (or charges the difference).
A cable stays on a socket as long as that socket exists. When a port module is taken out, or swapped for one with fewer
sockets, the cables on sockets that are gone are unplugged, like the cables of a removed switch: the racks there show
*No Network*.

### Moving and selling

- <kbd>G</kbd> moves the cabinet like any rack; sockets, modules and cables come with it.
- Hold <kbd>X</kbd>: the game asks *sell rack with its contents?* and pays back the full price of the cabinet, its modules
  and its power supply. The sockets go with it, and the racks behind it go offline.
- Both also work while you aim at a socket: they act on the cabinet. (The card at a socket still shows the game's
  *Cannot be removed*; hold <kbd>X</kbd> anyway. The mod follows the default keys G and X.)

### Faults

The cabinet has the faults of its kind of rack, the storage array, and that means **none**: in the game storage arrays
get no network failures (they have no network panel, measured), and the port and uplink modules never fail. Should the
game ever report a network failure at the cabinet, the racks behind it go offline until it is over, as with no power.

## Removing the mod (removal switch)

Without the mod, a save loses its Fiber Cabinets **without any money back** (the game cannot load them), and the racks
behind them lose their network. So before removing the mod:

1. Turn on **Removal switch: sell all cabinets** (settings in the ModRack Launcher, or `"remove_all": true` in `config.json`).
2. Load your save. The mod sells every Fiber Cabinet with its modules and power supply for the full price and says how
   much came back. While the switch is on, every save you load is handled the same way, and new cabinets are sold too.
3. Save, quit, remove the mod.

## Settings

| Setting | Default | Meaning |
|---|---|---|
| `lang` | `auto` | language of names and descriptions (`auto` = like the game, `en`, `de`); read at game start |
| `remove_all` | `false` | removal switch (see above); read at every load |

## How it works (short)

Racks have no outputs in the game. So every cabinet holds an invisible network switch, the *core*: no model, no
collision, never in the build menu, cannot be moved, sold or upgraded on its own. Its outputs are the sockets on the port
modules; the uplink in the cabinet's socket is moved into the core while the cabinet runs. The core moves with the
cabinet and is removed with it. Once per loaded world the mod writes a **self-check** into `UE4SS.log` (definitions,
parts, unlock levels, capacity table, every cabinet with core, sockets, uplink and class): `self-check: OK` or the
problems.

## Co-op

`multiplayer: any`. **Every player needs the mod in the same version**, because the cabinet and its modules exist only
where the mod is loaded. The host runs the cabinets: it makes and links the hidden switch, checks parts, power and
capacity, names and sells. A guest's mod only sets the look and the sockets on that PC and never changes the game's state.

**Not tested with real players yet**, only with simulated ones (`tests/`). Not known: what a guest without the mod sees, and whether the game lets
guests use all 96 sockets. A part that does not belong is taken out again by the host after about two seconds, whoever
installed it. The mod's extra help at the cabinet's network socket only reacts to the host's own player, and <kbd>X</kbd>
at a socket may be refused for guests: aim at the cabinet itself. With another player in the game the host gets one
notice per world. Nothing extra is written to the save for co-op.

## Limits

- **Without the mod the cabinets are gone:** a save loaded without the mod loses its Fiber Cabinets with their modules
  and power supply, without money back, and the racks behind them lose their network. Use the removal switch first
  (see above).
- The modules look like drive sleds (the ModKit copies a part with the look of its base).
- The rack menu still says *Controller* and *Bay*; the part filter of the menu is a workaround (rows may flash for a
  moment). If a wrong part gets into a rack anyway, it is taken out again with the money back.
- While you aim at a socket, the card shows the game's *Cannot be removed*, and on the first press of <kbd>X</kbd> the same
  hint may flash. Holding <kbd>X</kbd> still sells the cabinet.
- <kbd>G</kbd> and <kbd>X</kbd> at a socket follow the default keys. If you changed these keys in the game, aim at the
  cabinet itself instead.
- The cabinet takes one place of its own capacity class (see *Capacity*).
- The picture on the cabinet's build card uses ModKit internals (checked with 0.6.0, 0.6.1 and 0.8.1). If a later ModKit changes
  them, only the picture is missing; the log then says so.
- Co-op: not tested with real players, see [Co-op](#co-op).
- A game update can change what the mod relies on. The self-check in `UE4SS.log` then shows what is wrong.

## Credits

Built on the DCT ModKit by MajinBarx (parts, buildables, extra outputs).
