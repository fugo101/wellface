# Wellface

A custom Connect IQ watch face, written in Monkey C, for round AMOLED Garmin watches. The Forerunner 265 is the only maintained device; the Forerunner 265S is an experimental, simulator-only sample port; others are community ports (see Device support). Open source on GitHub (`fugo101/wellface`, Apache-2.0).

The name refers to the single dark well that holds the face and to wellness. There are several themes (Q42), so keep names, code and docs free of a fixed color. Colors go through a palette/theme.

## Language and personal data
- Everything in the repo is English: code, comments, docs, commit messages, issues and PRs. Exceptions (Q51): data the watch returns (Vietnamese weekday forms) and the Claude Design export in `design/claude-design/`, kept as exported.
- The repo is public. Use placeholders and made-up values for names, emails, machine paths (`/Users/...`), the developer key's location and health numbers (steps, heart rate, goals).
- The Garmin SDK, device files and Garmin fonts stay out of the repo (the Connect IQ developer agreement does not allow redistributing them).

## Docs
Read `docs/decisions.md` before coding. Reach for the others when their topic comes up.

| Doc | What it holds |
|---|---|
| `docs/decisions.md` | Every agreed decision (Q1–Q75). Only the maintainer changes one, in the same PR as the change that needs it; ask in the issue first |
| `docs/spec.md` | The face as built: layout, fields, themes, refresh plan, Always On, testing |
| `GLOSSARY.md` | The project vocabulary: fields are named by position, the metric decides how a field is drawn |
| `docs/research/connect-iq-platform.md` | Verified Connect IQ platform facts for the FR265, with sources and open questions |
| `docs/research/ci-and-distribution.md` | CI, licensing, multi-device and release findings |
| `docs/build.md` | Build, test, simulator, profiling, release, CI and sideload commands (`scripts/`) |
| `docs/design-sync.md` | Where the built face differs from the final design. Add a row whenever a change departs from the design |
| `docs/design-brief.md` | The brief given to Claude Design (historical) |
| `CONTRIBUTING.md` | Issue-first rules, device support, PR flow |
| `CODING_STANDARDS.md` | The rules reviewers hold changes to |

### The design file

`design/wellface-2/` holds the current design. Run `scripts/get-design-fonts.sh`, then use `.venv/bin/python` with `design/wellface-2/generate.py` to produce the gallery, frames and `out/spec.json`, and with `design/wellface-2/check.py` to verify them. The generated spec records geometry, themes, snapshots and draw counts. The V1 Claude Design export remains in `design/claude-design/` until its separate retirement work.

## Device and platform (verified)
- FR265: Connect IQ API **5.2**, round 416×416 AMOLED. Store: deviceTypeId 272, partNumber `006-B4257-00`.
- FR265S (`fr265s`, partNumber `006-B4258-00`): round 360×360 AMOLED, also API 5.2, graphics pool 2 MB (3 MB on the FR265). An experimental sample port, checked in the simulator only.
- Complications (API 4.2+) available: HR, stress, Body Battery, Pulse Ox, respiration, recovery time, steps, intensity minutes, weather. **No sleep score** (needs API 6.0.2), HRV status or Training Readiness.
- Long-press on a field of a CIQ face: `onPress` (API 4.2) + `Complications.exitTo`.
- AMOLED in AOD/low-power mode: since the Venu 2, the SDK docs give the rule as **less than 10% of the screen's luminance** (the older "10% of pixels, no pixel lit > 3 minutes" rule was for the original Venu). Breaking the rule makes the watch turn the screen off. Which rule the FR265 firmware enforces is not documented; the simulator heat map decides (File → View Screen Heat Map, low-power mode on). Wellface 2 has a 6% design budget (Q67). The time and date move one pixel per minute around a loop inside ±4 px to limit physical burn-in.
- A sideloaded face has **no Settings page in the phone app**. All configuration is hard-coded in the built-in face config (or an on-watch menu if ever needed).
- The face reads goals (`stepGoal`, the weekly intensity-minutes goal) from the watch; the wearer's goal is never entered by hand. Step goals can be in Garmin's auto mode, which changes daily.

## Device support
Community project: the maintainer guarantees only the Forerunner 265. Another device is added by its owner, issue first, with simulator screenshots (Always On heat map included) and an on-watch confirmation; the porter is listed in `.github/CODEOWNERS` for the files of the device's screen size. A port must not change a single FR265 pixel (the FR265 golden tests stay unchanged). A port adds files only (`scripts/gen-size.sh <W>x<H>`, an override file where scaling gets a value wrong, a `manifest.xml` line); files are per screen size, not per device, and the 416×416 design is the only master (Q54). The FR265S is the sample: experimental, simulator only, with no golden values until an owner confirms it on a watch. Details: `CONTRIBUTING.md` › Device support, `docs/decisions.md` Q47 and Q54.

## Development setup
- Requirements: the latest stable JDK (the SDK needs 11 or higher; 17, 25 and 27 tested; use the arm64 build on Apple Silicon), the Connect IQ SDK and the device files of every device in `manifest.xml` (FR265 and FR265S; every build fails without them), all downloaded through the Connect IQ SDK Manager (needs a Garmin account). The scripts are developed and verified on macOS.
- Developer key: an RSA 4096 private key in DER format, kept **outside the repo** and pointed to by `CIQ_DEV_KEY`. Every build is signed with it (`monkeyc -y <key>`). Never commit, copy or print the key.
- Editor: VS Code/Cursor with the official extension `garmin.monkey-c` (not on Open VSX, so Cursor needs the .vsix). Agents build with the SDK CLI (`scripts/`).
- Installing on a watch: `scripts/sideload.sh` builds the release PRG and copies it to `GARMIN/Apps` over MTP with libmtp (see `docs/build.md`). Garmin Express and OpenMTP must be fully quit; OpenMTP is the manual fallback.

## Testing

- **`FaceModel` is the single test seam.** It resolves the config and takes a snapshot of the clock, readings, goals and heart-rate zones. It describes the awake and Always On frames, the read plan, the change kinds that invalidate parts and the long-press targets. Incremental updates match a full compute for the same snapshot. The 416×416 Wellface 2 goldens come from the design generator with bitmap advances. A model slice adds its golden section through `tools/goldengen`. The independent V1 golden suite remains in the test build through W2-16 (#39).
- Keep data reading, drawing and complication dispatch thin. Use the simulator to check the sleep/wake transitions, the read and press logs, the fixed-snapshot app path, Always On and the capture gate. The commands are in `docs/build.md`.
- Before a PR, run `scripts/build-release.sh` with zero warnings and `scripts/run-tests.sh`. For visual changes, run `scripts/capture.sh <dir> --gate` before and after. See `docs/build.md` › FR265 gate (M3).
- Run `scripts/gen-fonts.sh` for fonts, resource declarations and the font catalog, `scripts/gen-contours.sh` for contours and their counts, `scripts/gen-size.sh` for scaled layouts, and `scripts/gen-golden.sh` for Wellface 2 golden values and catalog snapshots. Never edit generated files or golden values by hand.
- A change to `source-round-416x416/Layout.mc` or `tools/layoutgen/` regenerates every size with `scripts/gen-size.sh` with no argument. `scripts/check-generated.sh` must pass.

## Performance

- The view shows seconds during per-second updates and clears them when the face sleeps. The hour and minute stay at the same anchors. Only heart rate uses the per-second sensor cadence. The other readings use the minute and wake cadences. Always On reads the clock and draws the time and date.
- The static buffer holds background, well, lip and both sets of goal ticks. It is stale when either lit count changes. The minute buffer adds the minute-rate content, including the pool. Steady updates copy that buffer and overlay seconds and the heart-rate bubble. When a layer becomes stale, the renderer paints the current frame on screen first and builds at most one buffer per following update. A graphics allocation failure uses direct drawing for stale layers.
- Keep bitmap fonts to the glyphs in use. The shipped builds exclude V1 code and its resource declarations. The font loader and timing instrumentation serve both versions during the transition.
- Use the Q74 timing gate for render-path changes and record the Q67 heat map and gamma luma for Always On changes. See `docs/build.md`.

## Workflow
- Default branch `main`. Work on a branch; every change goes through a PR, squash-merged, with a Conventional Commits title (`type(scope): summary`). CI and the PR template: `CONTRIBUTING.md`, `docs/build.md` › CI.
- Open an issue before a port, a new metric, field kind or theme, a layout or color change, or a change to `FaceModel`, the render path or the refresh plan.

## Agent skills

### Issue tracker

Issues live in GitHub Issues on `fugo101/wellface` (public), via the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

Default labels: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`, plus `device: <id>` labels, applied as GitHub labels. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` + `docs/adr/` at the repo root; existing decisions live in `docs/decisions.md`. See `docs/agents/domain.md`.
