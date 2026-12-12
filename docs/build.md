# Build, test and sideload

All commands run from the repo root. The scripts find the SDK that the Connect IQ SDK Manager marked as current (override with `CIQ_SDK=<sdk folder>`), and need `java` on `PATH`. Set `CIQ_DEVICE=<product id>` to build or run for a device other than the default `fr265`. `scripts/run-tests.sh` and `scripts/capture.sh` run for every device in `manifest.xml`, each into its own folder, unless `CIQ_DEVICE` names one; `scripts/release.sh` builds every device in `manifest.xml`.

### Device files

Install the device files of every device in `manifest.xml` with the SDK Manager, not only of the device you build for. `monkeyc` warns about a device in `manifest.xml` whose device files are not installed (or a misspelled id) in every build, whatever device it builds for. With the zero-warnings rule, every other script that builds (`build-*.sh`, `run-sim.sh`, `sideload.sh`, `release.sh` and the like) then fails for every device and stops with exit 2: `manifest.xml lists a device whose device files are not installed`. `run-tests.sh` and `capture.sh` let that one warning pass for the other devices, which still run (they print a `note:` line once per device): only the device without files fails, with `no device files for <id>`, and is reported as `could not run`; the exit status is still 2. A device whose files are installed but whose build fails (for example one below the face's API level) also fails alone, and the next device still runs.

## Developer key

Every build is signed with your developer key (RSA 4096, DER). Keep it outside the repo and point `CIQ_DEV_KEY` at it, for example in your shell profile:

```sh
export CIQ_DEV_KEY="<path to your developer key>"
```

The scripts never print the key or its path. If the VS Code extension generated the key, its path is in the `monkeyC.developerKeyPath` user setting.

## Commands

| Script | Output | Use |
|---|---|---|
| `scripts/build-debug.sh` | `bin/wellface.prg` | debug build |
| `scripts/run-sim.sh` | `bin/wellface.prg` | debug build, start the simulator and load the face |
| `scripts/build-test.sh` | `bin/wellface-test.prg` | build with the `(:test)` code and the catalog snapshots (`test.jungle`) |
| `scripts/run-tests.sh [test name]` | `bin/<device>/test.log`, `bin/<device>/wellface-test.prg` | for every device: build the tests, start the simulator, run them |
| `scripts/build-release.sh` | `bin/wellface-release.prg` | release build for the watch (`-r --build-stats 0`) |
| `scripts/build-profile.sh` | `bin/wellface-profile.prg` | the release build with profiling support (`-r -k`), see "Profile" |
| `scripts/build-timing.sh` | `bin/wellface-timing.prg` | the release build with the timing code built in, see "Timing build" |
| `scripts/run-profile.sh [file.prg]` | `bin/wellface-profile.prg` | profile build (or the given PRG), start the simulator and load it |
| `scripts/watch-logs.sh list \| create <NAME> \| get <NAME> <file> \| delete <NAME>` | — | the watch's `GARMIN/Apps/LOGS` over USB: list, create an empty log file, copy a log back, delete one |
| `scripts/profile-sim.sh <file.prg> <dir> [run]` | `<dir>/<run>.PRF`, `.txt`, `-memory.txt` | the fixed profiling scenario in the simulator, unattended, see "Profile" |
| `scripts/timing-sim.sh <file.prg> <log> [loads]` | `<log>` | a timing build in a fixed simulator scenario, unattended, then its summary, see "Timing build" |
| `scripts/timing-gate.sh <base.prg> <branch.prg> <dir> [loads]` | `<dir>/b0-1.log`, `branch-1.log`, `b0-2.log` and, in round 2, `branch-2.log`, `b0-3.log` | the timing gate of Q74: B0, the branch, B0 again in one simulator session, then the comparison with a verdict per kind; a second round (the branch, B0) when a kind is near or failed, see "Timing gate" |
| `scripts/capture.sh <dir> [--gate] [--compare <dir>]` | `<dir>/<device>/<theme>/<scenario>.png` | for every device: simulator screenshots of fixed scenarios, compared pixel by pixel; `--gate` takes the FR265 gate's 31, see "Captures" and "FR265 gate (M3)" |
| `.venv/bin/python -I tools/capture/sheet.py <dir> <device> <sheet.png> [--crop L,T,R,B] [--width N]` | `<sheet.png>` | one device's contact sheet: `frame1` and `frame12` of every theme from a `--gate` run, tiled into one image, see "Captures" |
| `scripts/release.sh <semver>` | `bin/release/v<semver>/wellface-<device>.prg`, `SHA256SUMS` | release builds for every device in `manifest.xml`, see "Release" |
| `scripts/sideload.sh [file.prg]` | `GARMIN/Apps/WELLFACE.PRG` on the watch | release build, then copy it to the watch over USB (or copy the given PRG) |
| `scripts/gen-size.sh [<W>x<H>]` | `source-round-<W>x<H>/Layout.mc` (not for 416x416), the fonts and contours below, the size's jungle lines | generate a screen size, or with no argument regenerate every size, with the fonts pinned to `tools/fontgen/FONTS_COMMIT`, see "Screen sizes" |
| `scripts/gen-fonts.sh [<W>x<H>...]` | `resources-round-<W>x<H>/fonts/`, `source-round-<W>x<H>/FontCatalog.mc`, `licenses/`, `tools/fontgen/FONTS_COMMIT` | regenerate the bitmap fonts, the icon font and the font catalog, for the given sizes or once per size folder, see "Fonts" |
| `scripts/gen-contours.sh [<W>x<H>...]` | `resources-round-<W>x<H>/contours/`, `source-round-<W>x<H>/ContourCounts.mc` | regenerate the contour texture's pieces and their counts, for the given sizes or once per size folder, see "Contour texture" |
| `scripts/get-design-fonts.sh` | `design/wellface-2/fonts/` (gitignored) | download the Saira fonts the Wellface 2 design generator (`design/wellface-2/generate.py`, `check.py`) reads, at the google/fonts commit in `design/wellface-2/FONTS_COMMIT`, checked against `design/wellface-2/fonts.sha256`; needs the network |
| `scripts/gen-golden.sh [--out <file>] [--snapshots-out <file>]` | `tests-round-416x416/GoldenValues.mc`, `catalog/CatalogSnapshots.mc` | regenerate the Wellface 2 golden values and the catalog snapshots from the design (`tools/goldengen/`), see "Golden values (Wellface 2)" |
| `scripts/check-generated.sh` | — | check generated layouts, contours and the Wellface 2 golden values and catalog snapshots and compare the Wellface 2 layout constants with the design spec (the Lint job runs it), see "Screen sizes" and "Golden values (Wellface 2)" |

Every build fails on any compiler warning. Type checking is strict, set in `monkey.jungle`.

`sideload.sh` exits 0 when exactly one full-size copy is confirmed on the watch, 1 when the copy is not confirmed and 2 when it could not run (no watch, an MTP app holding it, missing tools, failed build).

`run-tests.sh` starts the simulator hidden and in the background (`open -g -j`), so it takes no screen space and no focus; the tests still run in it. A simulator that is already running is left as it is. Set `CIQ_SIM_SHOW=1` to start it the usual way, with its window. `run-tests.sh` runs every device in `manifest.xml` in turn (only the one `CIQ_DEVICE` names, if set), each with its own test build and log, `bin/<device>/wellface-test.prg` and `bin/<device>/test.log`; an optional test name applies to every device. A device that fails does not stop the next one, even a device whose files are not installed (see [Device files](#device-files)). For each device the result is 0 when all tests pass, 1 when a test fails and 2 when the tests could not run (the build failed, or there is no `RESULTS` block because the simulator was not reachable, the app crashed or the run timed out). At the end it prints one summary line per device, for example `fr265: tests passed (Ran <n> tests)`, and exits with the worst device's result (2 over 1 over 0). It ignores `monkeydo`'s exit code, which is 1 even when every test passes (SDK 9.3.0). `scripts/build-test.sh` builds one device only (`CIQ_DEVICE`, default `fr265`) into `bin/wellface-test.prg`, like the other build scripts.

On Linux the simulator needs an X display, so run `xvfb-run -a scripts/run-tests.sh`; without one the script stops at once with `no X display`. It starts the simulator in the background (`$CIQ_SDK/bin/simulator`, because `bin/connectiq` runs it in the foreground and would block) unless one already listens on port 1234, and the next device reuses it. Each `monkeydo` run has a time limit of 180 seconds (a device takes well under a minute). When the limit is hit, the script kills `monkeydo`'s whole process group (its `java` child included) and the hung simulator, and reports `could not run`; the next device starts a new simulator. Ctrl-C stops the whole run, not only the current device.

## Wellface 2 transition

The shipped face and the default capture mode use `V1`. Its sources live in `source/v1/`, with shared tests in `tests/v1/` and 416×416 tests in `tests-round-416x416/v1/`. The numeric constants stay in the size-specific `Layout` modules. Constants needed by both faces have `V1_` names for the shipped face, and the 416×416 master still feeds `scripts/gen-size.sh` for both sizes. The capture gate reads its theme names from `source/v1/Theme.mc`.

Release, debug, timing and profile builds exclude `(:wellface2)`. Tests and the Wellface 2 captures (`scripts/capture.sh --w2`, which adds `tools/capture/wellface2.jungle` or `tools/capture/timing.jungle`) include it; the V1 captures leave it out like the shipped face, so they run with its memory (with the Wellface 2 code compiled in, the V1 capture face runs out of memory). W2-14 (#37) removes the exclusion and adds the Wellface 2 resource paths to the shipped build when it wires in the new renderer.

## Fonts

`scripts/gen-fonts.sh` runs the font generator (`tools/fontgen/generate.py`) for the sizes given as arguments, or once per size folder (`generate.py <W>x<H>`). It downloads the V1 source fonts fresh from Google Fonts and rewrites the generated files in `resources-round-<W>x<H>/fonts/` (BMFont `.fnt` + PNG pages, `fonts.xml`), the OFL license files in `licenses/`, and `source-round-<W>x<H>/FontCatalog.mc`, the font catalog: one entry per font, the icon font included, with its resource, glyph set, glyph widths (the `.fnt` xadvances), base, cap height and letter spacing. FaceModel measures text and the renderer loads and draws fonts through the same entry, and a glyph-coverage test (`tests/v1/GlyphCoverageTest.mc`) fails if any string the face can print uses a glyph its font lacks. Each font resource loads on its first use. The google/fonts commit: `gen-fonts.sh` reads google/fonts at the latest commit on `main` (Q31), or at `GOOGLE_FONTS_COMMIT=<sha>` when set, and the generator records the commit it read, as a SHA, in `tools/fontgen/FONTS_COMMIT` (generated; commit it with the fonts). With no `GOOGLE_FONTS_COMMIT`, the first size reads `main` and every other size reads the commit it recorded, so all sizes come from one commit. `scripts/gen-size.sh` pins to `FONTS_COMMIT` instead (unless `GOOGLE_FONTS_COMMIT` is set), so generating a size never moves the fonts of the others; it fails with `tools/fontgen/FONTS_COMMIT is missing; set GOOGLE_FONTS_COMMIT=<sha>` when the file is gone. Moving to a newer commit is a `gen-fonts.sh` run with no argument, over every size, in its own PR: both scripts refuse to move the commit for only some sizes, and `gen-fonts.sh` with sizes that leave out a size in the tree needs `GOOGLE_FONTS_COMMIT` set to the commit in `FONTS_COMMIT`. The fonts in the repo were generated from `29b4ec6df2522a8aee279414b78a07910b065874` (2026-11-13), and regenerating from it, or from `main` while upstream is unchanged, leaves `resources-round-416x416/fonts/`, the catalog and `licenses/` byte-identical (checked again on 2026-11-15 for the 86 px time font: `main` at `cc39c4c2c304bc368c9b7c311ea2bcc6013299fe` gives the same files; Big Shoulders last changed upstream on 2026-03-03; and on 2026-12-02, `main` at `38f49ace70adb7c6cfa5953562eba3fd59a01cb7`). Each run of the generator makes about 5–8 unauthenticated GitHub API calls (GitHub allows 60 an hour per address; the font files themselves come from `raw.githubusercontent.com`), so avoid many runs in one hour.

The V1 pixel sizes: `tools/fontgen/roles.py` holds each font's size on the 416x416 master by role (`V1Time` 86, `Date` 17, `NumberLarge` 48, `NumberMedium` 26, `NumberSmall` 22, `NumberXSmall` 18, `Goal` 15). At another size the generator takes them from the layout generator's `font_sizes()`: each scaled by W/416 and rounded half up (26 → 22.5 → 23 at 360x360), unless the size's override file sets the role in `[fonts]` (see "Screen sizes"). The date's letter spacing (2 px) stays in pixels at every size.

The V1 time font is Big Shoulders Display ExtraBold (the variable Big Shoulders at wght 800, opsz 72), 86 px on the master (Q8/Q16), glyphs `0–9 :` only: on the master the `0` rises 69 px above the baseline, every digit has a 42 px cell and the colon 21 px, so `08:42` is 189 px wide. Those three values and the icon size (24 px on the master) come from the size's `source-round-<W>x<H>/Layout.mc` (`V1_TIME_DIGIT_HEIGHT`, `V1_TIME_DIGIT_ADVANCE`, `V1_TIME_COLON_ADVANCE`, `ICON_SIZE`; at a generated size they are already scaled there, and the generator does not scale them again), read through the layout evaluator (`tools/layoutgen/layoutmc.py`), so the layout's `V1_SECONDS_X` and icon anchors and the fonts cannot disagree. Every digit is forced into the `V1_TIME_DIGIT_ADVANCE` cell and the colon into the `V1_TIME_COLON_ADVANCE` cell, each glyph centered in its cell (on the master the colon's own advance is 21 px, so forcing it changes nothing). The icons are drawn from the design's 24-unit grid scaled to `ICON_SIZE`, their strokes too (exactly 1:1 on the master). Never edit those files by hand; change `v1_specs` and `roles.py` (or `ICONS`, for the icon font) in the generator, or those `Layout.mc` values, and run the script again. Commit the generated files.

Two Google Fonts pins coexist until W2-16 (#39). V1 records its Google Fonts commit in `tools/fontgen/FONTS_COMMIT`. Wellface 2 fetches the Saira SemiBold fonts at `design/wellface-2/FONTS_COMMIT`. Before generating, the script runs `scripts/get-design-fonts.sh` to fetch missing Saira files and verify them against `design/wellface-2/fonts.sha256`. Wellface 2 uses `TIME_SIZE`, `BB_SIZE`, `TEXT_SIZE` and `SMALL_SIZE` from each size's `Layout.mc`, and the glyph sets from `design/wellface-2/out/spec.json`. The time bitmap rounds the widest digit's advance and the colon's advance to whole pixels. `FontCatalog.TIME_DIGIT_ADVANCE` and `FontCatalog.TIME_COLON_ADVANCE` expose the cells for one centered `drawText` of `HH:MM`. Text advances are untracked so the shared bitmap can draw metric values. Date layout applies `DATE_TRACKING` between glyphs.

The first run creates a gitignored `.venv/` with Python 3.15 (override with `PYTHON=<interpreter>`) and the pinned versions in `tools/fontgen/requirements.txt`. The generator fails, at every size, if a requested glyph is missing from a source font, if the V1 time font's `0` does not rise `V1_TIME_DIGIT_HEIGHT` (69 px on the master) ± 1 above the baseline (the design's digit height, measured like its `measureText('0').actualBoundingBoxAscent`, so the overshoot below the baseline is not counted), if a digit's or the colon's ink does not fit inside its cell, or if an asserted advance (`0` `V1_TIME_DIGIT_ADVANCE`; `:` `V1_TIME_COLON_ADVANCE`) differs; each of those messages names the `Layout.mc` constant to adjust (at a generated size, with a `[layout]` override). It also stops if `source-round-<W>x<H>/Layout.mc` breaks the evaluator's rules (see "Contour texture") or the size's override file is invalid.

The generator also writes `resources-wellface2/round-<W>x<H>/` and `source-round-<W>x<H>/Wellface2Fonts.mc`. The icon atlas rasterizes the footprint, double chevron, stress wave and Body Battery bolt from the design geometry in each size's `Layout.mc`. The glyph map exposes U+E010–U+E013, the font resource and the offset from an icon's center to its line top. Each icon takes one centered `drawText` in the part's color. The tracked date bitmap uses the Text font's baseline and adds `DATE_TRACKING` to each advance, so each left-aligned date part takes one call. Use `scripts/gen-fonts.sh --wellface2-extras` to regenerate these two atlases and the glyph map with the existing `.venv` and pinned design fonts. `scripts/check-generated.sh` compares the regenerated assets byte for byte when those inputs are available.

After regeneration, run `.venv/bin/python -I -m unittest discover -s tools/fontgen -p 'test_*.py'` to check both sizes against the design's font sizes, glyph sets, time cells and tracked date widths.

## Contour texture

`scripts/gen-contours.sh` runs the contour generator (`tools/contourgen/generate.py`, standard library only, no network; `PYTHON=<interpreter>` overrides `python3.15`, as for the fonts). It computes the final design's contour lines (its `topo`: lines l = 1…40 of 64 points, r = 13·l·f(t) around (132, 318), pen 2 and every 5th line pen 3), keeps the lines that reach the background disc (1–30), and cuts every segment so it stays at least half a pen inside r 194 and at least a pen width (plus 0.75 px, so rounding to whole pixels cannot break it) outside every well: the time band, the round fields and the bottom field measured at their rims, and the battery well (the arc band r 174–186 from −36° to +36° with its round caps). It reads the geometry, and the contour lines' peak, spacing and pens (`CONTOUR_PEAK_X`, `CONTOUR_PEAK_Y`, `CONTOUR_SPACING`, `CONTOUR_PEN`, `CONTOUR_MAJOR_PEN`; the line and point counts stay in the generator), from the size's `source-round-<W>x<H>/Layout.mc` through the layout evaluator, `tools/layoutgen/layoutmc.py`, and writes `resources-round-<W>x<H>/contours/contours.json` (the pieces as packed numbers, format in `source/v1/Contours.mc`) and `contours.xml` (its `jsonData` resource), and `source-round-<W>x<H>/ContourCounts.mc` (the last line that reaches the disc and the number of segments, which `tests/v1/ContourTest.mc` checks the table against). `scripts/gen-contours.sh` runs it for the sizes given as arguments, or once per size folder. It stops with an error if a rounded segment breaks a margin. Run it after any change to the wells, the rims, the disc or the `CONTOUR_*` values and commit the output: `tests/v1/ContourTest.mc` checks every segment against the static layer's wells and fails until the table is regenerated. Two runs give the same files. Linux gives the same bytes as macOS for 416x416 and for a trial 360x360 (checked with Python 3.13 and 3.15 on Debian, amd64 and arm64), and the Lint job checks it on every pull request (`scripts/check-generated.sh`, see "Screen sizes"). Another platform's `sin`/`cos` could in principle move an endpoint by one pixel where a point lands within rounding error of a half pixel; if that ever happens at a scaled size, the fix is to round the sampled points to a fixed number of decimals before cutting, as long as the 416x416 bytes stay the same. The test would still hold such a piece to the margins.

The layout evaluator (`tools/layoutgen/layoutmc.py`, standard library only, no `eval`) evaluates every `const` of `module Layout` in a size's `source-round-<W>x<H>/Layout.mc`, formulas included, and returns each constant's scaling tag (decision M14; the convention is at the top of that file). The shared `source/v1/Layout.mc` holds the types and functions; its only constants are arrays of enum names, and the evaluator's tests load it strictly too. It fails on a literal constant without exactly one tag, a tag on a formula or anywhere else, a number inside a formula other than a halving `2`, an undefined or forward name, or a duplicate. Its rules reach the whole file, classes and functions included: a string or character literal or a block comment anywhere in either file stops it, and a line comment that starts with `@` anywhere counts as a tag. `/` truncates toward zero, as in Monkey C. Its unit tests, with the layout generator's (see "Screen sizes"): `python3.15 -I -m unittest discover -s tools/layoutgen -p 'test_*.py'` (Python 3.11 or later). To check that a change keeps every value, save the baseline's shared and 416x416 layout files as `/tmp/Layout.shared.mc` and `/tmp/Layout.416.mc`. Apply any constant renames to the baseline copies, then run `python3 -I tools/layoutgen/compare_layouts.py /tmp/Layout.shared.mc /tmp/Layout.416.mc -- source/v1/Layout.mc source-round-416x416/Layout.mc` (each side merges its files; with exactly two files, `OLD NEW` still works). It reads the old side without the tag rules, prints every constant's old and new value, and exits 1 on a difference or a removed constant.

## Golden values (Wellface 2)

`scripts/gen-golden.sh` runs the golden exporter, `tools/goldengen/generate.py`, and writes `tests-round-416x416/GoldenValues.mc`: one Monkey C function per section and 416×416 catalog frame, in every theme, each returning its parts' descriptions. The exporter imports the design (`design/wellface-2/generate.py`), swaps its `measure()` for the generated bitmap fonts' advances (`resources-round-416x416/fonts/`), and reduces each goal icon's primitives to a glyph record. The grammar, rounding, baseline-to-top conversion and steps to add a section are in `tools/goldengen/README.md`. It fetches the design fonts when they are missing (`scripts/get-design-fonts.sh`, network) and creates the `.venv` with the pinned fontTools and Pillow when there is none; two runs give the same bytes. It also writes `catalog/CatalogSnapshots.mc`: every sample of the design's `frame_catalog()` at both sizes (360×360's `bb-60` included) as the Monkey C `Snapshot` that `FaceModel` takes, one function per sample, for the golden and model tests and the capture face. That folder is in no source path of `monkey.jungle`, so the release build leaves it out; the test build adds it with the overlay `test.jungle` (`scripts/build-test.sh` and `scripts/run-tests.sh` build with `monkey.jungle;test.jungle`), and the capture face's jungle (`tools/capture/monkey.jungle`) lists it. Run it after a change to the design, the bitmap fonts or `tools/goldengen/`, and commit the output. The 360×360 size has no golden values. V1's recorded golden values stay in `tests-round-416x416/v1/GoldenValues.mc` until the V1 face is retired.

`scripts/check-generated.sh` reruns the exporter into its temporary copy and compares both files (exit 1 on a difference) when `design/wellface-2/fonts/` holds the design fonts and the `.venv` exists, and prints a `skip:` line otherwise. The exporter's unit tests: `.venv/bin/python -I -m unittest discover -s tools/goldengen -p 'test_*.py'` (the tests that run the design are skipped without the design fonts). They include the substitution test: every text of every 416×416 catalog frame, placed with the bitmap advances, is at most 1 px from the design's vector placement, and every text that moves has a row in `docs/design-sync.md` › Wellface 2.

The design check, the Lint job's step for Wellface 2 (see "CI"), runs locally as: `scripts/get-design-fonts.sh`, `.venv/bin/python design/wellface-2/check.py` (without `-I`: it imports `generate.py` from its own folder), the exporter's unit tests, `scripts/gen-golden.sh` and `git diff --exit-code`.

Test budget (measured 2026-12-12, SDK 9.3.1, with the clock, static, goal, refresh-plan, pool, bubble, battery and draw-budget model slices, their golden tests and the catalog snapshots in the build). The test PRG from `scripts/build-test.sh` is 757,596 bytes on fr265 and 433,084 bytes on fr265s. `CIQ_DEVICE=<id> scripts/run-tests.sh` passes all 576 tests in about 118 s on fr265 and all 229 tests in about 29 s on fr265s, including build and simulator startup. The simulator's memory viewer gives no peak for a test run, so the memory check is that the suite loads and passes on both devices. Each device's suite checks its catalog draw budgets against the shared design counts. Each device's run must stay under 5 minutes and the test PRG under 1 MB, well inside CI's 30-minute job timeout. A model slice that crosses either budget splits its golden functions further or its tests into more files before it lands.

## Screen sizes

`source-round-416x416/Layout.mc` is the master (decisions M2, M13): hand-written, with its comments. Every other size's `source-round-<W>x<H>/Layout.mc` is generated from it by the layout generator, `tools/layoutgen/generate.py` (standard library only, no network, Python 3.11 or later), and never edited by hand. Only round screens (W = H) are supported.

The scaling rules (decision M14) follow each literal's tag. The factor is exactly `Fraction(W, 416)` (45/52 for 360x360), never a float such as 0.865, and every result is rounded half up, like `Layout.wholePixel` (Python's `round()` rounds a tie to even and is not used):

| Tag | Rule | 416 → 360 |
|---|---|---|
| `@len` | `round_half_up(v · W/416)` | `BAND_H` 88 → 76 |
| `@x`, `@y` | an offset from the center: `CENTER + sign(d) · round_half_up(abs(d) · W/416)`, so a tie moves away from the center and mirrored values stay mirrored | `BAND_Y` 78 (130 above the center, 112.5 → 113) → 67; `LEFT_FIELD_X`/`RIGHT_FIELD_X` 88/328 → 76/284 |
| `@px`, `@angle`, `@count`, arrays | copied | `WELL` 6, `BATTERY_FIRST` −34, `BEZEL_TICKS` 60, `V1_AOD_OFFSETS` |
| a formula | copied as written, so the compiler, contourgen and fontgen evaluate it from the scaled inputs | `LEFT_RING_RADIUS = LEFT_FIELD_RADIUS - LEFT_RING_PEN / 2` (30) |

The target's center comes from the master's own formulas with the scaled screen size. The fonts' pixel sizes scale the same way (see "Fonts"). The output is the master line for line: only the scaled literals' integers change, under a header that says it is generated, by which factor, and which overrides it applied, with their reasons (`// Overrides: none.` when there are none). It holds no date, so a second run gives the same bytes and leaves the file alone. A division that is exact on the master but leaves a remainder at the target (an odd scaled value halved, such as `ICON_SIZE` 21 in `LEFT_ICON_X`, or `(V1_DISC_RADIUS + BEZEL_OUTER) / 2` when `V1_DISC_INSET` scales to an odd value) truncates, which can move something by half a pixel; the generator prints a `warning:` line for each one on stderr and goes on, and the size's owner decides whether an override is needed.

Overrides fix what scaling gets wrong for one size, such as text that no longer fits. They live in `tools/layoutgen/overrides/round-<W>x<H>.toml`, one entry per value, each with its reason (M13):

```toml
[layout]
BATTERY_INSET = { value = 23, reason = "..." }

[fonts]
NumberMedium = { value = 22, reason = "..." }
```

`[layout]` sets a literal constant of the master, `[fonts]` a font's pixel size by role. The generator fails, naming the file and the key, on another table or key, a missing, empty or multi-line reason, a value that is not an integer, an unknown constant or role, a formula (override its inputs instead), an array, `SCREEN_WIDTH` or `SCREEN_HEIGHT`, `Icons` (override `ICON_SIZE` in `[layout]`), an override equal to the value scaling already gives (stale: remove it), and any override file for 416x416 (the master is never adjusted, M2). The rules are also in `tools/layoutgen/overrides/README.md`.

`scripts/gen-size.sh <W>x<H>` generates one size: layoutgen (skipped for 416x416, the master), then `gen-fonts.sh <W>x<H>` with the fonts pinned to `tools/fontgen/FONTS_COMMIT` (see "Fonts"), then `gen-contours.sh <W>x<H>`. For a size other than 416x416 it then adds the size's jungle lines when they are missing, after the last `round-<W>x<H>` path line: in `monkey.jungle`, `round-<W>x<H>.sourcePath = $(round-<W>x<H>.sourcePath);source-round-<W>x<H>`, and in `tools/capture/monkey.jungle`, `round-<W>x<H>.sourcePath = $(round-<W>x<H>.sourcePath);../../source-round-<W>x<H>` and `round-<W>x<H>.resourcePath = $(round-<W>x<H>.resourcePath);../../resources-round-<W>x<H>`. With no argument it regenerates every size that has a `source-round-<W>x<H>/Layout.mc`; run it that way after any change to the master or to `tools/layoutgen/`, and commit every size's output in the same PR. A second run changes nothing. It needs the network (fonts) and resolves the font commit before it changes anything.

`scripts/check-generated.sh` checks that nobody edited a generated layout or contour file by hand: in a temporary copy of the generators, the master and the override files, it reruns layoutgen for every size but 416x416 and contourgen for every size, all found from the tree, then compares each output with the tree (`cmp`, file by file) and names each file that differs or is missing, with the command that regenerates it (exit 1; exit 2 when a generator fails). It never touches the working tree, and unlike `git diff` it also catches an edit to a generated file not yet committed. Fonts are left out, since they need the network. The Lint job runs it on Linux (see "CI"), which also shows that contourgen there reproduces the contours committed from macOS.

The same script runs `python3 -I tools/layoutgen/check_spec.py` to compare the evaluated Wellface 2 constants and AOD offsets at 416x416 and 360x360 with `design/wellface-2/out/spec.json`. The checker lists any mismatches and causes the script to exit 1.

The sizes in the tree: `416x416`, the master (the FR265), and `360x360`, generated (the FR265S, experimental). `tools/layoutgen/overrides/round-360x360.toml` holds two overrides, each with its reason: `BATTERY_INSET` 22 (scaled 24), so the battery caps clear the time band's rim, and `CENTER_RING_PEN` 10 (scaled 12), so the center number fits inside its ring. A size is shared by every device of that family: another 360×360 round device at API 5.2 or later (the face's `minApiLevel`) uses the same `source-round-360x360/` and `resources-round-360x360/` and adds only its line to `manifest.xml`. The Venu 2S is 360×360 but API 5.0, so it does not qualify. The porting steps are in `CONTRIBUTING.md` › Device support.

## Run in the simulator

`scripts/run-sim.sh` builds, starts the simulator and loads the face. It stays attached and prints the face's log; press Ctrl+C to stop it.

To try a long press, hold the left mouse button on a field for about a second. The simulator shows a plain launch view (for example "Body Battery launched") instead of a Garmin page; File → Kill App, then `scripts/run-sim.sh` again, brings the face back.

To check Always On, choose Settings → Display Mode → Always-On in the simulator (High Power switches back), then File → View Screen Heat Map. The heat map window shows the current luminance usage, and its 24-Hour Simulation reports the peak luminance usage and whether burn-in was detected (simulator of SDK 9.3.0).

### Unattended scripts in the background

The unattended scripts (`run-tests.sh`, `capture.sh`, `timing-sim.sh`, `timing-gate.sh`, `profile-sim.sh`) never take the screen, the keyboard focus or the mouse, so the Mac stays usable while they run, Spaces and full-screen apps included. On macOS they start the simulator hidden in the background (`open -g -j`). `timing-sim.sh` (so `timing-gate.sh`) and `profile-sim.sh` restart it first and wait until it listens for `monkeydo`; `capture.sh` restarts it only when its window is not on the main display (see [Captures](#captures)) and finds the window by its id in the window list; `run-tests.sh` leaves a running one as it is. Each stops its `monkeydo` with the processes `monkeydo` started. `run-sim.sh` and `run-profile.sh` still bring the simulator to the front, since they are for working in it by hand. Each script keeps the Mac awake while it runs (`caffeinate`); closing the lid sleeps the Mac all the same and stops any of them.

| Script | Display asleep or screen locked | Needs |
|---|---|---|
| `run-tests.sh` | works: the tests talk to the simulator through `monkeydo` only and need no window | nothing more |
| `capture.sh` | stops with the reason (exit 2): the window server draws no window while the display sleeps or the screen is locked | the Screen Recording permission for the app that runs it |
| `timing-sim.sh`, `timing-gate.sh`, `profile-sim.sh` | stop with the reason (exit 2): the display mode and the memory viewer exist only as menu items and a window, and System Events cannot click them in a locked session | the Accessibility permission for the app that runs it: run them from Terminal |

`capture.sh`, `timing-sim.sh` (and so `timing-gate.sh`) and `profile-sim.sh` check the display and the session first and again during the run, and stop with one line naming the cause: a display asleep, the screen locked, or another user's session at the screen. Those three also keep the display awake while they run (`caffeinate -d`), but locking the screen by hand still stops them. An agent's shell usually lacks the Accessibility permission (System Events then fails with error -1719); start the UI-scripting scripts in Terminal without bringing it to the front, from a `.command` file: `open -g -a Terminal <file.command>`.

## Profile

`scripts/build-profile.sh` builds the release build with profiling support (`-k`). `scripts/run-profile.sh [file.prg]` builds it (or takes the given PRG), starts the simulator and loads it; the simulator then opens its profiler (File → View Profiler) and starts it by itself (SDK 9.3.0).

The measurement scenario is fixed (described below), so numbers stay comparable from one change to the next. `scripts/profile-sim.sh <file.prg> <out dir> [run name]` runs it unattended in about four minutes: it restarts the simulator, sets Settings → Display Mode → High Power, loads the PRG (heart rate changes about every second: the simulator's default complication data), waits for the profiler's log to grow, waits 30 s, switches to Settings → Display Mode → Always-On, waits 3 minutes, reads File → View Memory (current and peak memory; the memory viewer is the only source of the peak), ends the profiler's run with File → Kill App, waits for its log to stop growing and reads it. It drives the menus by UI scripting with the simulator hidden in the background, so it needs macOS, the Accessibility permission for the app that runs it (Terminal) and the display awake and unlocked (see [Unattended scripts in the background](#unattended-scripts-in-the-background)), but the Mac stays usable while it runs: it moves no mouse and sends no key (the profiler's Stop button ignores accessibility clicks, so File → Kill App stops it instead). Run it twice per build: the spread between the two runs is the profiler's noise. Profile base and branch under the same power conditions: macOS Low Power Mode made the simulator about twice as slow in one test.

It writes `<run>.PRF` (the profiler's log), `<run>.txt` and `<run>-memory.txt`. `tools/profile/prf.py <file.PRF> <file.prg.debug.xml> [function ...]` turns a log into the profiler's table (calls, Total, Actual and Average time in µs per function) and also splits `WellfaceView.onUpdate` into high-power and Always On updates. The numbers to compare are the Average Time of the high-power and the Always On update, `FaceModel.compute`, `FaceModel.computeAod` and `DataReader.readComplication` (mostly the heart-rate read: it runs every second, Body Battery and stress once a minute), and the peak memory.

The script reads the log itself because the profiler window can show nothing: with SDK 9.3.0 the simulator wrote the log under the name of an earlier build of the same app (`WELLFACE-TEST.PRF`) and then looked for that build's debug file, failing with "Unable to load debug.xml data for this app". The `.PRF` format is not documented; `prf.py` describes what was read from it.

On the watch (verified on the FR265, 2026-11-14): create the log files first with `scripts/watch-logs.sh create WELLFACE.PRF` (and `WELLFACE.TXT` for `System.println` output), sideload a profile build with `scripts/sideload.sh bin/wellface-profile.prg`, unplug and wear it, plug in again and copy the log back with `scripts/watch-logs.sh get WELLFACE.PRF <local file>`. `prf.py` reads it with the build's `.prg.debug.xml`. Two differences from the simulator's log: the watch starts a new log each time the face starts (seen after a return from a widget; a return from the widget loop alone does not restart the face, see "Timing build"), so it holds only the last run; and its clock advances only while the face's code runs, so times are execution time, not wall time. Whether the files must exist beforehand was not tested (they did). Sideload the normal build afterwards and delete the log files (`scripts/watch-logs.sh delete <NAME>`).

## Timing build

The watch's profiler counts only the face's own code, not native drawing, and the simulator's profiler gives only averages, so update times on the watch come from the timing build. `scripts/build-timing.sh` builds `bin/wellface-timing.prg`: the release build (`-r`) plus `timing.jungle`, which swaps the `(:timing)` module in `source/Timing.mc` in for its `(:notiming)` no-op stand-in. Every other build (`monkey.jungle`, the capture face) leaves the timing code out; only the no-op calls remain.

With `System.getTimer()` (milliseconds) it records:

| Kind | What |
|---|---|
| `update` | a high-power update (`WellfaceView.onUpdate` after the display-mode check); the first after a start, a show or a wake is filed under the next three kinds instead |
| `first` / `firstAod` | the first update after a face start, in high power or AOD; it includes the static layer paint |
| `show` | the first high-power update after the view was hidden and shown again without a restart; the static buffer is kept |
| `wake` | the first high-power update after AOD (or a screen off, which comes after AOD) |
| `aod` | an AOD update |
| `asleep` | a high-power update while the face sleeps: after `onEnterSleep` the FR265 can keep the screen lit in high power (a tap keeps it lit), with an update once a minute and no seconds |
| `frame` / `aodFrame` | `FaceModel.update` / `FaceModel.updateAod` on their own; a change of the second alone (the seconds' fast path) is not timed as a `frame` |
| `staticScreen` / `staticBuffer` | the static layer paint (`Renderer.paintStatic`), straight on the screen or into its buffer. They are two kinds because the two paints differ about tenfold, and one median over both falls between them. A log from before the split has one code, `s`; `summary.py` files each such reading by whether a `contoursBuffer` reading sits inside it |
| `minute` | a rebuild of the minute layer (the static buffer copied into the minute buffer, then every part that changes at most once a minute) |
| `contours` / `contoursBuffer` | the contour texture alone, inside a `static` reading: on the screen (the frame drawn straight there after a face start or a new face config) or into the static buffer |

An update's time covers the face's own code in `onUpdate`, the `frame`, `static` and `minute` readings inside it included; whatever the system does after `onUpdate` returns (copying to the screen) is outside it. `System.getTimer()` counts whole milliseconds, so compare medians over many updates, and note that a difference under about 1 ms cannot be seen.

On the FR265 (2026-11-15, two wears) a return from a widget takes one of two paths. Scrolling the widget loop and going back to the face only hides the view (`onHide`, then `onShow`): the face keeps running with its static buffer, and the next update is a `show`. Opening a widget in full stops the face (`AppBase.onStop`): going back starts it again, and the next update is a `first`, with the static layer painted again. A wear for the cost limits needs both.

The readings stay in memory and are printed (`System.println`) only when the face enters AOD (`onEnterSleep`), when the view is hidden (`onHide`) or the app stops (`onStop`), and at the end of an update that leaves the buffer nearly full (240 readings), so no print falls inside a timed part. Each flush prints `timing flush <reason> <count>`, then the readings, 20 to a line, each as a one-letter code and its milliseconds (`timing F198 S92 u19 f4 u23`; codes in `tools/timing/summary.py`). The watch moves `WELLFACE.TXT` to `WELLFACE.BAK` once it passes about 5 kB and starts a new one (seen on the FR265, 2026-11-15); a later move replaces the `.BAK`, so a log that grows past about 10 kB loses its start. The short format keeps a 10-minute wear well under 5 kB. `tools/timing/summary.py <log> [<log> ...]` prints per kind the count, median, 10th and 90th percentile, minimum, maximum and mean, for each log and pooled, and warns when readings are missing (a flush cut short, or readings before the first header).

On the watch:

1. Fully quit Garmin Express and OpenMTP, connect the watch.
2. `scripts/watch-logs.sh create WELLFACE.TXT`: the watch writes `System.println` output only into an existing file named after the PRG.
3. `scripts/build-timing.sh`, then `scripts/sideload.sh bin/wellface-timing.prg`.
4. Unplug, make sure Wellface is the active face, and wear it for 5–10 minutes:
   - at least 12 wakes (raise the wrist or press a button), each kept awake 10–15 s by tapping the screen now and then (short taps; a long press on a field opens its page), then left to fall back to Always On. This gives the 100 or more per-second updates a wear needs; wakes of a few seconds gave 57 in 12 wakes;
   - at least 3 returns from the widget loop (Up or Down or a swipe from the face, scroll, then back to the face) and at least 3 from a widget opened in full (select a widget in the loop, then Back to the face). Button names may differ slightly.
5. Plug in again, list the logs with `scripts/watch-logs.sh list` and copy them back: `scripts/watch-logs.sh get WELLFACE.TXT <dir>/wearN.txt`, and if a `WELLFACE.BAK` is listed, `scripts/watch-logs.sh get WELLFACE.BAK <dir>/wearN.bak`; then `cat <dir>/wearN.bak <dir>/wearN.txt > <dir>/wearN-all.txt` (the `.BAK` first).
6. Read it: `python3 -I tools/timing/summary.py <dir>/wearN-all.txt`. There must be no warning, and the flushes must add up to the wear: about one `sleep` per wake, one `hide` per return from the widget loop and one `stop` per widget opened in full. High-power updates come in two groups about 4 ms apart on the watch, with and without a recomputed frame (heart rate changed or not; a second that only moves the seconds counts as without), so the plain median jumps with the mix; compare the `update+frame` and `update-frame` medians (or the mean) between builds. `update+minute` lists the updates that rebuilt the minute layer (they are in one of the two groups as well), and `perWake` the summed high-power update time of each time awake (a wake and the updates after it, up to the sleep flush that ends them; it grows with the time awake). Compare against a wear of the previous build taken the same way.
7. Repeat steps 2–6 for a second wear (first `scripts/watch-logs.sh delete WELLFACE.TXT` and, if present, `delete WELLFACE.BAK`, then create `WELLFACE.TXT` again, so each wear has its own log); the difference between the two wears is the noise.
8. Afterwards: delete `WELLFACE.TXT` and `WELLFACE.BAK` the same way and run `scripts/sideload.sh` to put the normal release build back.

In the simulator, `scripts/timing-sim.sh bin/wellface-timing.prg <log file> [loads]` runs a fixed scenario unattended and prints the summary: it restarts the simulator and loads the PRG 5 times (by default), each time High Power (heart rate changing about every second, the simulator's default complication data) for 10 s, Always-On 5 s, High Power 5 s, Always-On 4 s. The first wait, enough for about 50 per-second readings per 5-load run and for the minute layer to be built (the first 2 to 3 s), can be changed with the environment variable `TIMING_AWAKE_SECONDS` (a positive integer, default 10). Like `profile-sim.sh` it switches the display mode through the menus by UI scripting with the simulator hidden in the background (macOS, the Accessibility permission, the display awake and unlocked; about 28 s per load, and the Mac stays usable). By hand, `scripts/run-profile.sh bin/wellface-timing.prg` loads the PRG and prints the same lines when the display mode is switched to Always-On or the app is killed (File → Kill App). Simulator times are for information only; compare watch timings only with watch timings.

The scripts retry the simulator's start-up flakiness themselves (the helpers are in `scripts/common.sh`, so `profile-sim.sh` has them too): a menu click that fails (System Events `Invalid index`, or error -1719 "Can't get menu bar 1 of process simulator" right after a start) is tried up to 3 times, 1 s apart; a simulator that does not start (LaunchServices error -600 right after the previous one quit) is tried again after 3 s, up to 3 attempts; and a load that prints no timing lines is repeated once with a fresh `monkeydo` (a second empty load stops the script, since the PRG is then probably not a timing build). A locked screen, a display asleep or another user's session is never retried: the script stops at once with that reason.

### Timing gate

`scripts/timing-gate.sh <base.prg> <branch.prg> <out dir> [loads]` runs the plan of Q74 (agreed 2026-12-11, #24) on the FR265 only (`CIQ_DEVICE` picks another device; time the FR265S only when a change touches what is specific to 360×360, that is its layout, fonts or buffers), 5 loads per run. Build both PRGs with `scripts/build-timing.sh` and copy each aside, since the next build overwrites `bin/wellface-timing.prg`. Like `timing-sim.sh` it needs the Accessibility permission for the app that runs it (Terminal), and the display awake and unlocked.

It runs in up to two rounds, in one simulator session:

1. **Round 1**: B0 (`b0-1.log`), the branch (`branch-1.log`), B0 again (`b0-2.log`), then the verdict. A run of loads takes about 2.5 minutes; one round of three runs took about 7.6 minutes on the FR265. If every kind passes, the gate stops here with exit 0.
2. **Round 2**, only when a kind is `fail` or `near` after round 1: the branch again (`branch-2.log`), then B0 again (`b0-3.log`), and the verdict is taken over all five logs (three B0, two branch). This is the rerun that Q74's noise rule asks for before a kind with few readings fails. No third round runs by itself; if a kind is still `near`, the gate says so and leaves the call to you (rerun the gate for a fresh set, or judge from the table). `TIMING_GATE_ROUNDS=1` turns round 2 off.

The table has, per kind that both sides have readings for, the B0 count and pooled median, the B0 band (the lowest and highest median of the single B0 runs: the noise of the session), the branch's count and pooled median, the median of each branch run and the change of the pooled median in percent. `tools/timing/gate.py` does the comparison; run it on its own with `python3 -I tools/timing/gate.py --b0 <B0 log> [<B0 log> ...] --branch <branch log> [<branch log> ...]`.

| Verdict | Meaning |
|---|---|
| `fail` | the per-second update (`update` or `update+frame`) is more than 10% slower by pooled median; any other kind is more than 10% slower by pooled median, every branch run's median is above the top of the B0 band, and there are at least 2 branch runs |
| `near` | no fail, but more than 7% slower by pooled median, or a kind other than the per-second update that is more than 10% slower without being confirmed (one branch run, or a branch run inside the B0 band): confirm with round 2 |
| `pass` | none of the above |

The exit status follows: 0 every kind passes, 1 a kind fails, 3 a kind is near and none fails, 2 the run could not start. After round 1 a `near` or `fail` starts round 2; the exit status is the verdict of the last round. p90 is shown by `summary.py` but not gated. AOD kinds are compared with B0 here too; Q74's AOD allowance (the spike's figure plus 10%) is judged by hand from the table.

**A/A check.** `scripts/timing-gate.sh x.prg x.prg <dir>` (the same PRG as base and branch) must pass. A `fail` there means the rule is too tight for the session's noise, not that the branch is slow; a `near` after round 1 is normal for kinds with few readings (`wake`, `first`, `minute`), and round 2 settles it. The first A/A self-test printed a fail for `wake` (B0 band 32.0 to 33.0, one branch run at 52.0) because round 1 had no confirmation; `tools/timing/fixtures/gate-aa-*.log` hold that run, and the tests check that it stays `near`.

For a device other than `fr265`, set `CIQ_DEVICE` for both scripts, since `timing-sim.sh` loads the PRG into the simulator as that device: `CIQ_DEVICE=<id> scripts/build-timing.sh`, then `CIQ_DEVICE=<id> scripts/timing-sim.sh bin/wellface-timing.prg <log> 5`. Compare a device's simulator timings only with the same device's, taken on the same Mac.

## Captures

`scripts/capture.sh <dir>` takes simulator screenshots of the face in fixed scenarios, named after the final design's frames (their numbers in the design's frame list) and fed each frame's data, so a capture can be compared by eye with the frame: `frame1` (normal: 08:42:37, T5 12/11, stress 27, Body Battery 56, heart rate 62, 1.147 / 3.110 steps, battery 78%), `frame1sec00` (frame 1 at second 00, the widest seconds), `frame2` (level 1 warnings), `frame3` (level 2 warnings), `frame5` (active: heart rate 142 in zone 3, 17:30), `frame7` (step goal reached, 3.512), `frame11` (missing data), `frame11b` (1.147 / 10.000 steps, too long for the icon) and `frame12` (Always On), plus four cases the design has no frame for: `goalReached` (exactly the goal), `warning` (level 2 everywhere, battery 5%, heart rate in zone 5), `longSteps` (12.345 of 15.000) and `steps100000`. Each scenario goes through the renderer's per-second path, as on the watch: a frame with the second and heart rate before the scenario's, repainted until the minute layer is built from it, then a seconds-only update and a heart-rate-only update to the scenario's data. `CAPTURE_FULL_REPAINT=1` forces the renderer's full repaint instead, for every capture of the run (its fallback when the graphics pool has no room; it logs `wellface: no room for the minute layer (forced), full repaint`, and the script stops the device with exit 2 when a capture other than `frame12`, which paints only the Always On frame, does not log that line), so the two paths can be compared within one build. The per-second path draws the minute content into a buffer, and the simulator's anti-aliasing in a buffer differs slightly from drawing on the screen: up to 9 of 255 in a channel along the edges of lines, arcs and text. It builds the capture face (`tools/capture/`: the face's own FaceModel, Renderer, fonts and resources, fed a fixed snapshot instead of sensors) once per scenario and theme, loads it and captures the simulator window.

Each capture waits for the capture face to finish painting, not for a fixed time. Once the scenario's final frame is painted (the first repaint after the heart-rate-only update, or for `frame12` the first repaint of the Always On frame), the capture face prints one line, `capture: ready <theme> <scenario>` (for example `capture: ready mint frame1`), which `monkeydo` passes on. The script waits for that line in the log of the `monkeydo` it has just started, so the app of the previous capture, which keeps running until the new one is loaded, cannot stand in for it. It then waits 1 s more, for the simulator window to show the frame, and captures the window. If the line has not come after 60 s (the capture face crashed, for example because its minute layer was never built, or the simulator hangs), or `monkeydo` stops before it comes, the script prints `monkeydo`'s log and stops that device with exit 2. So a capture never starts before the scenario's final frame has been painted, however slow the Mac; only the window's update in that last second is still timed. If `capture.sh` is stopped (Ctrl+C), it stops the `monkeydo` it started, with the processes `monkeydo` started.

It runs every device in `manifest.xml` in turn (only the one `CIQ_DEVICE` names, if set) and writes `<dir>/<device>/<theme>/<scenario>.png`; each device's build goes to `bin/<device>/capture.prg`. A device that fails does not stop the next one, even a device whose files are not installed (see [Device files](#device-files)).

- Without `--gate` it captures every scenario in one theme: mint, whatever theme the built-in face config names, so captures stay comparable when the face's theme changes. `CAPTURE_THEME=<theme name> scripts/capture.sh <dir>` (for example `volt`) captures another theme; the name is lowercase, as in `source/v1/Theme.mc`, and an unknown one stops the script (exit 2) instead of silently capturing mint.
- `--gate` takes the captures of the [FR265 gate](#fr265-gate-m3): every scenario in mint, plus `frame1` (high power) and `frame12` (Always On) in each other theme named in `source/v1/Theme.mc` (the theme list is read from there), 31 captures per device with the ten themes. `CAPTURE_THEME` set together with `--gate` stops the script (exit 2) before any capture.

**Contact sheet.** For a device other than the FR265, the reviewer looks at a gate run by eye (`CIQ_DEVICE=<id> scripts/capture.sh <dir> --gate`; there is no baseline to compare with). `.venv/bin/python -I tools/capture/sheet.py <dir> <device> <sheet.png>` tiles that run's `<dir>/<device>/<theme>/frame1.png` (high power) and `frame12.png` (Always On) into one PNG: the themes in `source/v1/Theme.mc`'s order, five to a row, each theme's high-power capture above its Always On capture, each tile labelled with device, theme and mode. It only reads captures; it does not compare them. Without `--crop` it cuts off the window's title and status bars; `--crop L,T,R,B` crops every capture to a box in the capture's pixels, for example the watch's screen (the box is the display location in the device's `simulator.json`, times the display scale, moved by the window's frame; the script's docstring gives the boxes for `fr265` and `fr265s` on a 2x display). `--width N` sets each tile's width (default 360). It exits 1 when a capture is missing (its tile stays empty and says so) and 2 on a usage error.

The capture face has no manifest of its own in the repo. Before building, the script writes `tools/capture/scenario/manifest.xml` (gitignored, next to the scenario file it writes for each build) from the main `manifest.xml`, with the capture face's own app id and entry, so the capture face builds for exactly the face's devices, permissions and API level, and never replaces Wellface. (`monkeyc` refuses a device that the jungle's manifest does not list, and its `-m` manifest option cannot be combined with a jungle, SDK 9.3.0.) A direct `monkeyc` build of `tools/capture/monkey.jungle` therefore needs one run of the script first.

The simulator runs hidden in the background and its window is captured by its id, so the capture needs neither the front nor the mouse, and the Mac stays usable (see [Unattended scripts in the background](#unattended-scripts-in-the-background)). Captures are taken on the main display (the one with the menu bar), at its scale: 2x on a MacBook's built-in Retina display, where an FR265 capture is 1262×1860 pixels. When no simulator runs, the script sets the window position the simulator starts at (`WindowX` and `WindowY` in its `simulator.ini`) to the main display's top left corner; a running simulator whose window is on another display is quit and started again, since the script never moves a window. The warm-up capture below must be the window's size at the main display's scale, or the device stops with exit 2.

The first capture after the simulator starts or switches device could differ around the face, while the simulator window was not yet focused. So before each device's first capture the script loads that build, captures it once and throws that capture away; what is captured is unchanged. If a run's first capture still differs only around the face (outside the screen disc), run it again before treating that as a change.

With `--compare <dir>` it then compares each capture of the run with the file at the same path under `<dir>` (`<dir>/<device>/<theme>/<scenario>.png`), pixel by pixel, in every channel (the window's title bar and status bar, and its one-point frame at the left and right edges, left out), and prints a line per capture and a total; a capture missing under `<dir>` counts as a difference. `--tolerance N` permits a change of up to N in each 8-bit RGB channel. The default is 0 and the V1 gate uses that exact comparison. Only the run's own captures are compared, so `<dir>` may hold more (a `--gate` run under `<dir>` serves as the baseline of a plain run too). `.venv/bin/python -I tools/capture/compare.py [--tolerance N] <before dir> <after dir>` compares every PNG under the second folder with the one at the same path under the first; use it for captures in another layout, such as the flat `<dir>/<scenario>.png` of the script before the per-device folders.

For each device the result is 0 when everything was captured and any comparison passed, 1 when a capture exceeds the tolerance or is missing, and 2 when it could not run (build failed, no simulator, missing permission, display asleep or screen locked). At the end it prints one summary line per device, for example `fr265: captured, identical (all 31 captures identical)`, and exits with the worst device's result (2 over 1 over 0). Two runs of the same build give identical captures.

Captures are machine-specific (display scale, simulator version), so compare only captures taken on the same Mac, both on its main display. Captures taken at different display scales (the base on a 1x external display and the branch on a 2x built-in one, say) can never be pixel-equal; `--compare` reports them as `size differs ... captured at different display scales: rerun the base`. Within a run, every capture must have the size of the device's warm-up capture: if the window moves to a display with another scale during the run, the script says so and captures every scenario of that device again at the new size, up to twice, then stops the device with exit 2. The screen must stay unlocked and the display awake for the whole run (the script keeps the display awake and checks before every capture): the window server draws no window otherwise, so `screencapture` fails. Keep them in the gitignored `captures/` folder. It needs macOS and the Screen Recording permission for the app that runs it (not Accessibility), and `.venv` (created by `scripts/gen-fonts.sh`) for `--compare`.

### Wellface 2 capture and timing

`scripts/capture.sh <dir> --w2 all` captures the 43 FR265 design frames and the seven FR265S previews plus eight 360 px snap-boundary cases. Use `CIQ_DEVICE` to run one device. The catalog set comes from `design/wellface-2/out/spec.json`. The snap cases use the normal snapshot with Body Battery set to 4, 7, 8, 11, 43, 46, 47 or 50. Use `--w2 <frame>` for one catalog snapshot and `CAPTURE_THEME` for a single theme, or `--w2 snap-bb-47` for a single snap case on the FR265S. `--build-only` writes `<dir>/<device>/<theme>/<frame>.prg` without starting the simulator.

Run the buffered and forced full-repaint sets on the same Mac. Use a per-channel tolerance of 9 for this comparison. The simulator rounds RGB565 colors differently when drawing into a buffer and directly to the screen, and the largest measured channel difference was 9 out of 255. A graphics pool allocation failure fails the capture and prints the simulator log. Both paths write the renderer and FaceModel's static, minute and second totals to each PNG's sibling `.draws` file. The counts include clears and both clip operations, and exclude bitmap copies. The normal budget is 48 / 21 / 6 and both AOD cases use 1 / 3 / 0.

```sh
scripts/capture.sh captures/w2 --w2 all
CAPTURE_FULL_REPAINT=1 scripts/capture.sh captures/w2-full --w2 all --compare captures/w2 --tolerance 9
for dir in captures/w2 captures/w2-full; do
    for device in fr265 fr265s; do
        .venv/bin/python -I tools/capture/draws.py "$dir" "$device"
    done
    .venv/bin/python -I tools/capture/poollevel.py "$dir" --crop 227,486,947,1206
done
.venv/bin/python -I tools/capture/sheet.py captures/w2 fr265 captures/w2-fr265.html \
    --w2 --crop 229,520,1061,1352
.venv/bin/python -I tools/capture/sheet.py captures/w2 fr265s captures/w2-fr265s.html \
    --w2 --crop 227,486,947,1206
```

`draws.py` checks each renderer tally against the frame's `FaceModel.drawBudget` on both devices and against goldengen's adjusted totals on the FR265. The [goldengen draw budget rules](../tools/goldengen/README.md#draw-budget-rules) describe how the raw design counts become the renderer tiers. `poollevel.py` reads the first row of exposed pool fill and compares it, to the pixel, with the 360 px levels generated by `generate.py` in `spec.json`.

Open the two HTML sheets in a browser. Each capture is next to the matching design SVG, including its embedded Saira fonts. Record accepted differences in [Design sync](design-sync.md#wellface-2). The crop boxes above use the standard simulator window on a 2x display. Use the display bounds from the device's `simulator.json` and the window frame if the window differs.

`luma.py` measures Q67's mean gamma luma over the inscribed disc as a percentage of full white. Supply a cropped square screen or pass `--crop L,T,R,B` with the screen bounds in capture pixels. The following boxes use the standard simulator window on a 2x display. Use the display bounds from the device's `simulator.json` if the window differs.

```sh
for device in fr265 fr265s; do
    case "$device" in
        fr265) box=229,520,1061,1352 ;;
        fr265s) box=227,486,947,1206 ;;
    esac
    for png in captures/w2/"$device"/*/aod*.png; do
        printf '%s ' "$png"
        .venv/bin/python -I tools/capture/luma.py --crop "$box" "$png"
    done
done
```

The limit is 6% at 08:08 and 08:42 for every theme and size. Use single-frame captures for theme and size combinations outside the set above. This command checks the four ink edges of the drawn `08:42` against its Saira outlines (not `spec.json`'s `ink_box`, which is the envelope of every digit in every cell) after reducing each 2x crop to device pixels. A pixel counts as ink past half the step from the well to the time's color, so the simulator's smoothed window reads each edge at its midpoint. The tolerance is 1.5 px: whole-pixel glyph rasterization and the whole-pixel string start (the 360 px string is 261 px wide, so it starts half a pixel right of the design) each add up to half a pixel. The 360 px `normal` frame uses the same time position as `normal-noseconds`.

```sh
.venv/bin/python -I - <<'PY'
import sys
from PIL import Image

sys.path.insert(0, "design/wellface-2")
import generate as design

devices = {
    "fr265": (416, (229, 520, 1061, 1352)),
    "fr265s": (360, (227, 486, 947, 1206)),
}
failed = False
for device, (size, screen_box) in devices.items():
    g = design.layout(size)
    inks = [design.centered_glyph_ink(design.TIME, ch, g.time_size, x, g.time_baseline)
            for ch, x in zip("08:42", design.time_positions(size))]
    target = (min(b.left for b in inks), min(b.top for b in inks),
              max(b.right for b in inks), max(b.bottom for b in inks))
    frame = "normal-noseconds" if size == 416 else "normal"
    with Image.open(f"captures/w2/{device}/mint/{frame}.png") as window:
        screen = window.convert("RGB").crop(screen_box).resize((size, size), Image.Resampling.BOX)
    left, top = round(target[0]) - 4, round(target[1]) - 4
    region = screen.crop((left, top, round(target[2]) + 4, round(target[3]) + 4))
    well = screen.getpixel((size // 2, top))
    pixels = region.load()
    step = [[sum(abs(a - b) for a, b in zip(pixels[x, y], well)) for x in range(region.width)]
            for y in range(region.height)]
    half = max(map(max, step)) / 2
    lit = [(x, y) for y, row in enumerate(step) for x, value in enumerate(row) if value > half]
    if not lit:
        raise SystemExit(f"{device}: no time ink found")
    xs, ys = zip(*lit)
    actual = (min(xs) + left, min(ys) + top, max(xs) + 1 + left, max(ys) + 1 + top)
    delta = tuple(a - b for a, b in zip(actual, target))
    print(f"{device}: {actual}, delta {tuple(round(v, 2) for v in delta)} px")
    failed |= any(abs(value) > 1.5 for value in delta)
raise SystemExit(failed)
PY
```

For Q31, check `Dc.setClip`, `Dc.clearClip`, `Dc.fillPolygon` and `Dc.drawArc` in the [current Connect IQ API reference](https://developer.garmin.com/connect-iq/api-docs/Toybox/Graphics/Dc.html) for deprecations or replacements.

For timing, build B0 at commit `5fd3b5a` with `CIQ_DEVICE=fr265 scripts/build-timing.sh` and copy `bin/wellface-timing.prg` to `captures/b0/fr265.prg` in this checkout. Use the same SDK and simulator session for the comparison. The Wellface 2 timing captures use the catalog's fixed minute data, the simulator's seconds and the 08:08 AOD frame. Timing records static screen and buffer paints and minute rebuilds with the capture counters disabled.

```sh
for frame in normal widest; do
    CIQ_DEVICE=fr265 scripts/capture.sh captures/w2-timing --build-only --timing --w2 "$frame"
    CIQ_DEVICE=fr265 scripts/timing-gate.sh captures/b0/fr265.prg \
        "captures/w2-timing/fr265/mint/$frame.prg" "captures/w2-timing/fr265-$frame"
    python3 -I tools/timing/summary.py captures/w2-timing/fr265-"$frame"/branch-*.log
done
```

Use the gate's B0 comparison for the awake kinds. For AOD, use the pooled branch median and the W2-01 spike median plus 10%. The FR265 spike medians were 13.0 ms for `normal` and 12.5 ms for `widest`.

For memory, build each device's release PRG on B0 and on the branch with `CIQ_DEVICE=<device> scripts/build-release.sh`. Save `bin/wellface-release.prg` from those builds under `captures/b0/<device>-release.prg` and `captures/w2-memory/<device>-release.prg`. On the branch, build and load the widest Wellface 2 capture as well. Record peak heap and graphics-pool use via **File → View Memory** and PRG bytes via `wc -c`.

```sh
scripts/capture.sh captures/w2-memory --build-only --w2 widest
for device in fr265 fr265s; do
    for prg in "captures/b0/$device-release.prg" "captures/w2-memory/$device-release.prg" \
        "captures/w2-memory/$device/mint/widest.prg"; do
        wc -c "$prg"
        CIQ_DEVICE="$device" scripts/run-profile.sh "$prg"
    done
done
```

## FR265 gate (M3)

Every PR of the multi-device work (issue #1, decision M3) proves that the Forerunner 265 is unchanged, pixel for pixel. Run these steps on the PR's base (the commit it branches from) and on its branch, on the same Mac, and post the results in the PR. A second worktree of the base (`git worktree add <folder> <base>`) keeps both side by side; each worktree's scripts use their own `bin/`.

1. **Tests.** `CIQ_DEVICE=fr265 scripts/run-tests.sh` passes on both, and its summary line reports the expected `Ran <n> tests`: the base's count, plus the tests the PR adds and says so.
2. **Golden values.** The golden files are unchanged: `git diff --stat <base> -- tests-round-416x416/` shows nothing for `GoldenValues.mc` or `v1/GoldenValues.mc`, or, when the PR moves it, `git diff -M100% --stat <base>` shows a pure rename. The only exception is M18: the font renaming may change the font name strings in it by mechanical substitution (a size-based name such as the 48 px number font's becoming `NumberLarge`), and that PR shows that the reverse substitution gives the old file byte for byte.
3. **Captures.** `CIQ_DEVICE=fr265 scripts/capture.sh <base dir> --gate` on the base, then `CIQ_DEVICE=fr265 scripts/capture.sh <branch dir> --gate --compare <base dir>` on the branch: all 31 captures identical (exit 0, `fr265: captured, identical (all 31 captures identical)`). Take both on the same Mac with the same main display, so both come out at the same scale. One gate run for `fr265` takes about 4 to 5 minutes. On a base older than `--gate`, whose `capture.sh` writes a flat `<dir>/<scenario>.png`, build the same layout with `scripts/capture.sh <base dir>/fr265/mint` and, for each other theme, `CAPTURE_THEME=<theme> scripts/capture.sh <base dir>/fr265/<theme>`.
4. **Timings (M19)**, only when the PR changes `source/`, `resources/`, a `source-round-*/` or a `resources-round-*/` folder: on the base and on the branch, `scripts/build-timing.sh`, copy `bin/wellface-timing.prg` aside (the next build overwrites it), then `scripts/timing-gate.sh <base prg> <branch prg> <dir>` (B0, branch, B0, then the branch and B0 again if a kind is near or failed; see [Timing gate](#timing-gate)). It passes when the gate prints `gate: pass` (the gate runs its second round by itself on `near` or `fail`). Post the gate's table in the PR. The one watch measurement, after sub-issue 5, follows [Timing build](#timing-build).

What the capture comparison does not cover:

- The window's title bar and status bar: the top and bottom 3.5% of each capture are cropped before comparing (the status bar shows the app's memory use), so a change there is not seen. The window's one-point frame at the left and right edges is cropped too: it only shows whether the window is active.
- The direct-drawing path. The gate captures the per-second path, where the minute layer is drawn into a buffer; the frames drawn straight on the screen (the full repaint, the renderer's fallback when the graphics pool has no room) are not compared. `CAPTURE_FULL_REPAINT=1` captures that path instead: run the gate with it on both sides when a PR touches it, and compare it only with captures of the same path (buffer and screen anti-aliasing differ).
- Anything outside the fixed scenarios in the simulator: other data, and the watch's own rendering.

## Sideload to the watch

One-time setup: install libmtp (on macOS: `brew install libmtp`). A C compiler is needed too (on macOS: the Xcode Command Line Tools). `sideload.sh` finds libmtp through `pkg-config` or Homebrew, so no path is configured.

1. Fully quit Garmin Express and any MTP client (OpenMTP): only one program can hold the watch's USB connection.
2. Connect the watch with the cable and run `scripts/sideload.sh`. It builds the release PRG, compiles the MTP helper `bin/mtp-push` from `tools/sideload/mtp_push.c` the first time (or after the source changes), removes any `WELLFACE.PRG` still waiting in `GARMIN/Apps`, sends the new one, and checks in a fresh MTP session that exactly one full-size copy is there.
3. Unplug the watch and choose Wellface from the watch-face list (menu names may differ slightly).

The helper works around three FR265 MTP quirks: the watch rejects storage id 0 (so the stock `mtp-sendfile` fails), an uncached session made it store a sent file twice, and its object list can be stale within a session, so every check opens a new one.

Without the script, an MTP client works too: open the watch in OpenMTP, copy `bin/wellface-release.prg` into `GARMIN/Apps` (the FR265 spells the folder `Apps`), then quit OpenMTP.

To update, run `scripts/sideload.sh` again. The watch installs a sideloaded PRG and then deletes the file, so an empty `Apps` folder does not mean the face is gone.

To remove the face, use Garmin Express on the computer (it also connects over MTP): open the watch's Connect IQ apps section, filter by watch faces and remove Wellface (menu names may differ slightly). Fully quit Garmin Express afterwards, before running `scripts/sideload.sh`.

## Release

`scripts/release.sh <semver>` (for example `scripts/release.sh 0.1.0`) builds every product listed in `manifest.xml` with the release flags of `scripts/build-release.sh`, signed with your developer key (`CIQ_DEV_KEY`), into `bin/release/v<semver>/wellface-<device>.prg`, and prints and writes the SHA-256 sums (`SHA256SUMS`). It refuses a version that is not SemVer or an output folder that already exists, and it publishes nothing. Releases are built on the maintainer's machine with the real developer key; the key never goes to CI (Q50).

To publish, tag the commit on `main` and create the GitHub Release. The notes carry the install and uninstall steps from "Sideload to the watch":

```sh
scripts/release.sh 0.1.0
gh release create v0.1.0 bin/release/v0.1.0/* --title v0.1.0 --notes-file <notes file>
```

`release.sh` builds a PRG for every device in `manifest.xml`, so each release carries `wellface-fr265.prg` and `wellface-fr265s.prg`. The release notes (the `<notes file>` above) list every file in a "Supported devices" table with its status, and mark a device that no owner has confirmed on a watch:

| Device | File | Status |
|---|---|---|
| Forerunner 265 | `wellface-fr265.prg` | Maintained, checked on a real watch |
| Forerunner 265S | `wellface-fr265s.prg` | Experimental, simulator only: built and checked in the simulator, never run on a watch |

A device keeps "Experimental, simulator only" until its owner confirms the face on a watch (Q47, Q54). The install steps in the notes say that the experimental file is untested on hardware.

The reasoning behind the release format is in `docs/research/ci-and-distribution.md`, "Distribution through GitHub Releases".

## CI

Workflows are in `.github/workflows/`. Facts and open questions behind them: `docs/research/ci-and-distribution.md`.

| Workflow | Runs | Required | Needs |
|---|---|---|---|
| `pr-title.yml`, job `Conventional PR title` | pull requests | yes | nothing |
| `lint.yml`, job `Lint` | push to `main`, pull requests | yes | nothing: Python 3.15 (`actions/setup-python`, pinned by SHA), shellcheck on `scripts/`, ruff on the Python in `tools/`, the Python unit tests in `tools/layoutgen/` (the layout evaluator's, which load every `source-round-<W>x<H>/Layout.mc` and the shared `source/v1/Layout.mc` strictly, and the layout generator's), the design check (a `.venv` with the pinned fontTools and Pillow, the design fonts from google/fonts, `design/wellface-2/check.py`, the goldengen unit tests, `scripts/gen-golden.sh` and `git diff --exit-code`; needs the network), `scripts/check-generated.sh` (generated layouts, contours and golden values up to date), actionlint on the workflows |
| `build.yml`, job `Monkey C build and unit tests` | push to `main`, same-repo pull requests | no | the secrets `GARMIN_USERNAME` and `GARMIN_PASSWORD` of a dedicated Garmin account without 2FA |

The build job compiles the face for every device in `manifest.xml` in an `ubuntu:24.04` container (the SDK 9.3.1 simulator needs it), then runs every device's unit tests in the Linux simulator (`scripts/run-tests.sh`, under an Xvfb display the step starts). A run that ends with exit 2 (`could not run`, for example a hung simulator) is retried once with a fresh simulator; a failing test (exit 1) is never retried. The job takes about 2.5 minutes, of which the tests take about 70 seconds. It downloads the pinned SDK zip (SHA-256 checked) and the device files fresh on every run and caches nothing from Garmin, signs with a throwaway key made in the job, and does not run on pull requests from forks (the job is skipped); on other runs it passes with a notice, running no other step, when the secrets are absent. The job is not a required check, and a fork PR gets no run, so `scripts/run-tests.sh` on your machine is still required before a PR. To run the lint checks locally: `shellcheck scripts/*.sh`, `ruff check tools`, `python3.15 -I -m unittest discover -s tools/layoutgen -p 'test_*.py'` (Python 3.11 or later), `scripts/check-generated.sh`, the design check (see "Golden values (Wellface 2)") and `actionlint`.
