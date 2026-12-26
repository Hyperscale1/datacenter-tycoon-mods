# Tests

Checks of the co-op logic, without the game. In the folder of this repository, with Lua 5.4:

```
lua tests/run.lua
```

`mock.lua` is a small stand-in for the game and the DCT ModKit: a host and a guest, each with its own objects, settings and
clock, and the one list the game sends from the host to its guests. The tests load the real mod files into it.

What they show: the mods do the right thing **if** the game behaves as described in the ModKit's `docs/coop.md`. They do
not show that it does. That needs the game with at least two players:

1. **All mods, same versions, on both PCs.** Host loads a save, guest joins, host saves, guest leaves and joins again.
   `UE4SS.log` of the guest should show `co-op: using the host's settings: …` for Cable Management, Power Strip Plus and
   Big UPS, and no `WARN` or `ERROR` lines of these mods on either PC.
2. **Host changes a setting** (<kbd>Ctrl</kbd>+<kbd>F7</kbd>) while the guest is there: does it arrive, or only after joining again?
3. **Guest leaves and loads an own save:** its own settings count again.
4. **Cable Management:** the guest stacks a shelf, lays a cable on a full shelf, looks at a lifted cable.
5. **Power Strip Plus** with 10 combiner inputs: places of inputs 6–10 on the guest's screen, guest plugs a cable there.
6. **Big UPS:** capacity shown on the guest's PC.
7. **Fast Feet** with `coop_guests`: guest walks and sprints without being thrown back; then <kbd>F8</kbd> on the host.
8. **Fiber Cabinet:** guest builds one, installs modules, uses sockets, takes the uplink in hand, moves and sells it.
9. **SLA Diagnose:** no burst of toasts when the guest joins a save with old SLA events.
10. **Auto Counteroffer:** one answer per offer; a guest answers the banner first.
11. **Host with the mods, guest without them**, and the other way round.
