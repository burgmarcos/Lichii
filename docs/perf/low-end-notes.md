# Low-end laptop performance notes

Hardware: i7-12700H (6P+8E, 20 threads), 24 GB (8 GB 3200 + 16 GB 2667, mismatched), RTX 3050
Laptop 4 GB (2100 MHz cap, 95 W), Windows 11. The host drives an HDMI dummy plug (`DISPLAY9`,
EDID HDP-V104) at 1920x1080@60 and is streamed with Sunshine/Moonlight, so the game always runs
fullscreen at the host mode.

Everything below is Mario Kart World 1.8.0, 150cc Grand Prix, 24 karts, driven by an automated
menu macro and then left to auto-drive, so runs are comparable between sessions.

## Harness

| Script | Purpose |
|---|---|
| `bench-lichii.ps1` | Applies a named preset to `qt-config.ini` (`-ApplyOnly` to just write it) |
| `run-gp.ps1` | Focuses the game window and walks the menus into a 150cc Grand Prix |
| `game-tap.ps1` / `game-combo.ps1` | Key taps / combos with attach-thread focus (`-Match` for the window title) |
| `game-shot.ps1` | Screenshot of the game window |
| `perf-summary.ps1` | Parses `Nx2StutterSummary` lines: FPS, over-33 ms count, p99 |
| `sweep-lichii.ps1` | Runs a config matrix end to end and appends a CSV |
| `test-autoassign.ps1` | Creates a ViGEm pad and checks the Player 1 auto-assign path |
| `test-build596.ps1` | Repeats the Fast Fusion input / FlyHigh checks on the public build |
| `ff-focus-test.ps1` | Focuses the game window over other apps and drives it with a ViGEm pad |
| `ff-ds4-test.ps1` | Same, with a virtual DualShock 4 (the DS4 report on #3309) |
| `flyhigh-windows.ps1` | Enumerates every process window while the FlyHigh boot hangs |
| `sunshine-tune-elevated.ps1` | Writes the Sunshine encoder profile (needs elevation) |

Runs use `EDEN_NX2_STUTTER_TRACE=1`; the emulator logs one
`Nx2StutterSummary window_s=... frames=... over33=...` line every ten seconds. `frames=` counts
**game** frames, not frame-generation output: the `FrameGeneration LogActivity` lines carry the
presented rate.

### Noise

A 24-kart Grand Prix rotates through four courses with different load, so single runs of the same
configuration spread over ~5 FPS here (51.3 vs 46.2 for the same build and settings). Only deltas
larger than that are meaningful: resolution (35 vs 48), `render_thread` (43 vs 48), Boost (33 vs
48). Treat a 2 FPS difference between two single runs as unresolved.

### Traps

1. `qt-config.ini` ignores `key=value` while `key\default=true` is present. A script that changes
   a setting must write both lines.
2. The final "Start Grand Prix?" prompt needs one more A press than the rest of the menu flow; the
   macro sends a spare A afterwards, harmless in the race.
3. `LICHII_TESTS` is off by default (`set(BUILD_TESTING OFF)`), so `--target tests` does not exist
   until the tree is configured with `-DLICHII_TESTS=ON` (that reconfigure rebuilt ~1,400 objects).

## Building

Two toolchains share this source tree:

- **Standard (MSVC)**: `build-lichii-configure.bat` then `build-lichii-build.bat`; output
  `C:\Users\mrburg\build-lichii\bin\lichii.exe`, deployed to `Z:\Games\Switch\Lichii`. This is what
  the Sunshine apps run.
- **Direct NVN (clang-cl)**: `configure-clang-direct.bat` then `build-lichii-clang.bat` with
  `ENABLE_NVN_DIRECT=ON`. The direct renderer's C sources are GNU C and do not compile with
  `cl.exe`, so it needs clang-cl (23.1.7 here). Enable it at run time with
  `EDEN_NX2_NVN_DIRECT=1` or the per-game `nvn_direct_renderer` setting.

A branch switch invalidates both trees; rebuild the one you are testing. See
`docs/workspace/repositories.md` for the repository layout.

## Results (MKW, host = output resolution, 100 % scaling, stock clocks)

| Output | Internal | Filter | AA | FG | Game FPS | VRAM | GPU | Temp |
|---|---|---|---|---|---|---|---|---|
| 2560x1440 | 1x | ScaleForce | SMAA | - | 35.1 | 3.0-3.5 GB | 63-75 % | 86 C |
| 2560x1440 | 0.75x | FSR3 | - | - | 43.2 | 3.4 GB | 65 % | 80 C |
| 2560x1440 | 0.75x | FSR3 | - | OpticalFlow@60 | 30-33 (55-60 presented) | 3.6 GB | 66 % | 85 C |
| 2560x1440 | 0.75x | FSR3 | - | - (+clock boost) | 35.6 | 3.4 GB | 89 % | 86 C |
| 1920x1080 | 1x | ScaleForce | - | - | **48.6 / 48.5** | 3.5 GB | 41-48 % | 82 C |
| 1920x1080 | 0.75x | FSR3 | - | - | 44.4 | 3.5 GB | 42 % | 81 C |
| 1920x1080 | 1x | ScaleForce | - | OpticalFlow@60 | 37-52 (52-60 presented) | 3.5 GB | 58 % | 85 C |

- The **output resolution** is the lever: 1080p is +38 % over 1440p and halves the GPU load.
- **Upscaling only pays when it also removes a 1440p present.** At 1080p output, FSR3 from 0.75x
  is slower than native 1x: the filter pass costs more than the saved pixels.
- **Frame generation does not raise the simulation rate.** It fills 60 from a 37-52 FPS
  simulation, at the cost of ~10 ms latency, ~15 W and 5 C.
- At 1080p the GPU is not the limit (41-48 %); the gap to 60 is Dynarmic throughput.

## Settings sweep (1080p native, six windows each)

| Config | FPS | over-33 ms | GPU | Temp |
|---|---|---|---|---|
| defaults (control) | 48.3 | 32 | 52 % | 81 C |
| `cpu_accuracy=Unsafe` | 49.0 | 27 | 62 % | 85 C |
| **`fast_cpu_time=Boost`** | **33.4** | **561** | 41 % | 81 C |
| `native_async_draws=Skip` | 46.8 | 28 | 46 % | 84 C |
| `frame_pacing_mode=Target_60` | 45.7 | 44 | 59 % | 83 C |
| `use_reactive_flushing=false` | ~48 | 10-17 | 47 % | 83 C |
| `scaling_filter=NearestNeighbor` | 46.3 | 6-23 | 48 % | 83 C |

The stock defaults are already right here; everything else is noise or worse. The one real bug was
`fast_cpu_time=Boost` halving the rate (below).

## Upstream trains and the two regressions found

| Build / setting | FPS |
|---|---|
| base c65b81b4 | 48.3 / 48.5 / 48.6 |
| train c711f401d6, `render_thread=true` (new default) | **43.3** |
| train c711f401d6, `render_thread=false` | **47.7** |
| train faafd6d700 + our fixes, `render_thread=false` | **51.3 / 46.2** (two runs) |
| tip 42783bc7dc + our fixes, `render_thread=false` | **49.6 / 43.0** (two runs) |

The rebased train shows no regression on this title (51.3 and 46.2 across two runs; see the noise
note above). `render_thread` on by default costs ~10 % on this laptop: the pinning plan already
reserves two of the six P-cores (front and back), and dedicating a third to GPURender takes one
from the multicore guest, which is the actual limit. Reported as #3307; keep
`render_thread=false` here.

The 77 commits after c711f401d6 are stability work on the same train (GPUBack deadlock and read
guards, DKB/OoT unlend, XC3 and Metroid Prime 4 NUP/GOB fixes, FlyHigh engine v0.15.3 with the
ABI 1.4 loader that rejects an older `flyhigh.dll`, CI build-time cuts) and rebased onto our twelve
commits with two trivial conflicts in the game-list headers (`IsScanEnabled` vs `DetachWorker`).

## Guest clock (fast_cpu_time) - fixed in #3314

`CoreTiming::GetClockTicks()` scales the guest counter by the configured clock, but
`KHardwareTimer::GetTick()` returns raw host nanoseconds, and the SVCs added the guest's timeout
straight to it. With Boost the two bases drifted by 1734/1020, so a guest that sleeps to a deadline
taken from its own counter slept that much too long.

`GuestNsToHostNs()` (inverse of the counter scale, speed limit included) is applied at the five SVC
sites; the test `[core][timing]` pins it. Result: **Normal 47.7 -> 47.6** (no regression), **Boost
33.4 -> 36.2**, with the first windows after the start at 45-52. Boost still trails Normal because
the counter itself outruns the vblank a 60 Hz racer is paced by.

## Raw ends that did not pay

- **GPU clock cap** (`nvidia-smi -lgc 210,1000`, elevated): GPU falls to 74 C / 23 W but the game
  drops to **41.0 FPS** (from 47.6) - the GPU needs its clocks even at 45 % average use. Clocks
  restored with `-rgc`. There is no thermal headroom to steal from the GPU.
- **CPU/GPU clock Boost + `force_max_clock`**: 35.6 FPS, GPU 89 %, 86 C (worse than stock).
- **Filter choice at 1x** is noise; there is no free win in bypassing the window-adapt pass.

## Fast Fusion (Switch 2, the DLSS title)

The one title the host-side DLSS replacement is written for (`dlss_contract.h`,
`fire_emblem_upscale.h`: `FastFusionPrepassProgramKey`, `FastFusionOutputProgramKey`).

- Boots and presents the title at 60 Hz (`nx2:vi2` 600 presents, "100% of real time at 60 Hz").
- **Never accepts input**: keyboard mappings and a ViGEm pad bound through auto-assign both leave
  it on the "L+R" prompt, with the window focused and pausing disabled, while MKW on the same build
  takes the same mappings. Reproduced on the **public build-596** (Clang 22.1.8), so it is not our
  input patches (#3309, log linked there).
- The Streamline/DLSS runtime is installed (`%APPDATA%\lichii\streamline`: `sl.interposer.dll`,
  `sl.dlss.dll`, `sl.common.dll`, `nvngx_dlss.dll`). DLSS SR works on this Ampere card; DLSS-G is
  Ada+ and falls back to OpticalFlow. The DLSS-vs-FSR A/B needs a race, so it waits on #3309.

## FlyHigh

`frame_gen_type=3` never reaches `Booting game` when `%APPDATA%\lichii\flyhigh` holds only
`flyhigh.dll` (8,289,280 bytes); the window stays at the library and the log stops after the
game-list scan. An entirely empty folder hangs identically. Reproduced on build-596 (#3237).
OpticalFlow is unaffected.

## Boot-by-path scan wait (#3175)

Direct launches wait for the game-list scan so updates/DLC reach the content provider. A 30 s
failsafe boots anyway. Three review findings fixed on that branch:

- The failsafe used to call `SetScanEnabled(false)`, whose `Stop()` waits on
  `processing_completed` with no deadline, freezing the GUI on a scan stuck in a filesystem call.
  It now detaches the worker (`RequestStop` + wait-then-`deleteLater` on a pool thread).
- A detached worker still writes `ManualContentProvider` from the pool thread, so that container
  is now guarded by a recursive mutex (separate commit, so it can be taken independently).
- `ProcessingFinished` was replaced by `WaitForFinished()`: the old queued `deleteLater` could run
  while `run()` was still touching `this`.

## Sunshine profile

Sunshine 2026.914 (LizardByte), one display (`\\.\DISPLAY9`, the dummy), HEVC NVENC. Tuned for a
CPU-bound game on a 4 GB GPU, so the encoder stays cheap:

```
dd_configuration_option = ensure_primary
gamepad = x360
encoder = nvenc
fps = 60
nvenc_preset = p1
nvenc_twopass = disabled
av1_mode = 0
```

- `p1` + `two-pass disabled` is the least NVENC work; at 1080p60 the visual difference is small and
  it keeps power/heat for the emulator.
- `av1_mode = 0`: the RTX 3050 has no AV1 encoder, so offering it only invites fallbacks.
- HEVC is what the server negotiates (`NvEnc: created encoder v1301 HEVC P1`); set the client to
  1080p60 and 30-50 Mbps for a HEVC stream of this content.
- Sunshine runs elevated on this host; the config lives in `C:\Program Files\Sunshine\config` and
  needs an elevated write (`sunshine-tune-elevated.ps1`), then an elevated restart.

## What actually helps this laptop

1. Host display at the game's output resolution (1080p, not 1440p): +38 %.
2. Internal scale 1x when the output is already 1080p; do not upscale.
3. Default clocks and frame pacing; `render_thread=false` on 6P+8E.
4. OpticalFlow frame generation only when a 60 Hz presentation matters more than latency.

## Related docs

- `docs/community/resident-evil-requiem.md` - the black-screen investigation, Direct NVN result and the nxnative profile.
- `docs/workspace/repositories.md` - remotes, branches and the two build trees.
