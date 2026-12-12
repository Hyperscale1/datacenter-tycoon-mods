# Changelog

Versions follow `MAJOR.MINOR.PATCH`. Each mod has its own version (see its `mod.json`).

## SLA Diagnose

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

### 1.0.0 – 2026-12-13

First public release.

- Sets the limits of the four distributor sizes (game: 20 / 50 / 200 / 400 kW). Default: size 4 takes 1200 kW, the others stay as in the game.
- Every size adjustable in `config.json` (20–4000 kW, never below the game's value), with a settings list for the DCT Launcher 0.3.0 or newer.
- The game uses the same table for all distributors, so network switches of the same size get the new value too.
- Host only.
