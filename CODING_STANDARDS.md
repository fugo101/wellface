# Coding standards

Read during review. These are judgement calls that no tool can check; the mechanical rules live in the build (strict type checking, zero warnings) and in the tests.

## FaceModel is the single test seam

`FaceModel` is pure logic. Its input is a resolved face config, a snapshot (clock, battery, heart-rate zones, each metric's value and goal), the change kinds since the previous frame and the mode (high power or Always On). Its output is everything to draw: strings, colors, arcs, lines, text layout, the lit bezel ticks, the long-press target at a touch point, the read plan and which frame parts a change invalidates. Everything that decides what the face shows goes there, with a test.

- Sensor reading (`DataReader`) and drawing (`Renderer`, `WellfaceView`) stay thin. They follow `FaceModel`'s output and hold no display rule. If a renderer needs an `if` to decide what to show, the decision belongs in `FaceModel`.
- `FaceModel.update` and `updateAod` recompute only the parts a change invalidates, and their result must equal a full `compute` / `computeAod`. A new frame part comes with a test that checks both paths agree (`tests/FrameEquality.mc`).
- Metrics are described once, in the metric module (`source/Metric.mc`). No other module switches on the metric. Field kinds and the drawing styles they accept are in `FieldKinds`.

_Why:_ a watch face is checked by eye in the simulator, which is slow and misses edge cases. Putting the decisions in one pure module makes them testable without a simulator frame.

## Colors only through the theme

Every color on the face comes from the active `Theme`. Layout and logic never name a concrete color; a literal such as `0x8EE3B8` outside `Theme.mc` is a defect. A themed color is derived from the one accent. A color that is the same in every theme (black, white, gray, unlit tracks and ticks, warning and zone colors) is a fixed role of `Theme`, not a literal at its use.

The one exception is the black of Always On, a platform rule (`FaceModel.AOD_BLACK`).

Names, comments, docs and tests do not tie the face to one color: there are ten themes and more may come.

## Performance rules

A face redraws often, and the previous face lagged when returning from menus because it redrew everything every second. These hold for every change to the render path:

- Seconds are drawn only while the face gets per-second updates (high power, between `onExitSleep` and `onEnterSleep`). They are hidden, not frozen, after that. In Always On nothing about seconds is read or drawn.
- A change of the second alone redraws only the seconds and recomputes nothing else.
- Data is read once a minute and on wake. Only heart rate is re-read every second, and only while a field shows it. Nothing is read in Always On but the clock. The read plan in `FaceModel` is the only place that decides this.
- Static parts (background, contour texture, wells, tracks, unlit bezel ticks) are drawn once into the static buffer. The minute layer holds those plus everything that changes at most once a minute; each second it is copied and only what changes every second is drawn over it. Do not draw something every second that changes once a minute.
- Drawing into a buffer is slower than drawing on the screen, so a frame whose minute layer is stale is drawn straight on the screen. When the graphics pool has no room for a buffer, the renderer falls back to a full repaint. Keep that fallback working.
- Fonts are bitmap fonts holding only the glyphs the face draws. A new font or glyph is a change to the generator, not a new file.
- Measure a render-path change before and after (`docs/build.md`, "Profile" and "Timing build"). The per-second update must not get noticeably slower, Always On must not do extra work, and the first frame after returning from a widget must not get slower. Simulator timings are for information only; compare watch timings only with watch timings.

## Fonts and generated files come from the generators

The bitmap fonts in `resources-round-<W>x<H>/fonts/`, `source-round-<W>x<H>/FontCatalog.mc`, the contour pieces in `resources-round-<W>x<H>/contours/` with their counts in `source-round-<W>x<H>/ContourCounts.mc`, the OFL texts in `licenses/` and `tools/fontgen/FONTS_COMMIT` (the google/fonts commit the fonts were read from) are generated (`scripts/gen-fonts.sh`, `scripts/gen-contours.sh`, once per size folder). So is `source-round-<W>x<H>/Layout.mc` for every size except 416x416, the hand-written master (`tools/layoutgen/generate.py`), and so are the Wellface 2 golden values, `tests-round-416x416/GoldenValues.mc`, and the catalog snapshots, `catalog/CatalogSnapshots.mc` (`scripts/gen-golden.sh`, `tools/goldengen/`). Never edit them by hand. Change the generator or the master, run it again and commit the output. The generators are deterministic; if two runs differ, find out why before committing.

A size's own adjustments go only in `tools/layoutgen/overrides/round-<W>x<H>.toml`, one entry per value with its reason; the master is never overridden. A change to the master or to `tools/layoutgen/` regenerates every size in the same PR (`scripts/gen-size.sh` with no argument). `scripts/check-generated.sh`, run by the Lint job, fails when a generated layout, contour or golden file differs from what its generator writes (the golden check needs the design fonts and is skipped, with a line that says so, without them; the Lint job's design check always runs it).

Contour pieces are cut against the wells in a size's `source-round-<W>x<H>/Layout.mc`, with the lines' peak, spacing and pens (`CONTOUR_*`) from the same file. Change a well, a rim or a `CONTOUR_*` value, and regenerate the contours in the same PR. `tests/ContourTest.mc` fails until you do. Likewise, `ICON_SIZE` and the time font's `TIME_*` cells and digit height in `Layout.mc` feed the font generator: change one, and regenerate the fonts.

In `source-round-<W>x<H>/Layout.mc` (`source-round-416x416/Layout.mc` is the master), write a relation as a formula of named constants (only `+ - * /`, parentheses and a halving `2`), not as a hand-computed number, and end every literal constant's first line with its scaling tag (`// @x`, `@y`, `@len`, `@px`, `@angle` or `@count`; the convention is at the top of that file). Every numeric constant lives there; the shared `source/Layout.mc` holds only the types and functions that use them. `tools/layoutgen/layoutmc.py` rejects the file otherwise; run its unit tests, and `tools/layoutgen/compare_layouts.py` to show that a refactor keeps every value.

A string the face can print must only use glyphs its font holds; `tests/GlyphCoverageTest.mc` checks this. A new string or a new language means checking the glyph set.

The font licenses are in `licenses/`, and `NOTICE` lists third-party material.

## Strict types and zero warnings

Type checking is strict, set in `monkey.jungle` only, never with a command-line flag. Every build fails on any compiler warning. Do not silence a warning with a cast or an annotation to make a build pass; fix its cause. Use the newest API level the supported device allows, and no deprecated API.

## Tests

- Tests are Monkey C unit tests (`(:test)`) in `tests/` (size-independent) and `tests-round-<W>x<H>/` (tests that pin one size's coordinates, compiled only for that size's devices), compiled into test builds only and run in the simulator with `scripts/run-tests.sh`. A helper in `tests/` never hard-codes one size's values.
- V1's golden values (`tests-round-416x416/v1/GoldenValues.mc`) pin the default face. A golden value is re-recorded only for an intended change to what is drawn, and the new value is checked against an independent computation (from the design or by hand), not taken from the code's own output. Say in the PR what changed and why.
- Wellface 2's golden values (`tests-round-416x416/GoldenValues.mc`) are that independent computation, made mechanical: `tools/goldengen` runs the design (`design/wellface-2/generate.py`) with only its `measure()` swapped for the bitmap fonts' advances, and writes every section of every 416 catalog frame. They change only by changing the design, the fonts or the exporter and rerunning `scripts/gen-golden.sh`, never by hand and never from `FaceModel`'s output; say in the PR which values changed and why. A text whose position the bitmap advances move has a row in `docs/design-sync.md` › Wellface 2.
- Test configs name their theme explicitly, so tests hold whichever theme the built-in face config names.
- A bug fix comes with a test that fails without it.

_Why:_ a golden value copied from the code under test proves only that the code equals itself.

## Always On and burn-in

Always On is an AMOLED low-power mode. The SDK's rule for newer AMOLED watches is less than 10% of the screen's luminance; breaking it makes the watch turn the screen off. Which rule a given watch's firmware enforces is not documented, so the simulator's heat map decides (File → View Screen Heat Map, with low-power mode on; menu names may differ slightly). A change that adds anything to Always On is checked with it, and the number goes into the PR. The time and date keep their per-minute shift of a few pixels to limit physical burn-in.

## Adding a device

A new device is additive. It must not change a single pixel on the Forerunner 265: the Forerunner 265 golden tests stay unchanged, and a capture comparison shows no difference. Anything a device needs that others do not (a different screen size, a different API level) is data for that device, not a branch inside shared drawing code. See [`CONTRIBUTING.md`](CONTRIBUTING.md#device-support) for what else a port needs.

## Commits, issues and docs

- Commit messages and PR titles are [Conventional Commits](https://www.conventionalcommits.org/). A commit holds one topic.
- Everything in the repo is in English, and holds no personal data: no names, emails, machine paths, or numbers from a personal watch.
- A design decision lives in `docs/decisions.md` and changes only with the maintainer's agreement. Where the built face departs from the design, add a row to `docs/design-sync.md`.
- Never commit the developer key, or anything from the Garmin SDK or device files.
