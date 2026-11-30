# Tactical Battle HUD Layout

**Document type:** frame-layout and primitive inventory  
**Game:** Front Mission 3  
**Observed state:** tactical battle phase, first tutorial mission; contextual prompt «□ Выбрать оружие» is displayed  
**Capture reference:** GPU Logger, Frame 12688  
**Screenshot:** [BATTLE_FORECAST_HUD_FRAME_12688.png](docs/reference-frames/BATTLE_FORECAST_HUD_FRAME_12688.png) — visual reference for the documented tactical battle HUD in the first tutorial mission.  
**Logical display space:** 320 × 240  
**Status:** working research record; values below are observations supplied during the investigation unless explicitly marked as interpretation.

## 1. Naming

Use **Tactical Battle HUD** as the short, stable name.

Full descriptive name: **Tactical Battle HUD — paired status panels and central 3D viewport**.

This name identifies the two-participant comparison layout. The screenshot is from the first tutorial mission; «□ Выбрать оружие» is a contextual tutorial prompt reminding the player to use the shotgun and fist, not the name of a weapon-selection screen or a separate screen mode.

**Working layout hypothesis:** the paired upper/lower status panels around a central 3D battle viewport may be a common composition across battle scenes, not a feature unique to the tutorial. The current screenshot and primitive inventory directly document this tutorial battle state only; other battle phases should be checked before treating every panel, coordinate, or primitive sequence as universal.

## 2. Screen composition

The screen is arranged as two horizontal status panels surrounding a central 3D tactical scene.

| Region | Logical coordinates | Contents |
|---|---:|---|
| Context/action header | Y 15–33 | Framed context label «Выбрать оружие», □ button prompt |
| Upper panel — target/opponent | Y 33–75 | Target part HP, opponent weapon and AP information, AUTO PILOT label or pilot portrait |
| Central scene | Y 75–188 | 3D tactical map, Wanzers and range/targeting presentation |
| Lower panel — player/attacker | Y 188–235 | Player pilot portrait, available AP and attack cost, selected weapon, own part condition |

The upper and lower panels form a paired comparison: opponent above, player below. Their contents are broadly analogous, but should not be assumed to be exact geometric mirrors.

### 2.1 Context header plaque «Выбрать оружие»

The supplied screenshots are reported to show the layered construction of the contextual tutorial-prompt plaque in the Ordering Table / packet region 0x8013ABC4 .. 0x8013AB18. The assembly resembles a classic nine-slice (9-patch) window: background layers, horizontal stretches, side/corner pieces, then button prompt and text.

**Overall bounds:** approximately X 6–316, Y 15–33.

#### Background layers

Two overlapping TILE rectangles form the dark translucent backing:

| Packet address | Type | Screen rectangle | Color | Blend |
|---|---|---|---|---|
| 0x8013ABC4 | TILE | X 8–312, Y 17–30 (304 × 13) | RGB(64,64,64) | Semi-transparency |
| 0x8013ABB4 | TILE | X 8–312, Y 17–30 (304 × 13) | RGB(0,0,1) | Semi-transparency |

The second dark layer is reported as drawn over the first to produce the final backing shade/depth.

#### Horizontal frame strips

| Packet address | Part | Screen rectangle | Source texture |
|---|---|---|---|
| 0x8013ABA0 | Upper horizontal strip | X 6–314, Y 15–17 (308 × 2) | VRAM X 960, V 0 |
| 0x8013AB8C | Lower horizontal strip | X 6–314, Y 30–33 (reported 306 × 3) | VRAM X 960, V 4 |

The supplied interpretation is that the horizontal pattern has no meaningful horizontal detail and is extended across the plaque using GPU Texture Window / wrapping behavior. The exact Texture Window parameters and sampling behavior should be checked against the captured GPU state before treating this as a confirmed general-purpose tiling rule.

#### Side and corner pieces

| Packet address | Part | Screen rectangle | Size | Source texture |
|---|---|---|---:|---|
| 0x8013ABE0 | Upper-right end piece | X 312–316, Y 15–30 | 4 × 15 | Not specified |
| 0x8013AB6C | Left vertical frame | X 6–10, Y 16–32 | 4 × 16 | VRAM X 962, V 0 |
| 0x8013AB4C | Lower-right corner piece | X 312–316, Y 30–33 | 4 × 3 | VRAM X 961, V 4 |

#### Button prompt and title text

- Button prompt packet: 0x8013AA14.
- Square button icon «□» at X 11–23, Y 18–30 (12 × 12).
- Reported source: VRAM X 928, V 12; CLUT (912,209).
- The supplied VRAM screenshot reportedly shows the PS1 button-icon atlas containing ○, ×, △ and □, each 12 × 12 source pixels.
- The final letter «е» of «Выбрать оружие» is reported at packet 0x8013AB18, screen X 102–108, Y 18–30 (6 × 12), texture X 1000, V 28.
- Earlier letters are reported in preceding packets, including 0x8013AB04, 0x8013AAF0, and continuing with a -0x14 packet-address stride.

The icon and title glyphs are textured sprites. Their screen-space destination rectangles and source texture dimensions should be tracked separately.

#### Character-by-character trace of «оружие» and «ь»

Seven additional screenshots are reported to capture the final «ь» of «Выбрать» and the word «оружие» one glyph at a time, in reverse string order (right to left). The reported explanation is that PS1 `addPrim` prepends a primitive to the Ordering Table linked list: the last character added is therefore encountered first during GPU submission. This is a useful interpretation of the observed sequence; the actual OT links/traversal should still be checked before treating screenshot order as a universal rule for this buffer.

| Screenshot order | Character | Packet address | Screen rectangle (X0,Y0) → (X1,Y1) | Size | VRAM UV (U,V) |
|---:|---|---|---|---:|---|
| 1 | «е» | `0x8013AB18` | (102,18) → (108,30) | 6 × 12 | (162,28) |
| 2 | «и» | `0x8013AB04` | (96,18) → (102,30) | 6 × 12 | (216,28) |
| 3 | «ж» | `0x8013AAF0` | (90,18) → (96,30) | 6 × 12 | (174,28) |
| 4 | «у» | `0x8013AADC` | (84,18) → (90,30) | 6 × 12 | (30,40) |
| 5 | «р» | `0x8013AAC8` | (78,18) → (84,30) | 6 × 12 | (228,28) |
| 6 | «о» | `0x8013AAB4` | (72,18) → (78,30) | 6 × 12 | (222,28) |
| — | Space | — | X 68–72 | 4 px advance | — |
| 7 | «ь» | `0x8013AAA0` | (62,18) → (68,30) | 6 × 12 | (192,28) |

All seven glyphs are reported as `SPRT` textured rectangles with 6 × 12 px destination size. Their packet addresses descend in regular `0x14`-byte steps, matching the reported 20-byte packet stride. The inter-word space in this header is 4 px; in the previously documented «ОД атаки 3» line, the gap before «3» is 3 px.

#### Remaining glyphs of «Выбрать» and complete title width

Six further screenshots are reported to show the remaining letters of «Выбрать», proceeding from the final «т» back toward the initial «В». Together with the previously documented «ь» and «оружие» glyphs, this completes the reported character-level inventory of the header title.

| Screenshot order | Character | Packet address | Screen rectangle (X0,Y0) → (X1,Y1) | Size | VRAM UV |
|---:|---|---|---|---:|---|
| 1 | «т» | `0x8013AA8C` | (56,18) → (62,30) | 6 × 12 | (0,40) |
| 2 | «а» | `0x8013AA78` | (50,18) → (56,30) | 6 × 12 | (138,28) |
| 3 | «р» | `0x8013AA64` | (44,18) → (50,30) | 6 × 12 | (228,28) |
| 4 | «б» | `0x8013AA50` | (38,18) → (44,30) | 6 × 12 | (120,40) |
| 5 | «ы» | `0x8013AA3C` | (31,18) → (37,30) | 6 × 12 | (246,28); reported 1 px right-side inset |
| 6 | «В» | `0x8013AA28` | (25,18) → (31,30) | 6 × 12 | (204,16) |

The reported title span is X 11–108, i.e. 97 px from the left edge of the Square button prompt to the right edge of the final «е». The button prompt is the **Square button «□»**, not the Circle button. The title plus prompt is therefore «□ Выбрать оружие» in this capture. The 97 px measurement is the full occupied span; it should not be confused with the text-only advance.

#### DMA/OT transition to the lower player panel

The eighth screenshot in this series is reported to show the queue moving on from the initial title glyph «В» (packet `0x8013AA28`) to primitives belonging to the lower player panel. This is recorded as an observed transition in the captured DMA/Ordering Table sequence; the packet addresses alone do not establish a universal ordering rule beyond this capture.

**Lower full-width backing — TILE**

- Packet address: `0x8013A9FC`
- Screen rectangle: (0,188)–(320,230), size 320 × 42 px
- Color: RGB(0,0,1)
- Semi-transparency blending
- Earlier screen-layout measurement included the lower frame/border down to Y 235; the TILE rectangle itself is reported to end at Y 230.
- Widescreen proposal: preserve the strip's screen-spanning role so it continues to cover the full bottom width; do not treat it as a bounded central-4:3 widget.

**Player weapon-slot backing — TILE**

- Packet address: `0x8013A960`
- Screen rectangle: (140,190)–(202,228), size 62 × 38 px
- Color: RGB(24,24,24)
- Semi-transparency blending
- Reported to frame the player's selected shotgun.
- Its dimensions and color match the previously documented upper opponent weapon-slot backing (62 × 38 px, RGB(24,24,24)); only the screen position differs in the supplied observations.

This lower-panel observation complements the previously recorded upper weapon-slot tile at `0x8013A060`, X 116, Y 35, size 62 × 38. Preserve the distinction between the full-width panel background and the bounded weapon-slot tile when designing widescreen handling.

#### Shared large-text rendering path — current inference

The header title glyphs and the «ОД атаки 3» counter use the same observed primitive family (`SPRT`), destination glyph dimensions (6 × 12 px), and 20-byte packet stride. This strongly supports a common large-text rendering format and is consistent with a shared text-output routine. The captures alone do not yet prove that both strings are emitted by the exact same CPU function; that requires tracing the code that writes/fills these packets.

The currently inventoried Battle Forecast buffer also contains reported `POLY_FT4` portrait data, `POLY_G4`/`POLY_F4` HP-bar geometry, `TILE` panel/frame pieces, and `SPRT` text and small numeric glyphs. This is a structural inventory of observed packet types, not yet proof that every listed primitive is simultaneously live in one buffer lifetime.

**Trace candidate:** a Write Breakpoint may be placed on a character packet such as `0x8013AB18` (the «е» glyph) or on the portrait candidate `0x8013A3EC`, while reopening the weapon-selection menu. The goal is to capture the Assembly instruction responsible for writing the packet. Because the portrait/text address relationship has a previously noted overlap concern, verify the live packet identity and buffer lifetime before interpreting a hit as a shared generator.

#### Widescreen implications (working design proposal)

1. The frame and backing form a nearly full-width context plaque. The proposed layout treatment is to keep the plaque spanning the widened screen rather than compressing the entire 310-pixel frame into the central 4:3 region.
2. The Square icon is square in the reported source and native screen rectangle (12 × 12). Under a horizontal 4:3-to-16:9 stretch it may become wider than tall; a candidate correction is a 9 × 12 destination rectangle, or a separately resampled 9 × 12 source asset. These are proposals, not tested fixes.
3. The title glyphs are reported as 6 × 12 SPRT rectangles. Preserve glyph proportions; do not assume that changing destination width alone is safe, because textured-rectangle sampling may crop or distort the source.
4. The horizontal strips, side caps and corner pieces have different roles. Do not apply one uniform transform to every primitive in the plaque.
5. The plaque is positioned immediately above the upper opponent panel; its full-width behavior should be considered together with the upper panel background, while its icon and text remain bounded content.

The nine-slice classification is a structural interpretation of the supplied primitive inventory. The exact OT traversal order and the full set of packet links should be verified before using the listed RAM addresses as a definitive draw-order sequence.


## 3. Display and drawing state

GPU Logger GP1 observations for Frame 12688:

| Setting | Observed value |
|---|---|
| Drawing Area | X 0–319, Y 0–239 (320 × 240) |
| Drawing Offset | (0, 0) |
| Display Mode | `0x08000001` |
| Horizontal mode | 320-pixel mode; clock divider 8 |
| Vertical mode | 240 lines, progressive NTSC |
| Display color depth | 15-bit RGB555 |
| Display Range X | `0x06c58258`: X0 600, X1 3160; span 2560 GPU clocks = 320 pixels at divider 8 |
| Display Range Y | `0x07040010`: Y0 16, Y1 256; span 240 lines |

These values describe the observed logical drawing/display configuration. They do not by themselves establish how DuckStation's widescreen rendering transforms individual primitive classes.

## 4. Full-width panel backgrounds

### Upper panel

- Primitive address: `0x8013A9A4`
- Type: `TILE`
- GPU code: `0x62`
- Color: RGB(0, 0, 1)
- Transparency: semi-transparent
- Screen rectangle: X 0, Y 33, W 320, H 42

### Lower panel

Previously observed full-width lower-panel background:

- Type: `TILE`
- Screen rectangle: X 0, Y 188, W 320, H 47

The lower-panel record is retained as a prior observation; its packet address and exact capture identity are not specified here.

### Weapon-slot background

- Primitive address: `0x8013A060`
- Type: `TILE`
- GPU code: `0x62`
- Color: RGB(24, 24, 24)
- Transparency: semi-transparent
- Screen rectangle: X 116, Y 35, W 62, H 38
- Contents observed within the slot: weapon icon, blue «П» slot indicator, weapon statistics.

**Layout distinction:** the two panel backgrounds span the logical screen width; the weapon-slot tile is a bounded UI element inside the upper panel. Do not apply the same widescreen rule to both without testing.

## 5. Upper panel — target/opponent details

Observed components include:

- Part condition labels: «Корпус», «Руки», «Ноги».
- Enemy part HP bars.
- Weapon slot and weapon statistics (example observed: `14 × 10 ур.`).
- AP and attack-AP information.
- AUTO PILOT label or pilot portrait.

### Enemy right-arm HP bar

**Gradient fill — `POLY_G4`**

- Address: `0x8013A2A4`
- Vertices: (77,46), (107,46), (73,51), (103,51)
- Approximate extent: 30 × 5 px; lower edge is shifted 4 px left
- Left color: RGB(96,24,24)
- Right color: RGB(248,248,24)

**Dark background/outline — `POLY_F4`**

- Address: `0x8013A2C8`
- Vertices: (76,45), (108,45), (72,52), (104,52)
- Approximate extent: 32 × 7 px
- Color: RGB(32,32,32)

The displayed value 212 was identified as full/max HP in the observed state; the nearly full bar is not a critical-health indication.

### Enemy leg HP bar

**Gradient fill — `POLY_G4`**

- Address: `0x8013A31C`
- Vertices: (35,55), (107,55), (31,60), (103,60)
- Approximate extent: 72 × 5 px; lower edge shifted 4 px left
- Left color: RGB(96,24,24)
- Right color: RGB(248,248,24)

**Dark background/outline — `POLY_F4`**

- Address: `0x8013A340`
- Vertices: (34,54), (108,54), (30,61), (104,61)
- Approximate extent: 74 × 7 px
- Color: RGB(32,32,32)

The fill is inset within the dark background. The same general construction is observed for the arm and leg bars, with different widths.

### Enemy leg HP digits

Three `SPRT` glyphs display «280»:

| Glyph | Packet address | Screen rectangle | Size | VRAM UV |
|---|---|---|---:|---|
| 2 | `0x8013A2E0` | X 91–97, Y 56–63 | 6 × 7 | U 204, V 48 |
| 8 | `0x8013A2F4` | X 97–103, Y 56–63 | 6 × 7 | U 240, V 48 |
| 0 | `0x8013A308` | X 103–109, Y 56–63 | 6 × 7 | U 192, V 48 |

Reported font atlas details: 4-bit glyph strip for digits 0–9, VRAM origin X 944, Y 48, CLUT (896,209), glyph dimensions 6 × 7 and horizontal UV step 6.

## 6. Lower panel — player/attacker details

Observed components include:

- Player pilot portrait at left.
- Available AP and attack cost, including the text «ОД атаки 3».
- Selected weapon and weapon statistics (example observed: `36 × 12 ур.`).
- Own part condition: «Корпус», «Руки», «Ноги», «Пилот».

### Large text line «ОД атаки 3»

The following character sprites were reported from the same Battle Forecast HUD capture:

| Character | Packet address | Screen rectangle | Size | VRAM UV |
|---|---|---|---:|---|
| О | `0x8013A3E4` | (52,200)–(58,212) | 6 × 12 | (30,28) |
| Д | `0x8013A3F8` | (58,200)–(64,212) | 6 × 12 | (216,16) |
| а | `0x8013A40C` | (69,200)–(75,212) | 6 × 12 | (138,28) |
| т | `0x8013A420` | (75,200)–(81,212) | 6 × 12 | (0,40) |
| а | `0x8013A434` | (81,200)–(87,212) | 6 × 12 | (138,28) |
| к | `0x8013A448` | (87,200)–(93,212) | 6 × 12 | (198,28) |
| и | `0x8013A45C` | (93,200)–(99,212) | 6 × 12 | (216,28) |
| 3 | `0x8013A3D0` | (102,200)–(108,212) | 6 × 12 | (114,16) |

Reported spacing: the gap between «Д» and «а» is 5 px; the gap between «и» and «3» is 3 px. Other adjacent glyphs meet at their listed boundaries.

Reported glyph rendering parameters:

- Primitive type: textured rectangle, GPU command `SPRT`.
- Neutral vertex color: RGB(128,128,128).
- Texture depth: 4-bit.
- Texture page origin: X 960, Y 0.
- CLUT: (976,112).
- Reported glyph source size: 6 × 12 px, matching the screen rectangle.

The character packets are reported at a regular address interval of `0x14` bytes. This is consistent with the 20-byte `SPRT` packet layout described in the capture notes.

## 7. Lower-right player panel — «Пилот 20» and pilot HP bar

Nine supplied screenshots document the reported construction of the player pilot durability row in the lower-right panel, covering RAM packet addresses `0x8013A844` through `0x8013A8F4`.

### Pilot HP frame and gradient

| Element | Packet address | Screen rectangle | Size | Primitive / appearance |
|---|---|---|---:|---|
| HP bar frame | `0x8013A8F4` | (238,218) → (312,225) | 74 × 7 px | `POLY_F4`, RGB(32,32,32), 4 px bevel/skew |
| HP gradient | `0x8013A8D0` | (239,219) → (311,224) | 72 × 5 px | `POLY_G4`, blue gradient RGB(32,24,104) → RGB(40,240,200) |

The reported frame and fill dimensions match the previously inventoried enemy leg HP bar (74 × 7 px background with a 72 × 5 px inset gradient), while the gradient colors differ. This supports a shared bar geometry/template in this observed HUD state; identical code generation has not yet been established.

### Label «Пилот» — 8 × 8 SPRT glyph cells

| Screenshot order | Character | Packet address | Screen rectangle | Sprite size | VRAM UV | CLUT |
|---:|---|---|---|---:|---|---|
| 1 | «т» | `0x8013A8BC` | (236,220) → (244,228) | 8 × 8 | (32,40) | (896,208) |
| 2 | «о» | `0x8013A8A8` | (230,220) → (238,228) | 8 × 8 | (120,32) | (896,208) |
| 3 | «л» | `0x8013A894` | (224,220) → (232,228) | 8 × 8 | (96,32) | (896,208) |
| 4 | «и» | `0x8013A880` | (217,220) → (225,228) | 8 × 8 | (112,32) | (896,208) |
| 5 | «П» | `0x8013A86C` | (210,220) → (218,228) | 8 × 8 | (80,24) | (896,208) |

All five letters are reported as textured `SPRT` rectangles with 8 × 8 destination cells. Their left edges advance by 7, 7, 6 and 6 pixels respectively, so adjacent 8-pixel cells overlap by 1 or 2 pixels. This is evidence of a variable character advance / spacing rule (sometimes loosely called kerning); the captures do not by themselves prove the existence of a dedicated width table or pair-specific kerning algorithm.

### Numeric value «20» — 6 × 7 SPRT glyphs

| Screenshot order | Character | Packet address | Screen rectangle | Sprite size | VRAM UV | CLUT |
|---:|---|---|---|---:|---|---|
| 1 | «0» | `0x8013A858` | (307,220) → (313,227) | 6 × 7 | (192,48) | (896,209) |
| 2 | «2» | `0x8013A844` | (301,220) → (307,227) | 6 × 7 | (204,48) | (896,209) |

The digit cells meet at X=307 and use the previously observed 6 × 7 numeric-glyph format. In this row, the reported text and value are «Пилот 20».

### What this adds to the font inventory

This capture now documents three distinct `SPRT` destination-cell formats within the observed tactical HUD:

1. **6 × 12 px** — larger title / action text, including «□ Выбрать оружие» and «ОД атаки 3».
2. **8 × 8 px** — part labels, here «Пилот», with variable horizontal advance despite fixed sprite-cell dimensions.
3. **6 × 7 px** — compact HP digits, here «20» and previously «280».

The `POLY_F4` / `POLY_G4` pair forms the associated HP-bar frame and gradient. This is a useful per-state inventory, not yet proof that every battle HUD screen or every text string in the game uses only these three formats.

## 8. Portrait

Observed portrait primitive:

- Address: `0x8013A3DC`
- Type: `POLY_FT4`
- Flat vertex color: RGB(128,128,128)
- Texture depth: 8-bit
- Texture page: X 12, Y 0
- CLUT: (0,510)
- UV rectangle: U 128–192, V 0–80 (64 × 80 source texels)
- Screen vertices: (12,189), (44,189), (12,229), (44,229)
- Screen extent: 32 × 40 px in this capture observation.

Additional atlas observations supplied during the investigation: portrait base image occupies a 64 × 80 region; adjacent 64 × 40 regions contain facial-animation patches. Their exact runtime composition mechanism (separate primitives versus changing UV/source data) remains to be confirmed.

## 9. Central 3D scene and clipping observation

The first reported 3D polygon in the GPU Logger chain is a textured four-vertex polygon from DMA chain `0x801825E0`, appearing after the Drawing Area setup.

Reported vertices:

- V0 (-38,180)
- V1 (-1,164)
- V2 (-11,198)
- V3 (26,180)

Reported properties: textured, Gouraud-shaded, semi-transparent (50% Back + 50% Front), interpreted as part of the arena/floor surface.

The negative X coordinate is evidence that at least this 3D primitive can extend beyond the logical 0–319 horizontal drawing interval. The GPU Drawing Area clips drawing to the configured region. Do not clamp all primitive coordinates to 0–319 as a general patch rule.

The exact semantic identity of this polygon (floor/surface) is an interpretation of the observed scene, not a decoded game-object label.

## 10. Rendering implications for widescreen research

These are working design implications, not yet validated patch behavior:

1. Preserve the 3D scene's widescreen field of view and its geometry. Negative/off-screen 3D coordinates must remain valid where the game uses them.
2. Treat full-width panel backgrounds separately from bounded UI elements. The upper and lower `TILE` backgrounds are screen-spanning surfaces; the weapon-slot `TILE` is an inset element.
3. For polygonal UI elements (`POLY_FT4`, `POLY_F4`, `POLY_G4`), horizontal screen-space geometry can potentially be adjusted while preserving texture UVs. Verify vertex ordering and anchors for each primitive family.
4. Text and numeric glyphs observed here use textured `SPRT` rectangles. Changing destination width without understanding PS1 textured-rectangle sampling may crop or distort glyphs. Do not assume that reducing `W` alone is a valid font correction.
5. The font/portrait source imagery in VRAM should be treated separately from screen-space placement. The atlas itself is not the same thing as the rendered screen image.
6. Do not assume every HUD state uses this same packet buffer or layout. The free tactical map HUD and cinematic battle-action HUD are separate observed/reported states and need their own inventories.

A simple central-4:3 placement transform sometimes considered for bounded UI is:

`X' = 40 + 0.75 × X`

This is only a candidate mapping for elements intended to remain within the central 4:3 area of a 16:9 output. It is not appropriate for full-width panel backgrounds or 3D geometry, and it must be tested against anchors, widths, clipping, and world-attached markers.

## 11. Evidence status and open questions

### Directly reported observations

- The layout regions and their Russian labels/content.
- GP1 display/drawing settings for Frame 12688.
- The listed TILE, POLY_F4, POLY_G4, POLY_FT4 and SPRT properties, coordinates, colors, UVs and addresses.
- The negative-X vertex on the first reported 3D polygon.
- The reported shared VRAM font/portrait atlas regions.

### Interpretations that remain provisional

- Exact semantic role of every polygon based on appearance.
- Whether portrait animation patches are separate draw primitives or UV/source-region changes.
- Whether all text in all battle HUD states uses the same `SPRT` path.
- Whether the reported RAM addresses represent simultaneously independent packets in the same live buffer. In particular, the reported portrait packet at `0x8013A3DC` and the first large-text packet at `0x8013A3E4` have overlapping address ranges if interpreted as independent in-place structures. Preserve both observations, but verify packet identity, buffer lifetime and capture context before using these addresses as write-breakpoint targets.
- Exact DuckStation widescreen treatment of each primitive family.

### Next research target

Use this document as the layout reference. Continue identifying the runtime generation path for the text sprites and polygonal HUD elements only after the packet-address/buffer-lifetime question is resolved. Keep this screen inventory separate from inventories for the free tactical HUD and cinematic battle-action HUD.
