# CI and distribution findings for Wellface

This document collects what was checked about running Connect IQ builds in GitHub Actions, what the Connect IQ developer agreement allows, how a watch face can support more than one device, and how to distribute builds outside and through the Connect IQ Store. It was verified on 2026-11-26; the Store section on 2026-12-18. Read it with `docs/research/connect-iq-platform.md` (platform facts) and `.github/workflows/` (the result).

**Sources and status**

- Web sources are cited by URL. Forum posts and third-party repositories are community reports, not Garmin statements.
- **CONFIRMED** means the fact was read in a primary source (Garmin's pages, a project's source code, a tool's own `--help` output, or a file that was downloaded and hashed).
- **INFERRED** means the fact is reasoning, a reading of a license text, or a community report. None of this is legal advice.
- Questions that could not be answered are listed under [Open questions](#open-questions).

---

## What CI can check

Every option below, even a compile-only build, needs the device files for the target device. They come only from Garmin's SDK Manager API, which needs a Garmin login, or from a third party that republished them.

| Fact | Status | Source |
|---|---|---|
| The SDK for Linux is a plain zip that downloads without a login. The pinned one is `connectiq-sdk-lin-9.3.1-2026-12-07-7ab200325.zip` (215,565,117 bytes, SHA-256 `3547bb543c276a1bdf9a5c28638ebec83cb473cd92174994c2e08297882488f4`, computed from a fresh download; 9.3.0 before 2026-12-11). It unpacks with `bin/` (containing `monkeyc`, `monkeydo` and `connectiq`) and `doc/` at its root. | CONFIRMED | https://developer.garmin.com/downloads/connect-iq/sdks/connectiq-sdk-lin-9.3.1-2026-12-07-7ab200325.zip |
| Garmin keeps an index of all SDK releases, with the file names per platform, at a fixed URL. | CONFIRMED | https://developer.garmin.com/downloads/connect-iq/sdks/sdks.json |
| The "Accept & Download" links on the SDK page fetch the **SDK Manager** (a GUI), not the SDK zip. | CONFIRMED | https://developer.garmin.com/connect-iq/sdk/ |
| `lindell/connect-iq-sdk-manager-cli` (Apache-2.0, unofficial) downloads SDKs, devices and fonts through Garmin's SDK Manager API. Its last release is v0.8.4 (2026-02-22); the Linux x86-64 archive has SHA-256 `5d57b8f9cfcd02d3b3f48e19d6daca0480e4c6f627926f15d8617ef8a6f57e0b` (from the release's `checksums.txt`, and the same when computed from the download). | CONFIRMED | https://github.com/lindell/connect-iq-sdk-manager-cli/releases/tag/v0.8.4 |
| The CLI's commands (v0.8.4 `--help`): `agreement view`, `agreement accept`, `login`, `device download`, `device list`, `sdk download`, `sdk set`, `sdk current-path`. `device download` takes `--manifest <manifest.xml>`, `--device <id>` or `--download-all`, and `--include-fonts`. | CONFIRMED | `connect-iq-sdk-manager <command> --help`; https://github.com/lindell/connect-iq-sdk-manager-cli |
| `agreement accept` takes `--agreement-hash` (`-H`), the hash of a previously read agreement. The CLI's README calls the flag `--acceptance-hash`, which is wrong for v0.8.4. The value is an MD5. | CONFIRMED | https://raw.githubusercontent.com/lindell/connect-iq-sdk-manager-cli/v0.8.4/cmd/cmd-agreement-accept.go ; `agreement accept --help` |
| `agreement view` needs no login. It prints the agreement's URL and its current hash (2026-11-26: `CC737BBBA104D7740D5BBCF27D0F6382`). The hash changes when Garmin changes the agreement. | CONFIRMED | `connect-iq-sdk-manager agreement view`; https://raw.githubusercontent.com/lindell/connect-iq-sdk-manager-cli/v0.8.4/cmd/cmd-agreement-view.go (`SkipLoginRequired: true`) |
| `login` reads `GARMIN_USERNAME` and `GARMIN_PASSWORD` from the environment (or `--username` / `--password`). With no credentials it starts the Garmin SSO OAuth flow in a browser. | CONFIRMED | `connect-iq-sdk-manager login --help` |
| On Linux the CLI keeps its files under `~/.Garmin/ConnectIQ/`: `Sdks/`, `Fonts/`, `Devices/`, `current-sdk.cfg`, `sdkmanager-config.ini`, and the login token as `token.json`. This is also where `monkeyc` looks for devices on Linux, and where `scripts/common.sh` looks for `current-sdk.cfg`. | CONFIRMED (CLI) / INFERRED (monkeyc) | https://raw.githubusercontent.com/lindell/connect-iq-sdk-manager-cli/v0.8.4/internal/connectiq/fs.go ; https://raw.githubusercontent.com/lindell/connect-iq-sdk-manager-cli/v0.8.4/internal/storage/storage.go |
| Which CLI commands need a login is not documented ("some parts of the manager"). Downloading devices is assumed to need one. | INFERRED | https://github.com/lindell/connect-iq-sdk-manager-cli |
| (SDK 9.3.0; SDK 9.3.1 needs 24.04 instead, see the pilot row below) `ubuntu:22.04` is the distribution that works. On Ubuntu 24.04 the simulator fails with `libwebkit2gtk-4.0.so.37: cannot open shared object file`; Garmin's bug report has been "Acknowledged" since 2024-05-06 with no fix version. A compile-only build does not start the simulator, and a forum reply says that for builds alone a headless machine should be fine. | CONFIRMED (bug report) / INFERRED (compile-only) | https://forums.garmin.com/developer/connect-iq/i/bug-reports/ubuntu-24-04-support ; https://forums.garmin.com/developer/connect-iq/f/discussion/400071/help-with-github-actions-for-building-and-testing-garmin-applications |
| GitHub deprecated the hosted `ubuntu-22.04` runner image on 2026-09-17 and retires it on 2027-04-17. A job that needs 22.04 therefore runs an `ubuntu:22.04` container on `ubuntu-latest`. | CONFIRMED | https://github.com/actions/runner-images/issues/14254 |
| A container pinned by tag and digest is what an existing project uses for its Connect IQ CI (`ubuntu:22.04`, SDK 9.3.0, device files downloaded each run, credentials from a dedicated account, token deleted on exit). | CONFIRMED | https://github.com/stefiix92/coachd/pull/31 ; https://raw.githubusercontent.com/stefiix92/coachd/main/watch/ci-setup.sh |
| `monkeydo -t` (run unit tests in the simulator) exits 1 even when every test passes, so pass/fail must come from the output. `--unit-test --release` is rejected: "Unable to build unit tests in release mode." | CONFIRMED | https://raw.githubusercontent.com/matco/connectiq-tester/master/tester.sh ; https://github.com/openhab/openhab-garmin/pull/401 |
| `matco/connectiq-tester` (a Docker image with the SDK, device files and a simulator under Xvfb) runs compile and unit tests without any secrets. It republishes Garmin's device files in a public image; its README itself calls them "the property of Garmin". | CONFIRMED | https://github.com/matco/connectiq-tester |
| Before the pilot, public examples of the simulator under Xvfb covered fenix 7, fr55, fr245, fenix 6 Pro and Venu 2, and none covered the Forerunner 265 (the pilot did: see below). | CONFIRMED (that none was found) | the repositories above |
| Pilot of option 2 (2026-12-02, issue #2): the simulator of SDK 9.3.0 runs under Xvfb in `ubuntu:22.04` (linux/amd64, also under Rosetta on a Mac), for `fr265` and `fr265s`. Packages beyond the compile job: `libwebkit2gtk-4.0-37 libusb-1.0-0 libsm6 xvfb`, plus `procps` for `pkill`. The list follows the two projects above. **SDK 9.3.1 (2026-12-11):** its simulator links `libwebkit2gtk-4.1.so.0` (with 4.0-37 installed it exits at start: `error while loading shared libraries: libwebkit2gtk-4.1.so.0`) and needs glibc 2.38 (with `libwebkit2gtk-4.1-0` installed on 22.04 it exits with `version GLIBC_2.38 not found`), so the job runs in `ubuntu:24.04` and installs `libwebkit2gtk-4.1-0`. | CONFIRMED (run) | the pilot; https://github.com/stefiix92/coachd ; https://github.com/matco/connectiq-tester |
| No Garmin fonts are needed to run the unit tests: both devices passed with an empty `~/.Garmin/ConnectIQ/Fonts`, because the tests never draw with device fonts. | CONFIRMED (run) | the pilot |
| On Linux, `$CIQ_SDK/bin/connectiq` runs `bin/simulator` in the foreground (it blocks), and a second one exits 255 while a simulator runs. So `scripts/run-tests.sh` starts `bin/simulator` itself in the background. The simulator is ready when TCP 127.0.0.1:1234 listens (about 0.6 s under Rosetta). | CONFIRMED (run) | the pilot |
| The simulator needs an X display. With none, or with a stale `/tmp/.X11-unix` socket, it segfaults silently (exit 139). The single-instance lock is `$HOME/Sim-<user>` (for example `Sim-root` in a container), holding the simulator's pid and left behind when the simulator is killed. A lock whose pid is dead is simply overwritten; a lock whose pid is alive (a zombie simulator, or a reused pid) makes a new simulator exit 0 at once without listening, so `scripts/run-tests.sh` deletes the lock before it starts a simulator when none runs. SIGTERM leaves the simulator a zombie, which keeps the lock alive and fools `pgrep`; use `kill -KILL`, and run the container with `--init` so an init process reaps orphans. | CONFIRMED (run) | the pilot |
| Linux `monkeydo -t` output ends with `Ran N tests`, a blank line, then `PASSED (passed=N, failed=0, errors=0)` or, for example, `FAILED (passed=267, failed=0, errors=1)`; nothing follows. The `RESULTS` block lists every test with its status (`PASS` or `ERROR`), and a failed `Test.assert*` counts as an error, not a failure. `scripts/run-tests.sh`'s parser (`^RESULTS`, `^PASSED`, `^FAILED`, `Ran N` with N > 0) needed no change. | CONFIRMED (run) | the pilot; PR #19 CI runs |
| A hung simulator is not ended by killing `monkeydo` alone: it is a bash wrapper, and its `java` child keeps the output pipe open. With a stopped (SIGSTOP) simulator the old perl `alarm` + `exec` limit hung until an outer 240 s limit; GNU `timeout -k` (a process-group kill) ended it in 40 s with exit 2. `with_timeout` in `scripts/run-tests.sh` now forks, puts the command in its own process group and kills the group at the limit (exit 124); on INT, TERM or HUP it kills the group and dies of the same signal, so Ctrl-C stops the run; after a normal end it kills what is left of the group, since anything still holding the pipe would hang the script. After a timeout the script also kills the hung simulator, so the next device starts a new one. | CONFIRMED (run) | the pilot; the final function checked in the container and on macOS (PR #19) |
| CI run of PR #19 (`ubuntu-latest` runner, `ubuntu:22.04` container): the job `Monkey C build and unit tests` passed in 2 min 24 s. Unit-test step 70 s (`fr265`: Ran 268 tests, PASSED, about 37 s; `fr265s`: Ran 149 tests, PASSED, about 32 s). Also: apt install 23 s, SDK download 4 s, device files 5 s, release build 12 s, test build 15 s. | CONFIRMED (CI run) | https://github.com/fugo101/wellface/pull/19 |
| A deliberately broken test (`SecondsTest.secondsAreAlwaysTwoDigits`, `"07"` changed to `"08"`) made the job fail with exit 1: `FAILED (passed=267, failed=0, errors=1)` for `fr265` and `FAILED (passed=148, failed=0, errors=1)` for `fr265s`, with no retry. The change was reverted. The step retries once only on exit 2 (could not run), never on 1, after `pkill -KILL -x simulator` and `rm -f "$HOME/Sim-$(id -un)"`. | CONFIRMED (CI run) | https://github.com/fugo101/wellface/pull/19 |
| GitHub-hosted standard runners are free in public repositories. | CONFIRMED | https://docs.github.com/en/billing/concepts/product-billing/github-actions |

### Options, ranked

| Rank | Option | What it checks | Needs | Risk |
|---|---|---|---|---|
| 1 | Compile-only job, device files fetched fresh each run | Type errors, unresolved symbols and per-device resource errors, for every device in `manifest.xml`, with warnings as errors. No test results. | A dedicated Garmin account without 2FA (secrets), a throwaway key made in the job | The CLI is unofficial and can break when Garmin changes its login. The job must skip cleanly without the secrets, and fork pull requests never get them |
| 2 | Full test job: compile plus `(:test)` run in the simulator under Xvfb | Everything above plus the unit tests | The same, plus a packages list for the simulator | Simulator hangs need a timeout and a retry. The Forerunner 265 under Xvfb works (pilot, 2026-12-02) |
| 3 | A third-party image such as `matco/connectiq-tester` | Compile and tests | No secrets | Republishes Garmin's files (see Licensing), one maintainer, no confirmation that the image has `fr265` |
| 4 | A macOS hosted runner with the native simulator | Compile and tests | The same secrets | No public working example; GUI behaviour on hosted runners is not verified |

Decision: options 1 and 2 run in `.github/workflows/build.yml` (job `Monkey C build and unit tests`; option 2 since issue #2, 2026-12-02). The job is not required and fork PRs get no run, so `scripts/run-tests.sh` on a developer's machine is still required before a PR.

---

## Licensing

Source: the Connect IQ developer agreement, updated 2024-08-06, https://developer.garmin.com/downloads/connect-iq/sdks/agreement.html (quotes read on 2026-11-26).

| Clause | Text | Status |
|---|---|---|
| I.a | The license is "for the sole purpose of developing and testing Applications". | CONFIRMED |
| I.b | You may not "upload to or host on any website or server, sell, redistribute, or sublicense the Program Materials", nor "copy (except as expressly permitted ...)". | CONFIRMED |
| IX.p | Program Materials are "any materials made available to you by Garmin or a Garmin affiliate in connection with the Garmin Developer Program". That reads as covering device files and Garmin's fonts as well as the SDK. | CONFIRMED (text) / INFERRED (scope) |
| IV.d, IX.f | The SDK and Program Materials are Confidential Information, not to be disclosed to third parties. | CONFIRMED |
| II.a | Garmin is the developer's agent for the Connect IQ Store. The agreement says nothing about sideloading, open source or distribution outside the Store. | CONFIRMED |

What this means for the project (a reading, not legal advice; INFERRED):

| Action | Assessment |
|---|---|
| Commit the SDK, device files or Garmin fonts to the public repository | Not permitted (I.b, IV.d). The repository never contains them |
| Publish a public Docker image or artifact that contains them | Not permitted. Third-party images that do are not used |
| Download them from Garmin in each CI run | Fits the "developing and testing" grant. This is what `build.yml` does |
| `actions/cache` of `Devices/` or `Fonts/` | A grey zone ("host on any ... server"): the cache is private but sits on GitHub's servers. The job does not cache, at the cost of one login per run |
| Publish the project's own source | Not restricted. The project's code is not Program Materials |
| A throwaway signing key made in CI | Nothing in the agreement forbids it |
| Bitmap fonts generated from Saira (SIL OFL 1.1), kept in `resources-round-<W>x<H>/fonts/` | Not Garmin material. The license is in `licenses/OFL-Saira.txt` |

---

## Multi-device support

| Fact | Status | Source |
|---|---|---|
| Supported devices are the `<iq:product>` entries of `manifest.xml`. A device's `.prg` is built with `monkeyc -d <device>`. | CONFIRMED | https://raw.githubusercontent.com/ludw/Segment34/main/manifest.xml |
| The SDK's `bin/default.jungle` (marked "FOR REFERENCE ONLY"; read in the macOS SDK 9.3.0, not checked in the Linux zip) sets `base.resourcePath = resources`, defines family qualifiers such as `round-360x360` that append `resources-round-360x360`, and per-device entries that append `resources-<device>`, for example `fr265s.resourcePath = $(fr265s.resourcePath);resources-fr265s`. | CONFIRMED | `bin/default.jungle` of the macOS SDK 9.3.0 |
| Device files: `fr265` is `deviceFamily` `round-416x416`, AMOLED. `fr265s` is `round-360x360`, AMOLED. | CONFIRMED | `Devices/fr265/compiler.json`, `Devices/fr265s/compiler.json` |
| A jungle can override per device or per family, and the override appends to the inherited list. Crystal Face does this (`fr245.resourcePath = $(fr245.resourcePath);resources-no_floors`, `base.excludeAnnotations = ...`). | CONFIRMED | https://raw.githubusercontent.com/warmsound/crystal-face/master/monkey.jungle |
| `excludeAnnotations` removes annotated code per device. It does not select resource folders. | INFERRED | https://forums.garmin.com/developer/connect-iq/f/discussion/247716/using-excludeannotations-in-monkey-jungle-for-onlayout-dc |
| Neither Crystal Face nor Segment34 has a contributing guide or a documented way for owners of other watches to add their own device. | CONFIRMED | https://api.github.com/repos/warmsound/crystal-face/contents ; https://api.github.com/repos/ludw/Segment34/contents |

Implemented (Q54, not a platform fact): the manifest lists `fr265` and the experimental `fr265s`. Size-dependent values (the layout, fonts and the 416-only tests) live in per-size folders (`source-round-<W>x<H>/`, `resources-round-<W>x<H>/`), generated from the 416×416 master, so a new size is purely additive; CI compiles every manifest device. A device that nobody has confirmed on a real watch stays experimental. The project's rules for ports are in `CONTRIBUTING.md`.

---

## Distribution through GitHub Releases

| Fact | Status | Source |
|---|---|---|
| The developer agreement neither allows nor forbids distributing a compiled app outside the Store. A Garmin wiki page says developers "may still continue to build and distribute these apps as you wish outside of the Connect IQ app store", in the context of medical-app exceptions. | CONFIRMED (text) / INFERRED (reach) | https://forums.garmin.com/developer/connect-iq/w/wiki/10/app-approval-exceptions |
| Segment34 commits a pre-built `.prg` per device under `build/<device>/` and tells users to copy it to `GARMIN/Apps`. It has no GitHub Releases. No public Connect IQ face using Releases assets was found. | CONFIRMED | https://raw.githubusercontent.com/ludw/Segment34/main/README.md ; https://api.github.com/repos/ludw/Segment34/contents/build |
| A `.prg` is built for one device, so a release carries one asset per supported device (`wellface-<device>.prg`). | CONFIRMED | `monkeyc -d` |
| The maintainer builds the release files locally at the release tag with `scripts/release.sh` and the developer key in `CIQ_DEV_KEY`. | decision | Q50, Q78 |
| Two builds of the same source with the same SDK and key gave the same PRG (same SHA-256), so a release's checksums can be reproduced on the same machine. | CONFIRMED (one device, one machine) | `scripts/release.sh`, run twice |
| On newer watches, forum reports say sideloaded PRGs move into hidden storage, the phone app cannot uninstall them, and a name mismatch between `.set` and `.prg` causes problems. Release notes therefore carry install and uninstall steps. | INFERRED | https://forums.garmin.com/developer/connect-iq/f/discussion/367718/sideload-prg-file-no-longer-working |

### Release automation (release-please)

| Fact | Status | Source |
|---|---|---|
| When a workflow uses `GITHUB_TOKEN` to create or update a PR, `pull_request` runs for `opened`, `synchronize` and `reopened` wait for manual approval from someone with write access. A GitHub App installation token or PAT starts these checks automatically. Other `GITHUB_TOKEN` events create no runs, apart from `workflow_dispatch` and `repository_dispatch`. | CONFIRMED (read 2026-12-19) | https://github.com/googleapis/release-please-action#github-credentials ; https://docs.github.com/en/actions/using-workflows/triggering-a-workflow#triggering-a-workflow-from-a-workflow |
| GitHub waits until a draft release is published to create its tag. `force-tag-creation` makes release-please create the tag when it creates the draft. | CONFIRMED | https://github.com/googleapis/release-please/blob/main/docs/manifest-releaser.md |
| `exclude-paths` drops a commit when all its changed files match the listed directory prefixes (`<path>/`). | CONFIRMED | https://github.com/googleapis/release-please/blob/main/src/util/commit-exclude.ts |
| Garmin's "Submit an App" page describes manual upload through the developer dashboard and lists no upload API. | CONFIRMED (read 2026-12-19) | https://developer.garmin.com/connect-iq/submit-an-app |
| No maintained community uploader was found. A developer reported that Cloudflare blocked a dashboard-login script. | INFERRED (absence and community report) | https://forums.garmin.com/developer/connect-iq/f/discussion/304553/ |

---

## Distribution through the Connect IQ Store

Checked on 2026-12-18 for the Store beta (issue #64, Q76). Many forum dates are relative ("over 3 years ago"); the year given is an estimate unless the post carries a date.

### Store betas

| Fact | Status | Source |
|---|---|---|
| A beta app lets a developer "test app settings and Garmin Connect integration in production without releasing the app". It needs an alternate app id (a new UUID) in the manifest and has a store identifier separate from the final app. It shows up in the developer's uploaded apps, can be downloaded to the developer's device, and can be updated as often as needed. Its URLs are not visible outside the developer's account. | CONFIRMED | https://developer.garmin.com/connect-iq/core-topics/beta-apps/ |
| The beta is uploaded like any app (export an `.iq`, upload it) with the "Beta App" box ticked. To release, switch the manifest back to the production id and upload without the box. A beta is never converted into a public listing. | CONFIRMED (Garmin page) / INFERRED (no conversion: a Garmin staff forum reply) | https://developer.garmin.com/connect-iq/core-topics/beta-apps/ ; https://forums.garmin.com/developer/connect-iq/f/discussion/331745/question-can-t-find-a-good-visual-studio-code-guide-on-publishing-a-beta-to-iq-store-pictures-included |
| Only the uploading account can install a beta. There is no tester list or invite. Garmin staff called the beta "Phase 1" around 2016; the request "Invite others to app beta testing" (2022-11-02) is only Acknowledged, and a September 2026 reply still says only the uploader can install. | CONFIRMED (Garmin page: beta URLs not visible outside the account) / INFERRED (no tester list: staff replies, bug report) | https://forums.garmin.com/developer/connect-iq/f/discussion/3643/beta-testing-uploaded-app/55857 ; https://forums.garmin.com/developer/connect-iq/i/bug-reports/invite-others-to-app-beta-testing |
| Betas skip Garmin's approval, but the binaries are still scanned, so a beta can take a few hours to appear. A beta stays "pending" for good. | INFERRED (Garmin staff forum reply, about 2021) | https://forums.garmin.com/developer/connect-iq/f/discussion/289800/how-long-do-i-have-to-wait-for-a-beta-app-to-appear-in-connect-iq-store |
| Between late March and early April 2025 several developers reported apps uploaded as betas becoming public and being installed by strangers, while the dashboard still showed them as betas. Garmin staff saw it on one of their own betas, found no cause and said "beta" in the name does not stop approval. | INFERRED (community reports; a Garmin staff reply in the thread) | https://forums.garmin.com/developer/connect-iq/f/connect-iq-web-store/407617/my-beta-purpose-only-app-became-public-all-of-a-sudden |
| Since 2025-11-20 the Connect IQ Store phone app is the only place to install or manage apps; the developer dashboard moved to `apps-developer.garmin.com`. | CONFIRMED | https://forums.garmin.com/developer/connect-iq/b/news-announcements/posts/changes-to-the-connect-iq-store |
| Installing a beta has been hard since then: beta links on `apps-developer.garmin.com` do not open in the Connect IQ app (bug CIQQA-3722, 2025-12-11, Acknowledged). The reported workaround is `https://apps.garmin.com/en-US/apps/<app id from the dashboard URL>`, opened on the phone while signed in with the uploading account; results are mixed and worse on iOS. A December 2026 reply says the dashboard's download button works again. | INFERRED (community reports) | https://forums.garmin.com/developer/connect-iq/i/bug-reports/installing-beta-apps-is-almost-impossible-now ; https://forums.garmin.com/developer/connect-iq/f/connect-iq-web-store/427577/how-does-one-install-a-beta-app |
| Settings of a Store-installed app are edited in the Connect IQ Store app, Garmin Connect or Garmin Express. A sideloaded app is not linked to the Store, so its settings cannot be edited from the phone. | CONFIRMED (Garmin page) / INFERRED (sideloads: community) | https://developer.garmin.com/connect-iq/core-topics/properties-and-app-settings/ ; https://forums.garmin.com/developer/connect-iq/w/wiki/4/new-developer-faq |
| An app awaiting review does not appear in the Store; its developer can preview and download it, and once approved it is public. App trials are "not supported for watch faces". | CONFIRMED | https://developer.garmin.com/connect-iq/submit-an-app/ ; https://developer.garmin.com/connect-iq/articles/core-topics/Trial_Apps.html |
| No unlisted or private listing option was found in Garmin's docs, so a beta is the only private channel. | INFERRED (absence) | n/a |
| First upload, 2026-12-19 (`1.1.0-beta.1`, FR265 only): the dashboard lists it as BETA, status Pending, with "Only you will be able to download and test the app". The upload form has the Beta checkbox on Step 1 and limits the version to 20 characters. Once the scan was done, the beta's Download button opened Garmin Express, which installed the face on the FR265 over USB. The beta's Store page returned 404 to a visitor not signed in. | CONFIRMED (run) | the developer dashboard |
| The listing shows ComplicationSubscriber as "Communication & Data Transmission: Read and display data from other apps" and UserProfile as "User Profile: Your Garmin Connect™ fitness profile". Watch-face categories are Analog, Animal, Around the world, Cartoon, Digital, Family, Fantasy, Fun, Geek, Marine, Nature, Retro, Simple, Stylish and Utility, with no subcategory. | CONFIRMED (run) | the developer dashboard |

### Packaging, key and listing

| Fact | Status | Source |
|---|---|---|
| The Store takes an `.iq` file that holds a binary for every product in the manifest. `monkeyc -e` (`--package-app`) builds one; the beta script builds it without `-d`. | CONFIRMED (`--help`) / INFERRED (no `-d`: a run) | https://developer.garmin.com/connect-iq/submit-an-app/ ; `monkeyc --help` (SDK 9.3.1) |
| Every upload to a Store item must be signed with the key of its first upload: "Your upload will be rejected if the developer key has changed since your last upload." Garmin keeps no copy; a lost key means new listings. | CONFIRMED | https://developer.garmin.com/connect-iq/articles/core-topics/Security.html ; https://forums.garmin.com/developer/connect-iq/f/connect-iq-web-store/402228/developer-key-lost |
| Store-approved apps run at the Trusted level, developer-signed apps that are not on the Store at the Developer level. | CONFIRMED | https://developer.garmin.com/connect-iq/articles/core-topics/Security.html |
| The watch tells apps apart by the manifest UUID, so a sideload and a Store install with the same UUID collide; with different UUIDs both are installed side by side. What a collision does to the code, data and Store link is not documented. | INFERRED (community) | https://forums.garmin.com/developer/connect-iq/f/discussion/6169/sideload-devel-apps-widgets-along-store-installed-release-version |
| A public upload that reused its beta's project got "The app ID contained in the manifest file differs from the ID originally registered for this application" (mid-2026); replies say the production id must differ from the beta id. | INFERRED (community, unresolved) | https://forums.garmin.com/developer/connect-iq/f/connect-iq-web-store/437376/uuid-not-accepted |
| The Store's version field is free text, refused only when the same string was uploaded before, and not checked against the `.iq`. | INFERRED (community) | https://forums.garmin.com/developer/connect-iq/f/connect-iq-web-store/445730/store-upload-the-app-version-is-free-text-unchecked-against-the-iq-that-already-carries-it |
| Public apps are reviewed, normally "within 72 hours"; rejections are emailed to the app's contact address. Forum reports show waits of 10 days or more. | CONFIRMED (Garmin page) / INFERRED (waits) | https://developer.garmin.com/connect-iq/articles/core-topics/Publishing_to_the_Store.html ; https://forums.garmin.com/developer/connect-iq/f/connect-iq-web-store/428068/app-approval-process-taking-longer-than-usual-10-days |
| The App Review Guidelines (2021-10-13) require an accurate listing that names the supported devices, no claim of affiliation with Garmin, and a privacy policy if the app processes personal data. | CONFIRMED | https://developer.garmin.com/connect-iq/articles/app-review-guidelines/Overview.html |
| Store art: a 500×500 sRGB icon with about 10 px padding on a solid background that is neither black nor transparent (a watch face may use a face preview), and a 1440×720 hero image. Screenshot sizes are not documented. | CONFIRMED | https://developer.garmin.com/brand-guidelines/connect-iq/ |
| A free app needs no merchant account or trader verification; both apply only to paid apps. | CONFIRMED | https://forums.garmin.com/developer/connect-iq/b/news-announcements/posts/trader-verification |

### What this means for Wellface

- The Store beta is a smoke test: the `.iq` package, the key, the Store-delivered build on the FR265 and the phone install path. It is not a way to share builds; GitHub Releases remain the way to share them (Q50, Q76).
- `scripts/package-store.sh --beta` builds the beta with its own UUID, the FR265 only and the name "Wellface Beta", without touching `manifest.xml`, so the sideloaded "Wellface" and the beta should sit side by side on the watch (community-reported; not tried on the first install, where the sideloaded face was removed first).
- For a public listing later: a production UUID (not the beta's), a non-black 500×500 icon and a 1440×720 hero in PNG (done in #66: `docs/images/store/`, made by `scripts/export-store-art.sh`), listing text that matches the face (Mint only while there is no theme choice), and the FR265S left out until it is confirmed on a watch.

### Store open questions

1. Does the beta also install through the Connect IQ app on iOS, by the rewritten link? **Answered in part (2026-12-19):** the dashboard's Download button installs it through Garmin Express over USB; the phone route was not tried.
2. Does a Store-delivered build behave any differently on the FR265 from the sideloaded one (Trusted level)?
3. Can the experimental FR265S be left out at upload time, or only by leaving it out of the packaged manifest (what the beta script does)?
4. Is the reported rule that Store-installed apps stop after about 39 days without a Garmin Connect sync real, and does it apply to watch faces? https://forums.garmin.com/developer/connect-iq/f/discussion/438556/fyi-ciq-apps-installed-in-2026-will-stop-working-if-unit-is-not-connected-to-gc-39days (community, unconfirmed)
5. Are the Always On rules checked at review or only on the watch? Keep the Q67 heat-map evidence ready either way.

---

## Open questions

1. Does `login` work against Garmin SSO today with a dedicated account, and is it needed for `device download`? **Answered in part (2026-11-27, the first `build.yml` run with the secrets, and every run since):** `login` works with the dedicated account, and `device download --manifest manifest.xml` then succeeds. Whether `device download` works without `login` was not tried.
2. Where does the CLI's `device download` put the files when `HOME` is `/github/home` (a container job), and does `monkeyc` find them there? **Answered (2026-11-27, the first `build.yml` run with the secrets):** under `$HOME/.Garmin`, and with the workflow's link from `/root/.Garmin` to it, `monkeyc` (and, since issue #2, the simulator) finds them; every build since has passed.
3. Does `monkeyc` from the Linux SDK 9.3.0 run on plain `openjdk-17-jre-headless` in `ubuntu:22.04` with no other libraries? **Answered (2026-12-02, PR #19 CI run):** yes. The compile job runs on `openjdk-17-jre-headless` in the `ubuntu:22.04` container; the packages added for the simulator (`libwebkit2gtk-4.0-37 libusb-1.0-0 libsm6 xvfb procps`) are for the tests only.
4. Does `fr265` (416x416 AMOLED) run the simulator under Xvfb on Linux with SDK 9.3.0? **Answered (2026-12-02, issue #2):** yes, and `fr265s` too: both ran all their unit tests and passed, locally and in CI (see "What CI can check").
5. Is `actions/cache` of device files acceptable under clause I.b? The agreement does not say. Avoid it, or ask Garmin developer support.
6. If a face signed with a different key replaces one signed with the real key on a watch, are its settings and Storage kept? Not researched. It decides whether releases must always be signed with the same key.
7. The exact pass/fail output of `monkeydo -t` on Linux with SDK 9.3.0. **Answered (2026-12-02, issue #2):** it ends with `Ran N tests`, a blank line and `PASSED (...)` or `FAILED (...)`; the macOS parser needed no change (see "What CI can check").
8. When does the `ubuntu:22.04` container stop being practical? **Answered (2026-12-11):** with SDK 9.3.1. Its simulator needs glibc 2.38 (`version GLIBC_2.38 not found` on 22.04's 2.35) and WebKitGTK 4.1, so the job moved to an `ubuntu:24.04` container (Q49). The original question: Standard support for Ubuntu 22.04 is reported to end in 2027-05 (secondary source), and Garmin's webkit 4.1 bug is still open (https://forums.garmin.com/developer/connect-iq/i/bug-reports/upgrade-sdk-deps-so-modern-linux-distros-work). Running the unit tests in CI (issue #2) changes nothing here: the simulator needs the same `ubuntu:22.04` container.
9. Does `agreement accept` with an old hash fail when Garmin changes the agreement? The job would then stop until the maintainer reads the new agreement and updates `AGREEMENT_HASH`.
