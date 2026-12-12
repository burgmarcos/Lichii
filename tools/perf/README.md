# perf harness

Scripts used to measure Lichii on the Z: host (i7-12700H + RTX 3050 Laptop 4 GB, HDMI dummy,
Sunshine/Moonlight). They contain machine-specific paths (`C:\Users\mrburg\...`, `Z:\Games\...`)
and are checked in as a record of the measurement setup, not as a portable tool.

- `bench-lichii.ps1` - writes a named preset into `qt-config.ini` (`-ApplyOnly` to stop there).
- `sweep-lichii.ps1` - runs `sweep-configs*.txt` end to end and appends a CSV per config.
- `run-gp.ps1` - focuses the game window and walks the menus into a 150cc Grand Prix.
- `game-tap.ps1`, `game-combo.ps1`, `game-shot.ps1` - key taps, combos and screenshots with
  attach-thread focus (`-Match` selects the window title).
- `perf-summary.ps1` - parses `Nx2StutterSummary` lines into FPS / over-33 ms / p99.
- `test-autoassign.ps1` - creates a ViGEm pad and verifies the Player 1 auto-assign path.
- `test-build596.ps1` - repeats the Fast Fusion input and FlyHigh checks on the public build.
- `ff-ds4-test.ps1` - the same with a virtual DualShock 4.
- `flyhigh-windows.ps1` - lists every window the process owns while the FlyHigh boot hangs.
- `prune-fork-batches.ps1` - deletes fork branches whose tip already exists upstream.
- f-focus-test.ps1, f-pad-test.ps1 - focus the game over other apps and drive it with a
  virtual pad (Fast Fusion does not take keyboard input).
- `sunshine-tune-elevated.ps1`, `sunshine-restart2-elevated.ps1` - write the Sunshine encoder
  profile and restart the elevated server (UAC elevates without prompting on this host).

Measurements run with `EDEN_NX2_STUTTER_TRACE=1`. `Nx2StutterSummary frames=` counts game frames,
not frame-generation output.

Findings and the numbers these scripts produced are in `docs/perf/low-end-notes.md`.
