# Wellface

A custom watch face for a round AMOLED Garmin watch. Every element sits inside a black well. Colors come from a theme, so no term here is tied to a specific color.

## Look and color

**Well**:
The black area that surrounds an element and separates it from the background. A black pill can be its own well.
_Avoid_: Frame, outline, border

**Contour texture**:
The contour lines, like a topographic map, drawn on the background. Only visible in the gaps between wells; not drawn in AOD.
_Avoid_: Pattern, background texture, topo

**Well rim**:
The thin edge, lighter than the background, around a well, so the well keeps its shape when the watch dims the screen. Not every well has one.
_Avoid_: Border, outline, halo

**Theme**:
A named accent from which every themed color of the face is derived. Colors that do not depend on the theme (black, white and gray text and icons, unlit tracks and ticks, warning colors, zone colors) stay the same in every theme. The face has exactly one active theme.
_Avoid_: Skin, color scheme

**Accent**:
The theme's one color. Every other themed color (background, contour texture, well rims, the dimmer lit bezel ticks, AOD) is derived from it. Used as-is only for the time band, the weekday in the date pill, progress (gauges, lit battery segments, the brightest lit bezel ticks) and a field whose goal is reached.
_Avoid_: Mint, primary color, main color, highlight

**Zone color**:
The color of one heart-rate zone, used only for that zone's lit segment: gray, blue, green, orange and red for zones 1 to 5, in Garmin's order. The same in every theme.
_Avoid_: HR color, heart-rate color

**Warning color**:
The orange or red color an element switches to when its value crosses a threshold.
_Avoid_: Alert color, error color

## Fixed elements

**Time band**:
The rounded band, filled with the accent, that holds hours:minutes.
_Avoid_: Time bar, header

**Date pill**:
The small rounded pill under the time band that shows the weekday, the day and the month.
_Avoid_: Date field, date badge

**Battery bar**:
The ten segments at the top that show the watch battery level.
_Avoid_: Battery gauge, battery ring

## Fields and metrics

**Field**:
A fixed place on the face, with its own size and well, that shows one metric. Fields are named by position, never by the metric they show.
_Avoid_: Slot, cell, widget, complication

**Field kind**:
The shape of a field, which decides which drawing styles it accepts: a round field (left, center, right field) takes a gauge or zone segments, the bottom field and the bezel ring take a goal metric's progress. A field only shows a metric whose drawing style its kind accepts.
_Avoid_: Field type, slot type

**Drawing style**:
How a metric is drawn, decided by the metric: a gauge, zone segments, or progress toward a goal (only for a goal metric).
_Avoid_: Render mode, display type, widget type

**Metric**:
A piece of health or activity data shown in a field, such as stress, Body Battery, heart rate or steps. The metric decides how its value is drawn inside the field.
_Avoid_: Data field, stat, value

**Goal metric**:
A metric that has a goal read from the watch, so its value can be shown as progress toward that goal (for example steps).
_Avoid_: Target metric

**Left field**:
The small round field on the left.
_Avoid_: Stress field, stress gauge

**Center field**:
The large round field in the middle.
_Avoid_: Body Battery field, main gauge

**Right field**:
The small round field on the right.
_Avoid_: Heart-rate field, HR gauge

**Bottom field**:
The wide pill at the bottom.
_Avoid_: Step pill, steps field

**Bezel ring**:
The ring of 60 bezel ticks around the edge of the face. It only shows a goal metric, as progress.
_Avoid_: Step ring, outer ring, progress ring

**Bezel tick**:
One of the 60 radial ticks of the bezel ring, one every 6 degrees, in three lengths like the minute track of a watch dial. A tick is lit once progress reaches it.
_Avoid_: Notch, mark, segment

**Lead tick**:
The white, longer tick at the front of the lit bezel ticks. There is none before any progress or once the goal is reached.
_Avoid_: Head, head dot, cursor

**Comet**:
The lit bezel ticks before the lead tick, dim at 12 o'clock and brighter toward the lead tick: each is the accent scaled by a factor from 0.45 (the comet base) up to 1.
_Avoid_: Gradient, trail, fade

**Edge mask**:
The black ring over the edge of the background disc, under the bezel ticks, so nothing on the background runs under them.
_Avoid_: Bezel track, border, vignette

**Face config**:
The choices that set up the face: the active theme and the metric shown in each field. There is a built-in default; settings will later produce other face configs.
_Avoid_: Settings, preferences, profile, layout

**Gauge**:
A ring inside a field that fills from 0 to 100 according to the metric's value.
_Avoid_: Dial, meter

**Zone segments**:
Five ring segments that light up one per heart-rate zone reached.
_Avoid_: HR gauge, zone ring

**Round cap**:
The filled circle that rounds each end of a gauge arc or zone segment, lit or unlit. A full ring has none; battery segments and bezel ticks keep flat ends.
_Avoid_: End cap, rounded end

**End dot**:
The small white dot at the end of the Body Battery gauge, shown only when the value is above 0.
_Avoid_: Head dot, knob, marker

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

Terms for the Wellface 2 design (Q56–Q75), which is not built yet. A term below that shares a name with an earlier one replaces it for Wellface 2 only.

**Well (Wellface 2)**:
The single dark round area that holds the time, pool and readouts. It takes the place of the current face's separate wells around individual elements.
_Avoid_: Pool, background

**Lip**:
The thin edge around the well and Wellface 2's counterpart of the well rim.
_Avoid_: Waterline, border

**Pool**:
The tinted fill in the lower part of the well. Its height shows Body Battery, and its tint comes from the theme.
_Avoid_: Well, gauge, water

**Waterline**:
The flat line at the top of the pool that marks the Body Battery level. The pool edge carries the level by itself during the red Body Battery warning.
_Avoid_: Surface, wave, lip

**Bubble**:
One of the dark round areas for heart rate and stress, with its icon, number and arc or warning fill.
_Avoid_: Well, field, gauge

**Goal arc**:
One of the two runs of ticks in the upper half that show progress toward the watch's steps or weekly intensity-minutes goal.
_Avoid_: Bezel ring, gauge

**Capsule**:
The rounded warning shape around the Body Battery readout. Its box is reserved under the bubbles even when the shape is hidden.
_Avoid_: Date pill, bubble

**Readout**:
The Body Battery number beneath the bubbles, shown with a bolt in the same place at every level.
_Avoid_: Center field, gauge
