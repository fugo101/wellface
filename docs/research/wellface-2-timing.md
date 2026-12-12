# Wellface 2 risk spike: timing, Always On, pool and platform (W2-01)

This is the record of the Wellface 2 risk spike, ticket W2-01 (#24). The spike replays the Wellface 2 design (Q56–Q75) through the current buffer ladder before any render-path code lands. It measures the cost of each Timing kind against the current face, the Always On luminance (Q67), and the graphics pool on the FR265 and FR265S. It also checks `setClip` inside a buffer and names the data sources for the new fields. Everything was measured in the Connect IQ simulator, SDK 9.3.0, on 2026-12-11. Simulator times are not watch times.

The spike code lives on the throwaway branch `spike/wellface-2` and is never merged. This document, new rows in `docs/research/connect-iq-platform.md` and the Q74 and Q75 rows in `docs/decisions.md` are what the spike leaves on `main`.

## Result

| Acceptance item (#24) | Result |
|---|---|
| Baseline B0 recorded | **Met.** B0 is commit `5fd3b5a`, the face before Wellface 2. Every later PR rebuilds B0 and compares against it in the same simulator session |
| B0 measured with `scripts/timing-sim.sh`, 5 loads × 2, fr265 and fr265s, median and p90 | **Met, with one gap.** Three runs of 5 loads per device ([B0 baseline](#b0-baseline)). `update-frame` has only 3–4 readings per device. `scripts/timing-sim.sh` never hides and shows the view, so there is no `show` reading (the first frame after a show) |
| The prototype meets the Q74 rule for every kind | **Not met as designed; met for `normal` after the maintainer's levers.** As replayed, the per-second update passes on the FR265 and fails on the FR265S, and the minute-layer rebuild, the update at a new minute, AOD and the cost per wake fail on both devices. A per-role bench found the cost in anti-aliased lines drawn into the buffer. The maintainer chose to move the lit ticks to the static layer and to draw the icons as icon-font glyphs, and to accept the AOD cost of the 168 px time. With those changes `normal` meets the rule; `widest` still does not on the once-a-minute kinds. See [Failing kinds and decisions](#failing-kinds-and-decisions) |
| Simulator heat map at 08:08 (and the 24 h peak) under 6%, 6 themes × 2 sizes | **Met at 08:08**: 3.71–4.05% Luminance Usage in the simulator, 5.12–5.31% mean gamma luma over the screen disc. **24 h met** on the shipped face (W2-16 release builds, 2026-12-13): 24-hour peak Luminance Usage 2.71–3.46% in the simulator's 24-Hour Simulation, Burn-in State NO in every case. The spike itself could not run it, since it replays one fixed 08:08 frame. See [24-hour simulation](#24-hour-simulation-shipped-face) |
| Both full-screen buffers plus the Saira fonts allocate on fr265 and fr265s; pool bytes per font role recorded | **Allocation met**: both buffers and the four Saira fonts load on both devices, and "no room for the" never printed. **Pool bytes per font role not measured**: the fill probe reads only what is left, and View Memory → Graphics Pool cannot be read by script. The font page sizes are recorded instead |
| `setClip` inside a buffer clips the pool as in `bb-100.svg` | **Met** (checked by eye) |
| Weekly intensity-minutes value and goal API, and the five complication types, named with evidence | **Met** from the SDK docs and simulator probes. Device files carry no per-device complication list, so availability on the watch is still unchecked |
| Logged per-tier call totals equal `spec.json` `draw_calls` | **Met** for all five replayed frames |

## Method

### Baseline B0

B0 is commit `5fd3b5a`, the current face before Wellface 2. It was built as a timing build (`docs/build.md` › Timing build) for fr265 and fr265s and measured in the same simulator session as the spike. Every later Wellface 2 PR rebuilds B0 and measures it again in its own session (Q74). Numbers from different sessions are not compared.

### The replay prototype

The prototype draws the design, not the face's code:

- An exporter (`tools/spike/export_replay.py`, spike branch only) runs `design/wellface-2/generate.py` and turns each frame's draw operations, per tier (static, minute, second), into Monkey C arrays. It exports `normal`, `widest`, `warn-red` and `bb-100` at 416 and 360, and `aod-0808` in all six themes.
- The text uses the Saira bitmap fonts already on `main` (#44): Time 168/145, Body Battery 40/35, Text 24/21 and Small 19/16 (416/360 px), with the spec glyph sets.
- A prototype view replays the arrays through the current buffer ladder (Q44). A stale frame (a face start, a wake or a new minute) is drawn straight on the screen: the static tier from its buffer if it exists, otherwise painted, and then the minute tier. The next updates build the static buffer, then the minute layer (the static buffer copied in, then the minute tier). Each second the minute layer is copied and the second tier (the seconds and the heart-rate bubble) drawn over it. Always On draws straight on the screen, with no buffers.
- The view emits the usual Timing kinds and counts the draw calls of each tier.
- Probe builds (`SPIKE_PROBES=1`) also run the pool-fill probe and the API probes once at layout. Timing builds use `SPIKE_PROBES=0`, so no probe runs during a timed load.

What the replay leaves out:

- **FaceModel compute.** There is no snapshot, no sensor read, no change kinds and no `compute`/`update`. The spike's numbers are therefore **optimistic**: real code can only add to them. W2-14 (#37) measures again with real code against the same B0.
- **The `frame` reading.** The spike computes no frame, so B0's `update+frame` and `update-frame` cannot be split for it. The per-second update is compared as plain `update`.
- **First and static paints.** The spike draws less background detail than B0 and runs without FaceModel, so these timings include different work.
- **`BitmapTexture` fills (Q57) are deferred.** The design uses none, and the spike does not measure them. Q57 allows them only once a timing spike shows they fit the wake budget, so they need their own measurement before any frame uses one.

### Runs

- `scripts/timing-sim.sh`, 5 loads per run, on one Mac on AC power, SDK 9.3.0, 2026-12-11.
- Three builds per device: B0, spike `normal` and spike `widest` (the catalog's heaviest frame, 70 minute calls).
- Three runs per build and device. Runs 1 and 2 alternated B0, `normal` and `widest`. Run 3 is one confirming rerun of the whole triple per device. Medians below pool all three runs (15 loads).
- The simulator failed to start or lost a menu click on 8 runs (`Invalid index` menu errors, or LaunchServices error -600 right after the simulator quit). Those runs were repeated in full, so the FR265S B0 run 1 and the spike's FR265S run 2 ran later than the alternating order.

### The noise rule

The maintainer set the rule in #24 before any measurement (Q74):

- No median may be more than 10% slower than B0, for every Timing kind, over 5 loads × 2 in one simulator session. p90 is reported but not gated.
- The per-second update must stay within 10% by median.
- A kind with few readings fails only when it is outside both 10% and the B0-vs-B0 noise band of the same session, and a rerun confirms it.

How it is applied here:

- The **band** is the lowest to the highest B0 per-run median of the session.
- A few-readings kind fails when its pooled median is more than 10% slower, every spike run median is above the band's top, and run 3 alone is also more than 10% slower.
- `System.getTimer()` counts whole milliseconds, so a 1–2 ms difference on a 17–22 ms median is near the resolution.

These runs follow the ticket's plan (both devices, alternating builds). The maintainer's refined run plan (B0, then the branch, then B0 again; timing on the FR265 only unless a change touches what is specific to 360×360) is recorded in Q74 and applies to later PRs.

### The static split

The summary reports two kinds for the static layer. `staticScreen` times drawing to the screen, and `staticBuffer` times drawing into its buffer. B0 logs used one outer code. The summary uses the nested buffer marker to recover the destination.

## Timing results

All times are in milliseconds. "n" is the number of readings over 15 loads.

### B0 baseline

The kinds the ticket names, plus the static split:

| kind | fr265 med / p90 (n) | fr265s med / p90 (n) |
|---|---|---|
| update+frame | 22.0 / 60.0 (425) | 17.0 / 49.0 (431) |
| update-frame | 17.5 / 22.5 (4) | 11.0 / 19.0 (3) |
| update (both) | 22.0 / 60.0 (429) | 17.0 / 49.0 (434) |
| update+minute | 64.5 / 97.9 (38) | 49.0 / 71.6 (35) |
| first (after a face start) | 158.0 / 192.8 (15) | 119.0 / 165.8 (15) |
| wake (first after a wake) | 33.0 / 56.4 (15) | 27.0 / 40.6 (15) |
| aod | 8.0 / 13.8 (33) | 6.0 / 9.0 (35) |
| staticScreen | 131.0 / 163.0 (15) | 100.0 / 138.6 (15) |
| staticBuffer | 969.0 / 1211.0 (15) | 668.0 / 920.6 (15) |
| minute | 45.5 / 70.3 (38) | 37.0 / 47.6 (35) |
| perWake | 271.0 / 361.8 (15) | 226.0 / 280.2 (15) |

In the simulator the heart rate changes nearly every second, so nearly every B0 update recomputes a frame and `update-frame` has only a handful of readings.

### fr265

| kind | B0 med / p90 (n), band | normal med / p90 (n) | widest med / p90 (n) | change normal / widest | verdict (Q74) |
|---|---|---|---|---|---|
| update | 22.0 / 60.0 (429), band 21.0–23.0 | 23.0 / 105.4 (435) | 24.0 / 111.0 (451) | +4.5% / +9.1% | **Pass** both. Widest is marginal: runs 1 and 2 pooled gave +22.7% (27 vs 22), and the rerun did not confirm it (20 vs 21, −4.8%). Run medians: widest 27, 27, 20; B0 21.5, 23, 21 |
| update+minute | 64.5 / 97.9 (38), band 63.5–74.0 | 135.5 / 165.5 (36) | 171.0 / 220.5 (36) | +110.1% / +165.1% | **Fail** both: outside the band, the rerun confirms |
| wake | 33.0 / 56.4 (15), band 26.0–43.0 | 42.0 / 57.8 (15) | 56.0 / 80.6 (15) | +27.3% / +69.7% | **Within B0 noise.** Run medians normal 34, 35, 52 and widest 69, 40, 56 are not all above the band's top (43) |
| first | 158.0 / 192.8 (15) | 52.0 / 83.8 (15) | 56.0 / 73.2 (15) | −67.1% / −64.6% | Faster; not like-for-like |
| aod | 8.0 / 13.8 (33), band 6.0–9.0 | 13.0 / 19.5 (36) | 12.5 / 22.1 (34) | +62.5% / +56.2% | **Fail** both (about +5 ms): outside the band, the rerun confirms |
| staticScreen | 131.0 / 163.0 (15) | 24.0 / 38.6 (15) | 20.0 / 35.0 (15) | −81.7% / −84.7% | Faster; not like-for-like |
| staticBuffer | 969.0 / 1211.0 (15) | 81.0 / 103.0 (15) | 75.0 / 98.6 (15) | −91.6% / −92.3% | Faster with less background drawing |
| minute | 45.5 / 70.3 (38), band 45.0–48.0 | 112.5 / 136.5 (36) | 143.5 / 191.0 (36) | +147.3% / +215.4% | **Fail** both: outside the band, the rerun confirms |
| perWake | 271.0 / 361.8 (15), band 249.0–305.0 | 354.0 / 444.4 (15) | 379.0 / 769.6 (15) | +30.6% / +39.9% | **Fail** both: outside the band, the rerun confirms |

### fr265s

| kind | B0 med / p90 (n), band | normal med / p90 (n) | widest med / p90 (n) | change normal / widest | verdict (Q74) |
|---|---|---|---|---|---|
| update | 17.0 / 49.0 (434), band 15.5–18.0 | 19.0 / 113.6 (458) | 20.0 / 63.8 (432) | +11.8% / +17.6% | **Fail** both under the 10% rule. Normal is marginal: 19 vs 17 ms, run medians 19, 19, 19 against B0's 16, 15.5, 18 (all above the band's top), and the rerun alone gave +5.6% (19 vs 18). Widest: runs 21, 19, 20; runs 1 and 2 gave +25.0%, the rerun +11.1% (20 vs 18) |
| update+minute | 49.0 / 71.6 (35), band 46.0–52.0 | 94.0 / 157.6 (33) | 138.5 / 182.9 (34) | +91.8% / +182.7% | **Fail** both: the rerun confirms |
| wake | 27.0 / 40.6 (15), band 14.0–40.0 | 47.0 / 99.6 (15) | 42.0 / 65.6 (15) | +74.1% / +55.6% | **Fail** both by the rule: every spike run (43, 47, 60 and 41, 42, 46) is above the band's top. The B0 band is wide (14–40 ms) |
| first | 119.0 / 165.8 (15) | 44.0 / 82.4 (15) | 60.0 / 77.2 (15) | −63.0% / −49.6% | Faster; not like-for-like |
| aod | 6.0 / 9.0 (35), band 6.0–6.0 | 11.5 / 27.0 (36) | 12.0 / 16.0 (36) | +91.7% / +100.0% | **Fail** both: the rerun confirms |
| staticScreen | 100.0 / 138.6 (15) | 17.0 / 36.8 (15) | 26.0 / 32.2 (15) | −83.0% / −74.0% | Faster; not like-for-like |
| staticBuffer | 668.0 / 920.6 (15) | 69.0 / 91.6 (15) | 62.0 / 87.4 (15) | −89.7% / −90.7% | Faster; not like-for-like |
| minute | 37.0 / 47.6 (35), band 32.5–39.0 | 80.0 / 129.8 (33) | 114.0 / 152.9 (34) | +116.2% / +208.1% | **Fail** both: the rerun confirms |
| perWake | 226.0 / 280.2 (15), band 180.0–237.0 | 367.0 / 671.0 (15) | 323.0 / 402.6 (15) | +62.4% / +42.9% | **Fail** both: the rerun confirms |

### Reading the numbers

- **The per-second update holds on the FR265, but only just on the widest frame.** It is slightly over the limit on the FR265S. The second tier is 8 calls in both timed frames, so the copy of the minute layer and the heart-rate bubble cost about what B0's per-second paint costs.
- **The once-a-minute work is 2.2 to 3.2 times B0.** The minute-layer rebuild takes 112.5–143.5 ms on the FR265 against 45.5 ms, and the stale frame at a new minute takes 135.5–171 ms against 64.5 ms.
  - `widest` (70 minute calls) is about 28% slower than `normal` (53) on the FR265, so the number of calls matters.
  - The spike did not time each role of the minute tier, so it cannot yet say which part costs most. The 168 px time, the pool polygon under `setClip` and the lit ticks are the candidates.
- **AOD is about 5 ms slower** (11.5–13 ms against 6–8 ms). Q67 draws the same 168 px time in AOD, which has about four times the glyph area of B0's 86 px time.
- **p90 of the spike's `update` is 105–114 ms**, against 49–60 ms for B0. The extra comes from the updates that rebuild the minute layer, which fall inside `update`. p90 is not gated.
- The simulator profiler's average `onUpdate` time, a mix of high power and AOD over a single run per build, is information only: fr265 B0 20,966 µs against the spike's 16,454 µs, and fr265s 16,108 µs against 19,850 µs.

## Failing kinds and decisions

As replayed, the spike does not meet Q74. The table lists the options that were put to the maintainer; [Per-role cost](#per-role-cost) and [The slow-roles check](#the-slow-roles-check) below record what was measured next and what the maintainer chose (#24, 2026-12-11).

| Failing kind | By how much | Options |
|---|---|---|
| `minute` (minute-layer rebuild) | FR265 +147% / +215%; FR265S +116% / +208% | **M1.** Time each role of the minute tier in the replay (time digits, pool, bubbles, ticks, date) before choosing a lever. This is a spike-only step and needs no decision. **M2.** A third full-screen buffer, a slow layer between the static and minute layers, for the parts that change rarely (the pool at the current Body Battery, the bubble rings). The pool has room for it on both devices ([Pool and memory](#pool-and-memory)). It changes Q44's tiers and FaceModel's change kinds, so it needs a decision. **M3.** Fewer or cheaper minute calls in the design: merge lit ticks, simplify the pool polygon, or a smaller time. This is a design change to Q56–Q75. **M4.** Change Q74 for once-a-minute kinds, for example an absolute budget instead of a ratio to B0. They run once a minute and after each wake, not every second. This is a maintainer decision |
| `update+minute` (stale frame at a new minute) | FR265 +110% / +165%; FR265S +92% / +183% | The same as `minute`: this frame draws the minute tier straight on the screen. M2 helps only while the slow layer is still valid |
| `perWake` | FR265 +31% / +40%; FR265S +62% / +43% | Follows from `minute` and `update+minute`, because a wake holds one stale frame and the buffer rebuilds. The same options apply |
| `aod` | about +5 ms on both (11.5–13 against 6–8 ms) | **A1.** Accept: AOD runs once a minute, and Q67 fixes the awake time font for AOD, so the larger glyph area is by design. This needs a Q74 decision. **A2.** A lighter AOD time, which changes Q67. **A3.** Find out first whether the time or the date costs the extra (as in M1) |
| `update` on the FR265S | +11.8% (normal, 2 ms at 1 ms resolution) / +17.6% (widest) | **U1.** Run extra rounds, as the run plan allows for a kind within a few points of 10%; the rerun alone gave normal +5.6% and widest +11.1%. **U2.** Look at the second tier at 360 px (the minute-layer copy and the heart-rate bubble). **U3.** Decide with the real code in W2-14 (#37), since the replay leaves FaceModel out |
| `wake` on the FR265S | +74% / +56% | **W1.** Run extra rounds to narrow the wide B0 band (14–40 ms). Every spike run (41–60 ms) was above it. **W2.** Reuse the minute-tier levers, since the wake draws the stale frame |

### Per-role cost

The bench build (`SPIKE_BENCH=1`, spike branch) replays one role of a tier 20 times per update, once the minute layer is built, and prints the total. Median of 3 loads, fr265 `normal`, minute tier drawn into the minute buffer (84.75 ms for the whole tier; per-role figures are noisy and do not add up exactly):

| Role | Calls | ms | Share |
|---|---|---|---|
| lit ticks | 14 lines | 30.8 | 36% |
| stress icon | 12 lines | 18.9 | 22% |
| time digits (168 px) | 1 text | 13.8 | 16% |
| steps and intensity-minutes icons | 8 | 11.5 | 13% |
| everything else (pool, bubbles, readouts, date) | 18 | about 10 | 13% |

- An anti-aliased line drawn into a buffer costs about 1.5–2 ms; a text call costs under 1 ms, except the 168 px time.
- `widest` has 30 lit-tick lines (73 ms of its 131 ms).
- The same tier drawn on the screen costs about a quarter as much (22 ms), with the time digits the largest part.
- In AOD the 168 px time is 84% of the minute tier, and the full-screen background rectangle of the static tier costs 4–6 ms.
- The fr265s shows the same order.

### The slow-roles check

The exporter's `SPIKE_SLOW_ROLES` moves roles from the minute tier to the static tier. With the lit ticks and the three icons moved, the minute tier keeps 19 calls (`normal`) and 20 (`widest`). Timed on the fr265 only, as the run plan says: B0, `normal`, `widest`, B0, then `widest`, B0, `widest`, `normal`. Medians pooled over the runs (B0 3 runs, `normal` 2, `widest` 3); the session was noisier than the first one (B0's `minute` per-run medians 43, 49 and 65 ms):

| Kind | B0 | `normal` | `widest` |
|---|---|---|---|
| `minute` | 53.5 | 50.5 (−6%) | 71.5 (+34%) |
| `update+minute` | 80.5 | 69.5 (−14%) | 103 (+28%) |
| `perWake` | 400 | 266.5 (−33%) | 365 (−9%) |
| `update` | 26 | 30 (+15%) | 30 (+15%) |
| `aod` | 8 | 19 | 14 |

- With the moved roles, `normal` meets the rule on every once-a-minute kind.
- `widest` stays about 30% over B0 on `minute` and `update+minute`. Two of its three runs were above B0's band. Its minute tier has only one call more than `normal`'s, so the difference comes from what those calls draw (wider text, three waterline pieces, the stress fill); the bench could not separate it from the noise.
- The per-second path did not change in this check, yet `update` reads +15% against B0's 22–27 ms per-run spread. At 1 ms resolution the plain 10% median rule for `update` is at the noise floor of a session like this one.
- AOD did not change in this check either. Its run-to-run spread (13–21 ms) is wider than the difference it is gated on.

### Decisions (#24, 2026-12-11)

- **Minute tier.** The look stays as designed; the drawing changes.
  - The lit ticks move to the static layer, rebuilt only when the number of lit ticks changes, a few dozen times a day.
  - The steps, intensity-minutes and stress icons become icon-font glyphs, one text call each.
  - The 10% rule stays.
  - W2-12 (#35) builds it this way.
- **AOD.** The extra cost of the 168 px time that Q67 requires is accepted. Cheap wins come first, for example clearing the screen instead of a full-screen rectangle. AOD is then gated against the spike's own AOD figure plus 10%, not against B0. (Superseded 2026-12-13: W2-14 measured the shipped face and Q74 now sets 20 ms on the FR265 and 18 ms on the FR265S.)
- **Still open.** `widest`'s once-a-minute kinds (about +30%) and the noise floor of the per-second rule. Real code is measured against B0 in W2-14 (#37); if `widest` still fails there, the maintainer chooses the next lever with those numbers.

## Always On luminance (Q67)

Two readings were taken of the 08:08 AOD frame (time and date, no burn-in shift) for each theme and size, with the simulator in Settings → Display Mode → Always-On.

**Method 1: the simulator's number.** File → View Screen Heat Map opens a window titled "Screen Burn-In Simulation". In every case it showed Power Mode Always-On, Screen Protection ON and Burn-in State NO, plus a Luminance Usage figure, which is the number in the table. The menu item can be clicked by script. The window closes when a new app is loaded, so it was opened once per load. The heat-map picture pane stayed blank grey, as in earlier runs. The 24-Hour Simulation was not started.

**Method 2: the Q67 metric from a screenshot.**

1. Capture the simulator window at 2x and crop the device screen.
2. Average `(0.2126 R + 0.7152 G + 0.0722 B) / 255` on the gamma-encoded values over the inscribed screen disc. These are the `spec.json` weights, and "mean gamma luma over the screen disc" is the metric Q67 and `check.py` use.
3. Repeat over the disc inset by 4 px.

The bracketed figure is `check.py`'s Pillow render of the same frame. `check.py` passes, with a peak of 5.14% over 08:08 and 08:42.

| theme | fr265 simulator | fr265 disc / inset 4 px [check.py] | fr265s simulator | fr265s disc / inset 4 px [check.py] |
|---|---|---|---|---|
| Mint | 3.72% | 5.16% / 5.23% [5.13%] | 3.71% | 5.14% / 5.22% [5.10%] |
| Volt | 3.85% | 5.27% / 5.33% [5.13%] | 3.84% | 5.25% / 5.33% [5.09%] |
| Aqua | 3.76% | 5.31% / 5.38% [5.13%] | 3.74% | 5.29% / 5.38% [5.10%] |
| Glacier | 3.79% | 5.15% / 5.21% [5.11%] | 3.78% | 5.13% / 5.21% [5.08%] |
| Lavender | 4.05% | 5.21% / 5.28% [5.14%] | 4.04% | 5.19% / 5.28% [5.11%] |
| Platinum | 3.89% | 5.14% / 5.20% [5.12%] | 3.88% | 5.12% / 5.20% [5.08%] |

All 12 are under 6% by both readings: at most 4.05% in the simulator, and 5.31% on the disc (5.38% inset, Aqua).

- The screenshot figures sit up to 0.18 points above `check.py`, probably because of the simulator's color handling and anti-aliasing.
- The simulator's Luminance Usage is lower than the disc mean for the same frame, so it is a different metric. Q67's 6% holds under either.
- The 24-hour reading needs the real AOD path with its per-minute shift, so it was taken later on the shipped face (below).

### 24-hour simulation (shipped face)

Measured on 2026-12-13 with the W2-16 (#39) release build of each theme (`WELLFACE_THEME=<theme> scripts/build-release.sh`), SDK 9.3.1. The build runs the real AOD path: the clock and calendar reads, the 32-step burn-in staircase and direct drawing to the screen.

For each theme and size, a script restarted the simulator, loaded the PRG, switched to Settings → Display Mode → Always-On, opened File → View Screen Heat Map and pressed Start under 24-Hour Simulation. It polled the progress indicator every 10 seconds until it stopped moving (about 5.5 minutes per run), then read the window text. Every run ended with Power Mode Always-On, Screen Protection ON and Burn-in State NO.

| theme | fr265 Luminance Usage | fr265s Luminance Usage |
|---|---|---|
| Mint | 3.08% | 3.46% |
| Volt | 3.36% | 3.40% |
| Aqua | 3.26% | 2.71% |
| Glacier | 2.93% | 2.79% |
| Lavender | 3.21% | 3.35% |
| Platinum | 3.25% | 3.46% |

The figure after the 24-Hour Simulation is the peak luminance usage over the simulated day ([platform facts](connect-iq-platform.md)). All 12 peaks are under Q67's 6% and far under the SDK's 10% rule (Q35); the highest is 3.46%. The values are lower than the 08:08 spike readings above, which drew a fixed frame without the shift.

## Pool and memory

### Graphics pool

The probe runs at layout in a probe build (`normal`, Mint). First it loads the four Saira fonts and creates both full-screen buffers (static and minute layer), keeping both locked. Then it fills the rest of the pool:

1. 256×256 buffers until the pool's exception, "The requested memory could not be allocated from the graphics memory pool";
2. then 64×64 buffers until the same exception.

| device | pool | both buffers | extra 256×256 | then extra 64×64 | left after both buffers, by 4·W·H + 136 bytes |
|---|---|---|---|---|---|
| fr265 | 3,145,728 | allocated (2 × 692,360) | 6 | 11 | about 1,755,400 bytes (1.7 MB) |
| fr265s | 2,097,152 | allocated (2 × 518,536, inferred) | 3 | 15 | about 1,034,640 bytes (1.0 MB) |

- Both buffers allocate on both devices, in every probe run, and "no room for the" never printed.
- The minute layer was built in every probe run (`minuteBuffer ready=true`).
- By the 4·W·H + 136 rule (`docs/research/connect-iq-platform.md` › Buffers and memory), one more full-screen buffer would fit on each device: 692,360 bytes on fr265, 518,536 on fr265s.
- This is the simulator's pool; it has not been checked on a watch.

**Pool bytes per font role: not measured.** View Memory → Graphics Pool cannot be read by script, and the fill probe reads only what is left. The byte rule above does not account for the fonts either: summed, it leaves at most about 22 KB for the fonts on fr265 and 9–25 KB on fr265s. That is less than one 8-bit page of the Time font, so either fonts take fewer pool bytes than their pages, or small buffers cost less than the rule says.

The generated font pages (8-bit grayscale, from `resources-round-<W>x<H>/fonts/`), for reference only:

| role | 416×416 page | 360×360 page |
|---|---|---|
| Time (`saira_time`) | 226 × 359 px (81,134 px) | 242 × 282 px (68,244 px) |
| Body Battery (`body_battery`) | 202 × 29 px (5,858 px) | 183 × 26 px (4,758 px) |
| Text (`text`) | 252 × 41 px (10,332 px) | 250 × 37 px (9,250 px) |
| Small (`small`) | 116 × 15 px (1,740 px) | 104 × 13 px (1,352 px) |

### App heap

The simulator's memory viewer was read after 30 s in high power and 3 min in Always-On. It shows the heap only, not the pool. The readings come from a profile build of each: B0's at commit `5fd3b5a`, and a profile variant of the spike (`normal`, Mint, probes off). There is one run per build, with no noise pair.

| device | build | Memory Usage | Peak Memory | Peak Objects |
|---|---|---|---|---|
| fr265 | B0 | 83.0 / 123.8 kB | 89.8 kB | 472 |
| fr265 | spike `normal` | 89.0 / 123.8 kB | 89.9 kB | 295 |
| fr265s | B0 | 83.0 / 123.8 kB | 88.1 kB | 475 |
| fr265s | spike `normal` | 89.0 / 123.8 kB | 89.8 kB | 295 |

- The spike's extra 6 kB of current use is its replay data tables, which real code does not carry. Its fewer objects reflect the missing FaceModel. Neither says what the real Wellface 2 face will use.
- At the probe's start, after both buffers and the fonts were loaded, the free app heap was about 36.9 KB of 126,784 bytes.

## API findings

From the SDK 9.3.0 docs (the SDK's doc folder), the device files and simulator probes. The Q31 re-check found nothing newly deprecated: `Graphics.createBufferedBitmap`, `Dc.setClip`, `ActivityMonitor.Info`, `Complications` and `UserProfile.getHeartRateZones` are current, and only the `BufferedBitmap` constructor is deprecated (already avoided). SDK 9.3.1 (released 2026-12-08) is newer than the installed 9.3.0. Its release notes list bug fixes only; the upgrade is a separate PR, after which B0 and the branch are timed again with it.

| Need | API | Evidence |
|---|---|---|
| Weekly intensity minutes | `ActivityMonitor.getInfo().activeMinutesWeek` (API 2.1.0): `ActiveMinutes` or null, with `moderate`, `vigorous` and `total` | `doc/Toybox/ActivityMonitor/Info.html` (FR265 listed). Simulator probe: `total=0 moderate=0 vigorous=0` on both devices |
| Weekly intensity-minutes goal | `ActivityMonitor.getInfo().activeMinutesWeekGoal` (API 2.1.0): Number or null | Same page. Simulator probe: `150` on both devices |
| Heart-rate zones | `UserProfile.getHeartRateZones(HR_ZONE_SPORT_GENERIC)` (API 1.2.6): six values | `doc/Toybox/UserProfile.html`. Simulator probe: `[93, 111, 130, 148, 167, 185]` |
| Long-press and value complications | `Complications.getComplication` / `exitTo` (API 4.2.0) with `COMPLICATION_TYPE_HEART_RATE` (18), `STRESS` (22), `BODY_BATTERY` (23), `STEPS` (2), `INTENSITY_MINUTES` (5, weekly), plus `BATTERY` (1) | `doc/Toybox/Complications.html`. Simulator probe: every type returned a complication on both devices, labels in [the platform rows](connect-iq-platform.md) |
| Not available on API 5.2 | `COMPLICATION_TYPE_SLEEP_SCORE` (42) needs API 6.0.2; there is no HRV status or Training Readiness type | `doc/Toybox/Complications.html` |

- The device files (`simulator.json`) list no complications per device, so the types are known only by API level.
- Whether each one is available on the FR265 itself is checked in the batched on-watch check (W2-15 (#38)).

## setClip inside a buffer

![Left: the simulator with the bb-100 spike build, the minute layer drawn from its buffer. Right: design/wellface-2/out/416/mint/bb-100.svg rendered at the same scale.](../images/wellface-2-setclip-bb100.png)

The `bb-100` probe build on fr265 draws the pool into the minute buffer under `setClip`. The capture was taken 3 s after load, with the minute layer copied from its buffer, and compared by eye with `design/wellface-2/out/416/mint/bb-100.svg` rendered at the same scale. **The clipping matches:**

- the same flat waterline at the pool's top, in the same three pieces;
- the pool stays inside the well ring;
- the heart-rate and stress bubbles are cut out of the pool with their rings intact;
- nothing leaks outside the disc;
- the BB 100 readout sits in the same place.

At 2x scale:

- the pool's top edge is at y 557 in the simulator and 556 in the design (x 400);
- the pool color is (56, 80, 66) against (51, 82, 66);
- the pool's width at lower rows differs by 10–30 px. That is the crop and the design's thin ring at the disc edge, not clipping.

Unrelated to clipping, the simulator's date text looks narrower and its ink a little softer (anti-aliasing in a buffer).

## Draw-call counts

The view prints each tier's call count once. Every replayed frame matches `design/wellface-2/out/spec.json` `draw_calls` (static / minute / second) exactly:

| build | printed | spec.json |
|---|---|---|
| fr265 `normal` | 33 / 53 / 8 | `416/mint/normal.svg` 33 / 53 / 8 |
| fr265s `normal` | 33 / 53 / 8 | `360/mint/normal.svg` 33 / 53 / 8 |
| fr265 `widest` | 33 / 70 / 8 | `416/mint/widest.svg` 33 / 70 / 8 |
| fr265 `warn-red` | 33 / 47 / 7 | `416/mint/warn-red.svg` 33 / 47 / 7 |
| fr265 `bb-100` | 33 / 55 / 8 | `416/mint/bb-100.svg` 33 / 55 / 8 |

## Limits of this spike

- The replay has no FaceModel, so every awake number is a lower bound for the real face.
- These are simulator numbers on one Mac. Watch times differ, and Q74 compares only within one session.
- The heap readings are one run per build. The pool readings are the simulator's pool.
- No `show` reading was taken. The 24-hour heat map was taken later on the shipped face (see [24-hour simulation](#24-hour-simulation-shipped-face)).
