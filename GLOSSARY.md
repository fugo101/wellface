# Wellface

A custom watch face for a round AMOLED Garmin watch. A dark round well holds the time and readouts. Colors come from a theme, so no term here is tied to a specific color.

## Look and color

**Well**:
The single dark, tinted round area that holds the time, pool and readouts. The lip marks its edge.
_Avoid_: Pool, background

**Theme**:
A named accent and the colors derived from it. Neutral inks, warning colors and zone colors stay fixed. The face has one active theme.
_Avoid_: Skin, color scheme

**Accent**:
The main color of the active theme. It colors the awake time and weekday, progress and the normal Body Battery and stress treatments. Its tints supply the background, well, lip, pool, goal tracks, seconds and AOD ink.
_Avoid_: Mint, primary color, highlight

**Zone color**:
The color of a heart-rate zone, used on the bubble's progress arc and heart icon. Zones 1–5 use gray, blue, green, orange and red in Garmin order.
_Avoid_: HR color

**Warning color**:
The orange or red color an element switches to when its value crosses a threshold.
_Avoid_: Alert color, error color

## Metrics

**Field**:
A position for one metric. Wellface 2 has a left and right goal arc, a left and right bubble, a pool and a top readout. Field names follow these positions.
_Avoid_: Slot, cell, widget, complication

**Metric**:
A piece of health or activity data shown in a field, such as stress, Body Battery, heart rate or steps.
_Avoid_: Data field, stat, value

**Goal metric**:
A metric that has a goal read from the watch, so its value can be shown as progress toward that goal (for example steps).
_Avoid_: Target metric

**Face config**:
A face config sets the active theme and the metric shown in each field. There is a built-in default, and settings will later produce other face configs.
_Avoid_: Settings, preferences, profile, layout

## Modes and interaction

**AOD**:
Always On mode: the low-power screen state where only the time and date are drawn, dimmed.
_Avoid_: Sleep mode, low-power mode, ambient mode

**Asleep**:
The face's state once it no longer gets an update every second, even while the screen is still lit. Unrelated to Sleep Mode.
_Avoid_: Sleep mode, sleeping

**Sleep Mode**:
The watch's own state for the wearer's sleep hours, set by a schedule or started by hand. It belongs to the watch, not to the face.
_Avoid_: Night mode, bedtime mode, Do Not Disturb

**Burn-in shift**:
The small per-minute movement of the time and date in AOD so no pixel stays lit too long.
_Avoid_: Pixel shift, jitter

**Long-press target**:
An area of the face that opens the matching Garmin page when held.
_Avoid_: Tap zone, hotspot

## Screen sizes

**Master layout**:
The hand-written 416×416 layout (`source-round-416x416/Layout.mc`), the only size that is designed. Every other screen size is generated from it.
_Avoid_: Base layout, reference layout

**Scaling tag**:
The line comment (`@x`, `@y`, `@len`, `@px`, `@angle`, `@count`) on each literal of the master layout that says how the value changes at another screen size.
_Avoid_: Annotation, unit

**Override**:
A value for one screen size that replaces what scaling gives, with its reason, in that size's override file (`tools/layoutgen/overrides/round-<W>x<H>.toml`).
_Avoid_: Patch, adjustment, tweak

## Wellface 2

**Lip**:
The thin tinted edge around the well.
_Avoid_: Waterline, border

**Pool**:
The tinted fill in the lower part of the well. Its height shows Body Battery, and its tint comes from the theme.
_Avoid_: Well, gauge, water

**Waterline**:
The flat line at the top of the pool that marks the Body Battery level. The pool edge carries the level by itself during the red Body Battery warning.
_Avoid_: Surface, wave, lip

**Bubble**:
One of the dark round areas for heart rate and stress, with its icon, number and arc or warning fill.
_Avoid_: Well, gauge

**Goal arc**:
One of the two runs of ticks in the upper half that show progress toward the watch's steps or weekly intensity-minutes goal.
_Avoid_: Gauge

**Capsule**:
The rounded warning shape around the Body Battery readout. Its box is reserved under the bubbles even when the shape is hidden.
_Avoid_: Bubble

**Readout**:
A value arranged with its icon. Body Battery has a bolt and a number beneath the bubbles, and watch battery has the top readout.
_Avoid_: Gauge

## Distribution

**Sideload**:
Installing the face by copying its `.prg` file to the watch over USB, outside the Connect IQ Store. The GitHub Releases are sideloads.
_Avoid_: Manual install, dev install

**Store beta**:
A copy of the face on the Connect IQ Store, under its own app id, that only the uploading account can see and install. Garmin does not review it.
_Avoid_: Internal test, private listing, beta release

**Store listing**:
The public page of the face on the Connect IQ Store, after Garmin's review.
_Avoid_: Public beta, store page
