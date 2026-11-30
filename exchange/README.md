# Temporary research-data exchange

This directory is a temporary inbox for raw captures and diagnostic data produced during Front Mission 3 / PCSX-Redux / DuckStation research.

## Curated analysis notes

- [IDATA Splitter and resource table analysis](../docs/research/IDATA_SPLITTER_AND_RESOURCE_TABLE.md) — preliminary reverse-engineering notes for the IDATA splitter, `table.ini`, 3DBlock groups, and animpack groups.

## Where to upload

Put new, unprocessed files in [`incoming/`](./incoming/).

Examples:
- GPU / primitive capture CSV files
- RAM or VRAM maps and dumps (only when safe to share)
- short diagnostic logs
- small supporting notes describing the capture

## Naming

Use descriptive names with the scene and capture duration, for example:

- `title_menu_60f.csv`
- `name_entry_100f.csv`
- `battle_hud_50f.csv`
- `dialogue_portrait_60f.csv`

Avoid overwriting earlier captures. Add a suffix such as `_02`, `_03`, or a date when repeating a test.

## Capture notes

For each upload, add a short note in the commit message or alongside the file:
- game build / translation (currently target: PSCD.ru / Piligrimus Team v1.0 based on SLUS-01011)
- emulator and relevant settings (PCSX-Redux version, 8 MB RAM, Dynarec/interpreter, widescreen settings if applicable)
- exact scene and what was visible
- capture duration and script name
- any unusual behavior or known limitations

## Temporary-area rules

- This is a staging area, not the curated knowledge base or final patch.
- Raw files should remain unchanged after upload; analysis and cleaned derivatives belong in separate files.
- Once a dataset has been analyzed, record durable findings in the project documentation before considering the raw capture disposable.
- Do not upload copyrighted game discs, BIOS files, full game assets, memory-card images, save files, or personal data.
- Git history retains uploaded files even if they are later deleted from the current directory. Do not treat deletion as secure erasure.


## Current inbox audit (2026-11-30)

The PCSX-Redux Lua recorder scripts have been moved into the curated research archive:
- `stationary_capture.lua`, `movement_compare.lua`, `tutorial_rotation_capture.lua`
- supporting tools: `analyze.lua`, `dump_packets.lua`, `dump_packets_v2.lua`, `probe.lua`

Their immutable archived copies and usage notes are in [`docs/research/scripts/`](../docs/research/scripts/README.md). Do not re-upload working copies here; new versions belong in the archive under a new version/date.

The remaining items in `incoming/` are **not classified as disposable**. They are retained pending a separate content/license/utility review:
- `FM3_UI_Animation_RAM.zip`, `FM3_UI_Animation_frames.csv` — animation-related data and index/manifest.
- `IDATA Splitter.exe`, `__init__.py`, `fm3_3dblock_importer_v1_0_0.7z` — external tools/source/archive; related preliminary analysis is in the IDATA splitter note.
- `items.tim`, `table.ini` — resource/texture and table data requiring provenance and format notes.
- `image_2026-11-30_*.png` — three supporting screenshots; retain until linked to a specific experiment or declared redundant.

No binary, archive, texture data, or screenshot was deleted as part of this cleanup. The inbox remains a quarantine/staging location for items whose provenance or role has not yet been fully verified.
