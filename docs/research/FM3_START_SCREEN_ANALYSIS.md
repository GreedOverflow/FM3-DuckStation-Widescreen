# FM3 start screen — GPU/DMA dump analysis

**Branch:** `FM3_start_screen`  
**Scope:** Front Mission 3 main startup/title screen only.  
**Explicit exclusion:** FMV/video playback and FMV transition rendering are out of scope. Do not inspect, modify, or draw conclusions from the `.7z` archive in `exchange/incoming/`.

## Target and questions

User-specified target mode to investigate: **512×480i, NTSC, 15-bit**. Treat this as the expected PS1 display/GPU mode to verify against register writes and frame data, not as a fact already proven by the supplied capture metadata.

Goals:
1. Isolate the actual main startup/title screen interval before any FMV content.
2. Establish display mode and timing from GP1/display-register state and GPU/framebuffer evidence: horizontal/vertical resolution, interlace, NTSC, RGB15.
3. Identify the title-screen 2D layers/primitives and their source packets, coordinates, texture page/CLUT, draw area/offset and ordering.
4. Determine why DuckStation Widescreen stretches or otherwise changes the screen's proportions, and formulate a correction that preserves intended geometry.
5. Keep measured facts separate from interpretation and hypotheses.

## Initial incoming-capture inventory (main branch, 2026-12-04)

Files found under `exchange/incoming/`:
- `FM3_COLD_BOOT_20261202_205639_README.txt`
- `FM3_COLD_BOOT_20261202_205639_timeline.csv`
- `FM3_COLD_BOOT_20261202_205639_boot_to_first_fmv.gpd` (5,360,032 bytes)
- `FM3_COLD_BOOT_20261202_205639_boot_to_first_fmv_gpu_dma_events.hwe` (6,302,840 bytes)
- `FM3_COLD_BOOT_20261202_205639_first_fmv_boundary.ppm` (230,415 bytes)
- `FM3_COLD_BOOT_20261202_205639_first_fmv_boundary_ram.bin` (8,388,608 bytes)
- `FM3_ColdBoot_To_FirstFMV.7z` — **explicitly excluded; do not open, download, extract, modify, or otherwise touch**
- unrelated earlier PNG captures and `.gitkeep`.

Capture README reports:
- GPD and GPU/DMA HWE started automatically at script load.
- Stop was manually marked at the first visible frame of the first FMV.
- RAM snapshot size: 8 MiB.
- HWE event count: 196,963; full flag false.
- No game RAM or GPU command modification.

Timeline reports:
- Operator marked first-FMV boundary at CPU frame 269 / 2,750,171,979 cycles.
- Screenshot at that boundary is 320×240, 3 bytes per pixel.
- RAM snapshot starts at `0x800000`.
- GPU dump stopped at 4,857 frames.
- HWE capture ended at 196,963 events; `hwe_full=false`.

**Important limitation:** the supplied screenshot/timeline are explicitly boundary-at-first-FMV artifacts. They do not by themselves establish the title-screen image or its display mode. The 320×240 RGB24 screenshot is a host-side capture format and must not be confused with the PS1 GPU's native 15-bit framebuffer/display mode.

## Current analysis status

- [x] Inventory incoming directory without touching the 7z archive.
- [x] Record capture metadata and timeline boundary.
- [ ] Obtain/read the binary GPD and HWE streams and parse their format.
- [ ] Find the exact title-screen interval before the first-FMV boundary.
- [ ] Extract GP1(08h) display-mode writes, GP1(05h) display start, GP1(06h/07h) ranges, GP1(03h) display disable, and relevant GP0 drawing commands.
- [ ] Confirm 512×480i / NTSC / 15-bit from observed register values and corroborating framebuffer evidence.
- [ ] Classify title-screen packets and trace coordinate generation / submission path.
- [ ] Compare 4:3 and DuckStation Widescreen output; derive a tested aspect correction.
- [ ] Validate one minimal correction, then document regression conditions.

## Aspect-ratio analysis rules

Do not assume that a single universal 0.75 horizontal scale is correct for this screen. First determine whether the startup screen is:
- a 512×240 logical drawing area displayed interlaced as 512×480;
- a true 512×480 interlaced framebuffer/display configuration;
- or another combination of drawing resolution, display range, and output scaling.

Measure geometry using known screen landmarks and GPU packet coordinates. Separate:
- coordinate correction (primitive vertices / draw offsets);
- texture sampling and UV behavior;
- display-mode and horizontal display-range scaling;
- emulator-side aspect/output scaling.

A proposed correction must preserve circles, logo typography, text glyphs, and intended spacing without changing FMV behavior. Do not apply a correction to FMV or its transition.

## Evidence labels

Use **Measured** for register/packet/framebuffer values; **Verified** only after repeatable reproduction; **Inference** for interpretation of measured data; **Hypothesis** for candidate mechanisms. Include capture limits and exact frame/event ranges for every conclusion.
