# Contributing to Wellface

Wellface is a custom Connect IQ watch face for round AMOLED Garmin watches, written in Monkey C. The maintainer guarantees only the Garmin Forerunner 265. Issues and pull requests from outside are welcome. Everyone taking part follows the [Code of Conduct](CODE_OF_CONDUCT.md).

## Ways to contribute

- **Bug reports.** The face draws or behaves differently from the design ([`design/wellface-2/`](design/wellface-2/)), [`docs/spec.md`](docs/spec.md) or [`docs/decisions.md`](docs/decisions.md). A simulator screenshot helps; say which device and firmware you saw it on.
- **Ideas.** A new metric or theme. Check [`docs/decisions.md`](docs/decisions.md) first: many choices are already agreed, and a few are deliberately out of scope.
- **Device ports.** See [Device support](#device-support) below. Always an issue first.
- **Documentation.** Fixes and clarifications to the README, docs, glossary or research notes.
- **Code.** Fixes and features, after the issue-first step below where it applies.

Open an issue with one of the issue forms. For a security vulnerability, do not open an issue: follow [`SECURITY.md`](SECURITY.md). For questions, see [`SUPPORT.md`](SUPPORT.md).

The repository is public. Do not paste personal data into an issue, PR or comment: no real names or emails, no machine paths such as `/Users/<name>/...`, no developer key, and no health data from your own watch (step counts, heart rate and the like). Use made-up values.

## Open an issue first

Open an issue before you start on:

- a port to another device;
- a new metric or theme, or a change to the layout, palette or metric assignments;
- a change to `source/FaceModel.mc` or the render path, to the refresh plan, or to how often data is read;
- anything that touches `docs/decisions.md`. A decision there is changed only by the maintainer, in the same PR as the change that needs it.

Small fixes elsewhere (a typo, a broken link, an obvious bug with a test) can go straight to a PR.

New issues get the `needs-triage` label. The maintainer then moves them to one of these ([`docs/agents/triage-labels.md`](docs/agents/triage-labels.md)):

| Label | Meaning |
| --- | --- |
| `needs-info` | Waiting on the reporter for more information |
| `ready-for-agent` | Fully specified; an automated agent can implement it |
| `ready-for-human` | Fully specified; needs a human implementer |
| `wontfix` | Will not be actioned |

Device labels such as `device: fr265` say which device an issue is about. An issue labeled `ready-for-human`, `good first issue` or `help wanted` is open to outside contributors. Say in the issue that you are taking it, to avoid duplicate work.

## Device support

Wellface is a community project. Devices come in three kinds:

| Kind | Meaning |
| --- | --- |
| Maintained | The maintainer owns the watch, tests every release on it and guarantees it works. Today: the Forerunner 265 only. |
| Community | Someone else owns the watch, ported the face to it and looks after it. No guarantee from the maintainer. |
| Experimental | Ported and checked in the simulator only, with no owner yet; the maintainer marks it so on purpose. No guarantee. Today: the Forerunner 265S. |

To add a community device:

1. **Open an issue first** with the "Device port" form. Say which device, its screen size and API level, and that you own one, and whether its size already has folders (`source-round-<W>x<H>/`; today 416×416 and 360×360). Only round AMOLED screens are supported; a MIP or rectangular screen starts as its own issue. A port adds files: the steps are in [How a port is built](#how-a-port-is-built) below. Agree the approach in the issue before you write code.
2. **The porter owns the device.** A port that cannot be confirmed on a real watch is not accepted. The only exception is a sample port the maintainer marks "experimental / simulator-only" on purpose. Today that is the Forerunner 265S, which has no owner; it keeps that label until someone who owns one confirms it on a watch.
3. **The PR shows evidence:** simulator screenshots of the main states and of Always On with the heat map (File → View Screen Heat Map; menu names may differ slightly), captures of all six themes in high power and Always On, the graphics-pool check ([`docs/research/connect-iq-platform.md` › Measuring the graphics pool](docs/research/connect-iq-platform.md#measuring-the-graphics-pool-simulator)), and your confirmation that you ran it on the watch. Run the build scripts with `CIQ_DEVICE=<id>` for your device as well as with the default `fr265`; `scripts/run-tests.sh` and `scripts/capture.sh` run every device in `manifest.xml`, yours included. Everyone who builds then needs your device's files installed in the SDK Manager, or every build script fails, for every device ([`docs/build.md` › Device files](docs/build.md#device-files)).
4. **The porter becomes the device's maintainer** and is listed in [`.github/CODEOWNERS`](.github/CODEOWNERS) for the files of the device's screen size (`/source-round-<W>x<H>/`, `/resources-round-<W>x<H>/`, `/resources-wellface2/round-<W>x<H>/`, `/tools/layoutgen/overrides/round-<W>x<H>.toml`), and for its device folders if it has any. Files are per size, not per device: when several devices share a size, all their porters are listed on those lines and own the size together. GitHub then asks each of them to review changes to those files.
5. **A port must not change a single Forerunner 265 pixel.** The Forerunner 265 golden tests (`tests-round-416x416/GoldenValues.mc`) stay unchanged, and the capture gate (`CIQ_DEVICE=fr265 scripts/capture.sh <dir> --gate --compare <baseline dir>`) reports no difference for it. The whole procedure is in [`docs/build.md` › FR265 gate (M3)](docs/build.md#fr265-gate-m3).
6. **An unmaintained device is removed.** If a community device breaks across a release and nobody fixes it, the maintainer removes it from `manifest.xml`. It can be added again with a new port.

### How a port is built

A new screen size is added by files, and nothing the Forerunner 265 build compiles changes. The Forerunner 265S (`fr265s`, 360×360) was added this way, as the sample. The rules behind each step are in [`docs/spec.md` › Screen sizes](docs/spec.md#screen-sizes-q54).

1. **Device files.** Install your device's files in the SDK Manager. The device must support Connect IQ API 5.2 or later (`connectIQVersion` in its `compiler.json`), the face's `minApiLevel`; lowering it would change `manifest.xml` for the Forerunner 265 too.
2. **Generate the size**, if its folders do not exist yet: `scripts/gen-size.sh <W>x<H>`. It needs the network (fonts are downloaded), and it writes `source-round-<W>x<H>/` (`Layout.mc`, `FontCatalog.mc`, `Wellface2Fonts.mc`), `resources-round-<W>x<H>/fonts/` and `resources-wellface2/round-<W>x<H>/` and the size's lines in `monkey.jungle` and `tools/capture/monkey.jungle`. The layout is the 416×416 master scaled by fixed rules; the master is never edited for a port. Never edit a generated file by hand.
3. **Override what scaling gets wrong, and only that.** A failing property test or the contact sheet shows it: such as text that no longer fits. Put the fix in `tools/layoutgen/overrides/round-<W>x<H>.toml`, one entry per value with its reason (format: [`tools/layoutgen/overrides/README.md`](tools/layoutgen/overrides/README.md)), and run `scripts/gen-size.sh <W>x<H>` again.
4. **Manifest.** Add `<iq:product id="<id>"/>` to `manifest.xml`. CI then builds the device, `scripts/release.sh` ships `wellface-<id>.prg`, and the test and capture scripts include it.
5. **Checks**, each with `CIQ_DEVICE=<id>`:
   1. `scripts/build-release.sh` builds with zero warnings, and `scripts/run-tests.sh` passes the shared and property tests. A size other than 416×416 has no golden values until an owner confirms it on a watch.
   2. `scripts/capture.sh <dir> --gate`, then compare the six themes in high power and Always On ([`docs/build.md` › Captures](docs/build.md#captures)). Look at every tile against the Forerunner 265's.
   3. The Always On heat map stays under the 6% luminance budget at 08:08 (File → View Screen Heat Map, low-power mode on; menu names may differ slightly).
   4. The graphics pool: do both full-screen buffers fit? The method is in [`docs/research/connect-iq-platform.md` › Measuring the graphics pool](docs/research/connect-iq-platform.md#measuring-the-graphics-pool-simulator). Record simulator timings for reference ([`docs/build.md` › Timing build](docs/build.md#timing-build)).
   5. On the watch: your confirmation that it runs (step 2 of the list above).
6. **Prove the Forerunner 265 unchanged** with the [FR265 gate](docs/build.md#fr265-gate-m3). The port's diff adds files, and changes only `manifest.xml`, the lines `gen-size.sh` appended to the two jungles, and docs (`CODEOWNERS` included).
7. **CODEOWNERS:** add the size's paths with your handle (item 4 of the list above).

**A size shared by several devices.** Another device of an existing size, at API 5.2 or later, reuses that size's folders. Its porter adds the manifest line and runs the checks above with their own device id; the size's files already exist and are not regenerated. If that port needs an override, the override changes the size for every device that shares it, so every porter of the size reviews it. The Venu 2S is also 360×360, but it is an API 5.0 device, below the face's `minApiLevel`, so it cannot be added this way.

**When a device folder is needed.** Only for a quirk of one device that its size cannot express. Prefer an override for the whole size. Verified by test compiles (SDK 9.3.0; [`docs/research/connect-iq-platform.md`](docs/research/connect-iq-platform.md), "Device folders"):

- **Resources:** a folder `resources-<id>/` next to `monkey.jungle` is picked up for that device without a jungle line and overrides resources by id: list only the ids it replaces, and the rest still come from the size folder. `tools/capture/monkey.jungle` does not see it by itself and needs `<id>.resourcePath = $(<id>.resourcePath);../../resources-<id>`.
- **Layout:** a device that needs different `Layout` values gets its own source folder `source-<id>/` with the full set the size folder holds (`Layout.mc`, `FontCatalog.mc`, `Wellface2Fonts.mc`), and the line `<id>.sourcePath = $(base.sourcePath);source-<id>` in `monkey.jungle` (and `$(base.sourcePath);../../source-<id>` in the capture jungle). That line replaces the size folder for the device. Starting the line from `$(<id>.sourcePath)` or the size's variable keeps the size folder too and fails with "Redefinition" errors, since a constant cannot be defined twice. The device copy does not follow when the size is regenerated, and `scripts/check-generated.sh` does not check it, so it is a last resort.

## Development setup

Follow [README › Build, test and sideload](README.md#build-test-and-sideload) for the tools, and [`docs/build.md`](docs/build.md) for every script. You generate your own developer key; never commit it, and never commit anything from the Garmin SDK or device files (the Connect IQ developer agreement does not allow redistributing them).

Before you open a PR, run what applies:

```sh
scripts/build-release.sh   # must build with zero warnings; type checking is strict
scripts/run-tests.sh       # unit tests in the simulator, for every device in manifest.xml
```

- **A visual change:** capture before and after with `scripts/capture.sh <dir> --gate` and `--compare`, and put the screenshots in the PR. Check Always On with the heat map when the change touches it.
- **A change that must leave the Forerunner 265 as it is** (a refactor, a port, the multi-device work): run the [FR265 gate](docs/build.md#fr265-gate-m3) on the PR's base and on its branch and post the results.
- **A change to a generator** (`tools/fontgen/`, `tools/layoutgen/`): run `scripts/gen-fonts.sh` or, for `tools/layoutgen/`, `scripts/gen-size.sh` with no argument, and commit the output. Never edit the generated files by hand.
- **A change to `source-round-416x416/Layout.mc` or `tools/layoutgen/`:** keep the scaling tags and formulas (the convention is at the top of `source-round-416x416/Layout.mc`), run the layout tools' tests, `python3 -I -m unittest discover -s tools/layoutgen -p 'test_*.py'`, and regenerate every size with `scripts/gen-size.sh` (no argument), committing every size's output in the same PR ([Screen sizes](docs/build.md#screen-sizes)).
- **A change to `scripts/` or `tools/`:** run `shellcheck` on shell scripts and `ruff check` on Python. After any change to a generator, the master layout or an override file, run `scripts/check-generated.sh`: the Lint job fails when a generated layout, font or golden file differs from what its generator writes.
- **A change to a workflow:** run `actionlint`.
- **A docs-only change:** check that links resolve and that nothing personal slipped in.

CI runs the lint checks and, for pull requests from this repository, a build plus the unit tests (in the simulator) for every device in `manifest.xml`. The build needs repository secrets, so it does not run on pull requests from forks, and it is not required; run `scripts/run-tests.sh` yourself before you open the PR, and the maintainer builds and tests your change locally.

## Branches, commits and PR titles

- Work on a branch, not on `main`. Open the PR against `main`.
- Write commit messages and the PR title in [Conventional Commits](https://www.conventionalcommits.org/) form: `type(scope): summary`, for example `fix(layout): ...` or `docs: ...`. Allowed types: `feat`, `fix`, `perf`, `deps`, `revert`, `docs`, `style`, `chore`, `refactor`, `test`, `build`, `ci`. The `Conventional PR title` check enforces the PR title.
- PRs are squash-merged and nothing else, so the PR title becomes the commit subject on `main`. Keep one topic per PR.
- Fill in the PR template. Link the issue with `Closes #<number>`.

## Code and documentation rules

The reasons are in [`CODING_STANDARDS.md`](CODING_STANDARDS.md); in short:

- `FaceModel` is the only test seam. New logic goes there, with a test; drawing and sensor code stay thin.
- Colors come from the theme, never as a literal in layout or logic.
- Performance rules (static buffer, minute layer, what may be drawn each second) hold for every change to the render path.
- Fonts come from the generator only.
- Everything in the repo is in English: code, comments, docs, issues and PRs.
- Use the terms in [`GLOSSARY.md`](GLOSSARY.md) and avoid the synonyms it lists. A new domain term goes into the glossary in the same PR.
- Update [`docs/spec.md`](docs/spec.md), [`docs/design-sync.md`](docs/design-sync.md) or [`docs/build.md`](docs/build.md) in the same PR when a change alters what they describe.

## No personal identifiers

Do not commit or post usernames other than GitHub handles, email addresses, host paths, serial numbers or the personal numbers of your own watch (steps, goals, heart rate). Use placeholders such as `<path to your developer key>`.

## Review

The maintainer reviews every PR, on a best-effort basis. A PR is merged only when the required checks are green (`Conventional PR title` and the lint job) and review comments are resolved. Review follows [`CODING_STANDARDS.md`](CODING_STANDARDS.md).

## Releases

release-please proposes the next [SemVer](https://semver.org/) version from Conventional Commits that touch what ships. The maintainer decides when to cut a release. As a contributor, use the right PR title type. Use `feat`, `fix`, `perf` and `deps` only for changes that ship in the PRG (`source*/`, `resources*/`, `manifest.xml`, `monkey.jungle`); merging one prompts release-please to open or update the release PR. Use `build` for scripts and tools, `ci` for workflows, `docs` for documentation and `test` for tests, even when the PR also touches a root file such as `README.md` or `CLAUDE.md`. Mark breaking changes with `!`.

Each GitHub Release carries one `wellface-<device>.prg` per device in `manifest.xml` and notes with install and uninstall steps. The maintainer builds the files locally with the developer key in `CIQ_DEV_KEY`; the key never goes to CI. See [Release](docs/build.md#release).

## License

Wellface is licensed under Apache-2.0 ([`LICENSE`](LICENSE), [`NOTICE`](NOTICE)). By submitting a contribution, you agree that it is licensed under the same terms (Apache-2.0, section 5). There is no CLA and no DCO sign-off; a `Signed-off-by` line is optional. Do not add code, fonts or images under a license that is not compatible, and list third-party material in `NOTICE`.
