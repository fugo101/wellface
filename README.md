# Wellface

<img src="docs/images/store/hero.png" alt="Wellface in the Mint theme beside the tagline Wellness at a glance: Body Battery fills the well, Always On that limits burn-in, press and hold a reading for details">

A custom Connect IQ watch face for round AMOLED Garmin watches. A dark round well holds the time, readouts and Body Battery pool. Colors come from the active theme.

The project is developed with Claude Code. Garmin, Forerunner and Connect IQ are trademarks of Garmin Ltd. or its subsidiaries; Wellface is not affiliated with Garmin.

## What it shows

- A large 24-hour clock with seconds during per-second updates, above the Body Battery pool.
- The weekday in the watch's language and the date as `dd/mm`.
- Goal arcs for today's steps and this week's intensity minutes, using the goals from the watch.
- Heart rate and stress in two bubbles, and the watch battery percentage at the top.
- Six themes (Mint, Volt, Aqua, Glacier, Lavender and Platinum), with warning colors for high stress, low Body Battery and low battery.
- Always On shows a dimmed clock and date and shifts them one pixel per minute to limit burn-in.
- A long press on a metric opens the corresponding Garmin page.

The [Wellface 2 design](design/wellface-2/) defines the face. [Design decisions](docs/decisions.md) and the [glossary](GLOSSARY.md) describe the design and its vocabulary.

## Screenshots

Design renders of the Forerunner 265 face with made-up readings, the same images prepared for the Connect IQ Store listing.

<p>
<img src="docs/images/store/screen-2-anatomy.png" alt="Every reading at a glance: the face with labels for watch battery, date, steps, intensity minutes, time, heart rate, stress and Body Battery" width="400">
<img src="docs/images/store/screen-3-always-on.png" alt="Always On shows the time and date only: the awake face beside the dim Always On face" width="400">
</p>
<p>
<img src="docs/images/store/screen-4-press-and-hold.png" alt="Hold a reading to open its details: rings mark the five press-and-hold areas for steps, intensity minutes, heart rate, stress and Body Battery" width="400">
<img src="docs/images/store/screen-5-states.png" alt="Colors warn you, goals light up: a face with red warnings beside a face with both goals reached" width="400">
</p>

The six themes: Mint, Volt, Aqua, Glacier, Lavender and Platinum. Release builds use Mint; the others are a build setting (see below).

<img src="docs/images/wellface-themes.png" alt="The face in each of the six themes, side by side, each labelled with its name">

## Status and supported devices

Wellface is a community project with one maintainer. It is not on the Connect IQ Store; you install it by sideloading a `.prg` file over USB. It has no settings page in the phone app: the theme and metric assignments are set in code (`FaceConfigs.defaultConfig` in `source/FaceConfig.mc`). The released files use Mint; `WELLFACE_THEME=<theme> scripts/build-release.sh` builds another theme (see [`docs/build.md`](docs/build.md#app-path-verification)).

| Device | Screen | Support | Notes |
| --- | --- | --- | --- |
| Garmin Forerunner 265 | 416×416 AMOLED | Maintained | The only device the maintainer owns and tests on |
| Garmin Forerunner 265S | 360×360 AMOLED | Experimental, simulator only | A sample port, derived from the 416×416 design by scaling rules. Built and checked in the simulator; nobody has run it on a watch, so there is no guarantee |

The Forerunner 265S shows that a port only adds files. There are no community devices yet. How a device gets added is in [`CONTRIBUTING.md`](CONTRIBUTING.md#device-support). A port must not change a single pixel on the Forerunner 265.

## Install on a watch

Download `wellface-<device>.prg` from the latest [release](https://github.com/fugo101/wellface/releases) and copy it into `GARMIN/Apps` on the watch over USB; the release notes have the steps, including how to remove the face. `wellface-fr265s.prg` is experimental and has run in the simulator only; if you own a Forerunner 265S and try it, tell us what you see in an issue. Building it yourself needs your own developer key, as described below.

## Build, test and sideload

You need:

- a JDK (the SDK needs 11 or later);
- the Connect IQ SDK and the device files of every device in `manifest.xml` (the Forerunner 265 and 265S), all from the [Connect IQ SDK Manager](https://developer.garmin.com/connect-iq/sdk/) (needs a free Garmin account);
- a developer key you generate yourself (RSA 4096, DER), kept outside the repo and pointed to by `CIQ_DEV_KEY`. Never commit it.

The Garmin SDK, device files and fonts are not in this repository and must not be added to it.

```sh
export CIQ_DEV_KEY="<path to your developer key>"
scripts/run-tests.sh      # unit tests, run in the simulator
scripts/run-sim.sh        # debug build, loaded into the simulator
scripts/sideload.sh       # release build, copied to a watch over USB
```

[`docs/build.md`](docs/build.md) has every script, the font and layout generators, simulator and Always On checks, profiling and the sideload steps. The scripts are developed and verified on macOS; other systems are untested.

## Documentation

| Where | What |
| --- | --- |
| [`docs/spec.md`](docs/spec.md) | What the face does and how the code is shaped |
| [`docs/decisions.md`](docs/decisions.md) | Agreed design decisions |
| [`docs/research/connect-iq-platform.md`](docs/research/connect-iq-platform.md) | Verified Connect IQ platform facts for the Forerunner 265 (and the 265S port), with sources |
| [`docs/design-sync.md`](docs/design-sync.md) | Where the built face differs from the design |
| [`CODING_STANDARDS.md`](CODING_STANDARDS.md) | The rules reviewers hold changes to |

## Contributing

Issues and pull requests are welcome; see [`CONTRIBUTING.md`](CONTRIBUTING.md). Everyone follows the [Code of Conduct](CODE_OF_CONDUCT.md). Report vulnerabilities privately as described in [`SECURITY.md`](SECURITY.md). For questions, see [`SUPPORT.md`](SUPPORT.md).

## License

Apache-2.0. See [`LICENSE`](LICENSE) and [`NOTICE`](NOTICE). The bitmap fonts are under the SIL Open Font License 1.1.
