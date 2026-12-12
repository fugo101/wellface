# goldengen: the Wellface 2 golden values

`tools/goldengen/generate.py` writes `tests-round-416x416/GoldenValues.mc`, the Wellface 2 golden values, and `catalog/CatalogSnapshots.mc`, the catalog's snapshots (see "The catalog snapshots"). Run it through `scripts/gen-golden.sh`; never edit its output by hand. `scripts/check-generated.sh` and the Lint job's design check rerun it and fail when a file in the tree differs.

A golden value must come from a computation independent of the code under test (`CODING_STANDARDS.md`). Here that computation is the design itself, `design/wellface-2/generate.py`: the exporter imports it, draws every 416×416 frame of its `frame_catalog()` with `face_drawing()`, and turns what each frame draws into descriptions. It copies no layout code from the design, and it reads nothing from `source/` or the Monkey C build, only the design and the generated font files. Only the master size has golden values (`CLAUDE.md`, Testing); the 360×360 frames are left out.

Files:

| File | What it holds |
|---|---|
| `generate.py` | the exporter: loads the design, swaps `measure()`, describes each section, writes the Monkey C golden values and catalog snapshots |
| `grammar.py` | the description grammar and its Monkey C form (standard library only) |
| `bitmap.py` | text advance and ink from a generated `.fnt` (standard library only) |
| `test_*.py` | unit tests: `.venv/bin/python -I -m unittest discover -s tools/goldengen -p 'test_*.py'` |

`test_generate.py` needs the design fonts (`scripts/get-design-fonts.sh`) and is skipped without them; the Lint job's design check fetches them, so it always runs there.

## The catalog snapshots

`catalog/CatalogSnapshots.mc` holds every sample of the design's `frame_catalog()`, the union of its 416×416 and 360×360 frames, as the Monkey C `Snapshot` that `FaceModel` takes: one function per sample, named after its frames (`-` as `_`, for example `normal()`, `aod_0808()` or `bb_60()`, which only 360×360 draws), with a comment naming the sizes and themes of the frames that draw it. A frame's theme and size are not part of its snapshot, so every frame of one name must hold the same sample. The golden tests pair each golden function with the snapshot of its frame. The conversion is direct: the time's hours and minutes, the second (`null` without one), the weekday as its number (Sunday is 1) and, as its name, the design's form (`THU`), the day and month from `dd/mm`, and every reading as it is (`null` when missing). The design gives each heart rate its zone, not the watch's zone thresholds, so every snapshot with a zone gets the sample lower bounds `HR_ZONES`, and the exporter stops unless each heart rate falls in the design's zone under them (the zone being the number of lower bounds at or below it).

The file is for the test build and the capture face only. `catalog/` is in no source path of `monkey.jungle`: the test build adds it through `test.jungle`, the capture face's jungle lists it, and the release build leaves it out (`docs/build.md`, "Golden values (Wellface 2)").

`GoldenValues.mc` also holds the 416 px pool sweep from `design/wellface-2/out/spec.json`. `pool_levels()` is indexed by Body Battery from 0 through 100. `pool_snap_ranges()` holds `[first BB, last BB, snapped y]` for each range in Body Battery order. Both functions are test-only.

## Allowed derivations

### The `measure()` substitution

The design measures text with the Saira outlines' fractional advances. The watch draws bitmap fonts whose advances are whole pixels, so a centered group of texts can land half a pixel elsewhere. For the duration of a run, and nowhere else, the exporter replaces the design module's `measure(face, text, px, tracking)` with one that answers from the generated bitmap font for that face and size (`resources-round-416x416/fonts/`, through `fonts.xml`):

- the advance is the sum of the glyphs' `xadvance` values, which are exactly FontCatalog's widths, plus `tracking` between glyphs (not after the last one), as the design does;
- the ink box is the union of the glyphs' bitmap rectangles (`xoffset`, `yoffset`, `width`, `height`), relative to a left-anchored baseline (`base` px below the line top).

Which bitmap a text uses follows the design's `BITMAPS` roles: `Time`, `Body Battery` (the resource `BodyBattery`), `Text` and `Small`, each at its pixel size on the master. A face and size with no bitmap is an error.

Nothing else in the design is replaced: `glyph_metrics()`, `time_cells()` and every layout function run as written. The time is placed glyph by glyph in the design (`xs`, the centers of the fixed digit and colon cells); the watch draws it as one string, so the exporter checks that the Time bitmap's cells put every glyph's center where the design does and stops otherwise (the fonts are then out of date: `scripts/gen-fonts.sh`).

`test_generate.py` runs every 416×416 catalog frame twice, with the design's `measure()` and with the bitmap one, and compares every text's whole-pixel anchor: no text may move more than 1 px, and each one that moves must have a row in `docs/design-sync.md` › Wellface 2. The clock and Always On texts do not move.

### The icon glyph reduction

The exporter reduces the shapes of the footprint, chevron, Body Battery bolt, heart, stress wave, flat missing-stress icon and battery outline with nub to one `I` record each. The record uses the primitives' common paint and the design's placement point from `Drawing.icon_anchors`, rounded half up. The exporter emits `none` when the role has no primitives and stops if primitives lack an anchor. The battery fill and missing-label dashes retain their rectangle records.

### Connect IQ rasterization rules

| Rule | Change from the design |
|---|---|
| Goal tick round caps | Inset both endpoints along the SVG line by half its pen before rounding. The 4 px pen adds 2 px at each round cap in `drawLine`. At 416 px the lit centerline uses radii 192–200 and the unlit centerline 194–198. The 2 px cap allowance stays in device pixels at 360 px. Each tick still takes one line call. |
| Stress warning disc | Subtract 1 device px from the requested radius of the red `fillCircle` disc. Its measured edge on the simulator lies about 1–1.3 px beyond the requested radius. |
| Right goal number | Convert the design's end anchor to a left drawing position by subtracting the bitmap advance. The simulator's right-justified bitmap text shifts the same glyphs 1 px right. The icon keeps the design's bitmap-advance placement. |

The battery outline glyph's vertical offset is corrected in the icon atlas. Its part still uses the design anchor.

### Draw-budget rules

`draw_budget.py` starts from the three raw totals in `spec.draw_calls` after verifying them against the drawing's recorded operations. It then applies these rules by design role for each 416 catalog frame.

| Rule | Change from raw totals |
|---|---|
| Move lit ticks to static | Transfer each lit tick call from minute to static. The renderer rebuilds static when either lit count changes. |
| Clear the awake buffer | Add one static clear before the background, well and lip, matching `Renderer.paintStatic`. |
| Clear in Always On | Replace the single AOD background fill with one static clear. |
| Footprint glyph | Replace two soles and two heels with one minute `drawText` when present. |
| Chevron glyph | Replace four chevron lines with one minute `drawText` when present. |
| Body Battery bolt glyph | Replace one polygon with one minute `drawText`. |
| Stress glyph | Replace twelve wave segments or the single missing-state line with one minute `drawText`. |
| Heart glyph | Replace the two lobes and the tip with one second `drawText`. |
| Battery outline glyph | Replace the outline and nub with one minute `drawText`. Count the fill, text and missing-label dashes as recorded. |
| Single time and tracked date calls | Keep one `drawText` for time and one each for the weekday and day/month, as W2-12 draws them. |
| Pool clip and buffer copies | Keep the pool clip, fill and clip restore as three operations. Buffer copies are outside the totals. |

The normal frame goes from `33 / 53 / 8` to `48 / 21 / 6`, and the widest from `33 / 70 / 8` to `64 / 22 / 6`. The exporter also checks that each sample's adjusted budget agrees across the design sizes and writes the single shared result to `CatalogBudgetSamples`. Each device compares its model counts directly against these totals, including when its suite runs by itself. The totals contain no layout geometry.

## Rounding and the text top

- **Half up.** Every coordinate is rounded with the design's `half_up()` (`floor(v + 1/2)`), the rule of the whole design (Q54, Q72): 206.5 → 207, where Python's `round()` would give 206.
- **Baseline to top.** The design places text on its baseline; `drawText` takes the line top. A text's `y` is its rounded baseline minus the bitmap font's `base` (the BMFont `base`, FontCatalog's `base`): the time's baseline 264 with the Time base 191 gives 73.
- `x` is the design's anchor, rounded, with the justification the anchor names. The right goal number uses the left drawing position described above.

## The grammar

A section of a frame is a set of parts, each described by one record. The FrameEquality describers of the model slices write the same records from `FaceModel`'s output, so a golden test compares strings, part by part.

- `T(x,y,justify,font,tracking,color,string)`: one `drawText`. `x`, `y` whole pixels, `y` the line top; `justify` `L`, `C` or `R`; `font` the FontCatalog name (`Time`, `Text`, `Small`, `BodyBattery`); `tracking` px between glyphs (2 for the date, else 0); `color` six upper-case hex digits; `string` exactly as drawn. A string never holds `,` `|` `(` `)` `"` or `\`.
- `P(x,y)`: a point or an offset, in whole pixels, signed.
- `C(x,y,radius,pen,color)`: a circle centered on `(x,y)`, filled at `pen=0` and outlined otherwise.
- `A(x,y,radius,pen,sweep,color)`: an arc centered on `(x,y)`, sweeping clockwise from twelve in tenths of a degree. Full progress uses a `C` record.
- `L(x1,y1,x2,y2,pen,color)`: a line from `(x1,y1)` to `(x2,y2)` with the given pen width.
- `B(x,y,width,height)`: whole-pixel bounds of a clip or reserved area.
- `R(x,y,width,height,corner,pen,color)`: a rectangle with the given corner radius and pen width. Pen 0 fills it. Corner 0 gives square corners.
- `I(kind,x,y,color)`: one icon glyph at its design anchor. Kinds are `footprint`, `chevron`, `bolt`, `heart`, `stress`, `stress_flat` and `battery`.
- `N(count)`: the lit-tick count for one arc.
- `D(static,minute,second)`: one paint's primitive count per tier.
- `H(x,y,radius,complication)`: a long-press circle in whole pixels and the Garmin complication type ID. The part name identifies the field by position.
- `none`: a part not drawn in that frame, such as asleep seconds or a goal icon without a positive goal.
- Part names are the design's roles. Integers are decimal, with a leading `-` when negative and no `+`.

In Monkey C each section of each frame is one function of the top-level `(:test) module GoldenValues`, named `<section>_<theme>_<frame>()` (the frame's catalog name with `-` as `_`, for example `clock_mint_bb_0()` or `aod_volt_aod_0808()`), returning a `Dictionary<String, String>` of records by part name, keys sorted. Functions follow the catalog's order, sections in the order of `SECTIONS`. There is no shared constant and no mutable state.

The default config has one `long_press()` section shared across awake frames and themes. It uses the master design's `targets()` (bubble radius plus 12 px) and the complication type IDs documented in `docs/research/wellface-2-timing.md` under "API findings".

## Sections, parts and tiers

| Section | Frames | Part | Record | Tier |
|---|---|---|---|---|
| `clock` | every awake 416 catalog frame, every theme | `time` | `T`, the Time font, centered on the face's center | minute |
| | | `seconds` | `T`, the Small font, or `none` without a second | second |
| | | `weekday` | `T`, the Text font, tracking 2, accent | minute |
| | | `date` | `T`, the Text font, tracking 2, white (`dd/mm`) | minute |
| `aod` | every Always On 416 catalog frame, every theme | `time` | `T`, shifted, AOD ink | Always On |
| | | `weekday`, `date` | `T`, shifted, AOD ink | Always On |
| | | `offset` | `P`, the burn-in shift `aod_offset(hours × 60 + minutes)` already applied to the other parts | Always On |
| `static` | every awake 416 catalog frame, every theme | `ring-background`, `well`, `lip` | `C` | static |
| | | `steps-ticks-0` through `steps-ticks-14`, `im-ticks-0` through `im-ticks-14` | `L`, in fill order from the foot of each arc | static |
| | | `steps-lit-ticks-0` through `steps-lit-ticks-14`, `im-lit-ticks-0` through `im-lit-ticks-14` | `L` from the design's `lit-tick` lines in fill order, or `none` from the lit count onward | static |
| `goal` | every awake 416 catalog frame, every theme | `steps`, `im` | `T`, numbers in the Text font | minute |
| | | `steps-icon`, `im-icon` | `I` or `none` | minute |
| | | `steps-lit`, `im-lit` | `N`, from the design's `goal_ticks()` | static |
| `pool` | every awake 416 catalog frame, every theme | `pool`, `pool-clip` | `C` and `B`, or both `none` when missing | minute |
| `waterline` | every awake 416 catalog frame, every theme | `waterline-0` onward in left-to-right order | one `R` per visible piece | minute |
| `bb_readout` | every awake 416 catalog frame, every theme | `bb`, `bb-bolt`, `bb-capsule-box` | `T`, `I`, and `B` in every state | minute |
| | | `bb-capsule-fill`, `bb-capsule-outline` | `R` or `none` per piece | minute |
| `hr`, `stress` | every awake 416 catalog frame, every theme | `moat`, `track`, `progress`, `fill`, `icon`, `number` | `C` for circles, `A` or `C` for progress, `I` for the glyph, `T` for the text. Inactive paints use `none` | second for the default left bubble, minute for the default right bubble |
| `battery` | every awake 416 catalog frame, every theme | `icon`, `fill`, `number`, `dash-0`, `dash-1` | `I`, a fill `R` and label `T` when present, or two dash `R` records when missing | minute |
| `draw_budget` | every 416 catalog frame | `raw`, `adjusted` | `D` before and after the named rules | all |
| `long_press` | shared 416 target grid | `left-arc`, `right-arc`, `left-bubble`, `right-bubble`, `pool` | `H` | input |

The tiers follow `Drawing.count`, with Q74 placing the lit ticks in the static buffer and rebuilding it only when a count changes.

The exporter generates the readout and draw-budget test pairings alongside the golden values. Separate threshold fixtures reuse the design's draw functions with readings at the warning boundaries, on both sides of each heart-rate zone boundary, and in isolated missing states. Those fixtures belong to the 416 test build. The shared draw-budget lists pair readings from both sizes' catalog samples with their size-independent counts.

## Adding a section

A model slice that models a new part of the face adds its section here, in the same PR as its describers:

1. Write `<name>_section(snapshot, fonts)` in `generate.py`, returning `{part: record or None}` for one frame. Take the values from the design's drawing (`face_drawing(snapshot)`, inside `bitmap_measure(fonts)`) or from the design's own functions; never recompute a layout rule here.
2. Add a record kind to `grammar.py` if the section draws something new (a circle, an arc, a rectangle, a polygon), with a test, and describe it in "The grammar" above. Existing records and part names never change: the golden values of earlier slices depend on them.
3. Add `(name, covers, describe)` to `SECTIONS`, with `covers(snapshot)` choosing the frames.
4. Add a worked example to `test_generate.py`: one frame's section computed by hand from the design's rules and the fonts' tables, not copied from the output.
5. Run `scripts/gen-golden.sh`, and add a `docs/design-sync.md` row for every text the substitution test reports as moved.
