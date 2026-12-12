# Design sync: where the built face differs from the final design

The final design is `design/claude-design/FR265 Watch Face.dc.html` (Claude Design). This file lists where the face on the watch still differs from it, so the design can be brought up to date. When a change departs from the design, add a row under "Open differences"; when the design catches up, move it to "Resolved". The Wellface 2 design (issue #21) is in `design/wellface-2/`, with its generator and frames. The capture build's differences have their own section, "Wellface 2", below.

## Open differences

| Element | Design | Built face | Source |
|---|---|---|---|
| Bottom field from 100.000 steps | Always hides the foot and drops `/ goal`, number centered on x 208 | Drops `/ goal` only when number + 5 px + `/ goal` is still wider than 136 px. With a short goal it stays: `100.000 / 3.110` and `123.456 / 10.000` keep `/ goal` centered; `100.000 / 200.000` drops it | Q34 |
| Gauge end (round cap, Body Battery dot) | At value × 3.6° exactly | At the whole-degree end of the gauge arc, up to 1° behind (at most about 0.9 px on the center ring, 0.6 px on the side rings), centers in whole pixels; cap and dot always sit on the drawn arc's end. Body Battery 56: design (188.12, 312.21), face (189, 312) | second design update |
| Text widths | Measured with the browser's Manrope, so pill widths and centered groups can differ by about 1 px | Measured with the glyph widths of the generated bitmap fonts (the font catalog) | spec |
| Date fallback | Not shown | A weekday name that needs a pill wider than 272 px, or has letters the date font lacks (Cyrillic, CJK), falls back to the English abbreviation (`THU 12/11`) | Q21, Q33, Q38 |
| Two-color date, weekday with a space | Splits the date at its first space, so only the first word of a weekday name with a space is in the accent | The whole weekday (everything before the day/month) is in the accent. Seen only in languages whose folded weekday name keeps a space; Vietnamese names are shortened to T2–T7 and CN first | Q21, Q38 |
| Bezel tick endpoints | Fractional, `polar` rounded to 0.01 px | Whole pixels: the exact position (208 + r·sin, 208 − r·cos) rounded half up, because `drawLine` drops the fraction of its endpoints (simulator, SDK 9.3.0). Four ordinary ticks (i = 7, 22, 23, 38) have one inner-end coordinate at 342.495: the face draws 342, where rounding the design's 342.50 would give 343 | second design update |
| Lit bezel ticks | Each tick drawn once, lit or unlit | Unlit ticks sit in the static layer and lit ticks are drawn over them, so their anti-aliased edges can differ slightly from the design; the lead tick, longer and at least pen 4, covers its unlit tick | second design update |
| Time position | `08:42` starts at x 113.5 | Whole pixels: starts at x 114 (208 − 189 / 2 in integer math), half a pixel to the right | Q8/Q16 |
| Long-press targets | "Hold zones": the three round wells (R + 6), the bottom field's pill and the bezel ring; holding opens the matching Garmin page | The bezel ring is no target, and the bottom field's target is its pill padded 10 px left, right and below and 4 px above (116, 332, 184, 54, half-circle ends): both were too hard to hold on the watch | Q45 |
| Contour line joins | Each contour line one polyline with round joins | Each segment a separate flat-ended `drawLine`, so the lines meet at mitred joins (a small notch or overlap where a line turns), and the pen varies a little with the segment's angle (Q43 accepts both) | Q43 |
| Contour texture | 40 closed lines of 64 points (rounded to 0.1 px), drawn whole under the wells and the edge mask | Lines 1–30 only (the only ones that reach the background disc), cut at build time into 93 pieces (404 segments) that stay at least half a pen inside r 194 and at least a pen (plus 0.75 px for rounding) outside every well rim and the battery well, endpoints in whole pixels; pieces shorter than 3 px dropped. So the lines stop a few pixels short of each rim instead of running under it. Drawn with `drawLine`: filled strips (`fillPolygon`) were tried and were about 6 times slower on the FR265 | Q43 |
| Screen sizes other than 416×416 | Only the 416×416 canvas is designed | Derived from the 416×416 design by the layout generator's rules, then the size's override file (`docs/spec.md` › Screen sizes): positions, radii, box sizes and font sizes scaled by W/416 and rounded half up; strokes, the well and its rim, letter spacing, the Always On offsets and long-press paddings kept in pixels; angles and counts unchanged. So strokes look slightly heavier relative to the face, a value can be up to a pixel off the exact proportion (some centers half a pixel off), the fonts are regenerated at the scaled size and the contour lines are cut again for the scaled wells. 360×360 (FR265S) overrides `BATTERY_INSET` (22, scaled 24) so the battery caps clear the time band's rim, and `CENTER_RING_PEN` (10, scaled 12) so the center number fits its ring | Q54 |

On the FR265, only the first row changes what the face shows noticeably, and only past 100.000 steps in a day.

## Wellface 2

Where Wellface 2 as built differs from `design/wellface-2/generate.py`. The golden values (`tests-round-416x416/GoldenValues.mc`) use the generated bitmap fonts' advances in the design's `measure()`. `tools/goldengen/test_generate.py` fails if text moves more than 1 px or its move has no row here. Positions are anchors rounded half up.

| Element | Design | Built face | Source |
|---|---|---|---|
| Battery percentage `78%` | Starts at x 203 (203.19): the group of outline, nub and text is centered on the outline's ink and the text's vector ink right edge | Starts at x 204 (203.5), centered on the bitmap glyphs' ink right edge; the outline and nub move with it. Every frame with the sample battery of 78% | W2-06 (#29) |
| Body Battery `42` | Starts at x 194 (194.16): the bolt and number centered as one group on x 208 with the vector advance | Starts at x 195 (194.5) with the bitmap advance (`4` 22 px and `2` 21 px); the bolt moves with it. Frame `bb-42` | W2-06 (#29) |
| Body Battery bolt | Filled polygon | One tinted bitmap glyph at the model's anchor. The supersampled glyph coverage can differ at the edges of the polygon | W2-10 (#33), W2-13 (#36), Q74 |
| Wellface 2 time ink | Fractional Saira outlines on fixed cells | Bitmap coverage rounds the ink edges to whole pixels. The 360 px atlas includes a faint outer column on the right of `4`, extending the centered outline envelope by about 1.3 px. Both sizes keep the design's cell advances | W2-05 (#28) |
| Icons | Footprint, double chevron and stress wave drawn as SVG shapes | Supersampled bitmap coverage at each supported size. The glyph map gives each icon one tinted text call at its model anchor | W2-12 (#35), W2-13 (#36), Q74 |
| Bubble and battery icons | The heart uses two lobes and a tip. Missing stress uses a flat line. The battery uses a rounded outline and a nub | Each is one supersampled bitmap glyph at the design anchor. The battery's variable fill and missing-label dashes are still rectangles | W2-11 (#34) |
| Draw tiers | The design counts lit ticks as minute calls, icons as their constituent shapes, and the awake static tier starts with the background disc | The renderer model moves lit ticks to static, counts one text call per icon and includes the awake clear. The raw and adjusted totals are both exported | W2-11 (#34), Q74 |
| Footprint position after `1.147` and `100.000` | At 416 px, anchors are x 131 and x 166. At 360 px, anchors are x 114 and x 145 | Bitmap advances put the anchors at x 130 and x 167 at 416 px, and x 113 and x 144 at 360 px. Number anchors stay at the design positions | W2-08 (#31) |
| Goal tick ends | SVG butt caps span radii 190–202 lit and 192–200 unlit at 416 px | The model insets each endpoint by half the 4 px pen before rounding. Connect IQ adds round caps, which restore the intended length and keep rounded corners at the ends | W2-13 (#36) |
| Stress warning disc | The SVG uses radii 26 and 23 at 416 and 360 px | The model requests radii 25 and 22 because the simulator's `fillCircle` edge extends about 1–1.3 px beyond the requested radius. Ring geometry is unchanged | W2-13 (#36) |
| Battery outline and fill | Both are centered vertically. The FR265S has one device pixel of clearance above and below the fill | The outline glyph is raised 1 device px in the atlas to restore the upper gap. At 416 px the design fill starts at y 41.5 and the integer rectangle starts at y 42 | W2-13 (#36) |
| Intensity minutes number | At 416 px the SVG end anchor is x 346. At 2x the measured ink spans x 638–688 for `40` and x 661–688 for `--` | Before the correction the spans were x 642–692 and x 665–692. The model now computes the left drawing position from the right anchor and the bitmap advance to remove the 1 device px shift from right justification. Bitmap bearings and coverage can still differ from the Saira outlines | W2-13 (#36) |
| Platinum heart-rate bubble interior | The bubble and well both use RGB (15, 15, 16) | The second-tier moat draws to the screen, where RGB565 truncates it to (8, 12, 16). The dithered minute buffer shows the well at about (16, 16, 16), which can leave a faint seam | W2-13 (#36) |
| Date text | The SVG uses Saira outline advances and 2 px tracking | The bitmap uses whole-pixel advances and the same 2 px tracking. Both pieces start at the model's integer anchors | W2-12 (#35) |
| Body Battery capsule | SVG rounded corners and centered outline stroke | Connect IQ rasterizes the same model box and corner radius with its rounded-rectangle primitives. Edge coverage at the corners and outline may differ | W2-13 (#36) |
| Bubble progress endpoints | SVG path follows the exact fractional sweep from twelve | `drawArc` truncates angles to whole degrees after conversion to Connect IQ's three-o'clock origin. An endpoint can differ by less than one degree. Full turns draw as circles | W2-13 (#36), Connect IQ platform notes |
| Shape edges | SVG rasterization of circles, strokes and clipped pool | Connect IQ rasterizes these primitives and antialiases their edges. The pool clip starts at the snapped integer level and the waterline uses the model's integer rectangles. Review edge coverage alongside the SVGs | W2-13 (#36) |

## Resolved

By the design update of 2026-11-13, which followed the first version of this list:

- Heart-rate zone segments in their own zone colors (Q37), frame 5.
- Goal reached without `/ goal`, foot and number centered as a group (Q25), frame 7.
- Vietnamese date `T5 12` (superseded 2026-11-14 by `T5 12/11`, Q38), pill width max(96, text + 2 × 14) up to 272 (Q21, Q23).
- Date letter spacing 2 px; no extra spacing on `--`.
- Big Shoulders (current variable file, wght 800, opsz 72) with tabular digits: 28 px each, `:` 14 px, `08:42` 126 px (superseded 2026-11-14: 38 px, 19 px, 171 px, Q8/Q16).
- Missing data for every metric and the battery, frame 11; bottom-field fit rules, new frame 11b (Q24, Q26).
- Battery segments in whole degrees: −34 + 7i to −29 + 7i.
- Always On burn-in shift (12 offsets within ±4 px, Q28) and the hold-zone note for Always On.
- Frames 4, 6, 8, 9 and 10 marked "after the MVP" (Q14, Q15).

By the second design update of 2026-11-14, built in two of its steps:

- Bezel head dot: gone with the bezel ticks; the lead tick sits on the tick the progress has reached, as in the design.
- Center field gauge: centerline r 54 (60 − 12 / 2), pen 12, a whole number, so the face draws it exactly; it was r 56, pen 9, against the design's r 55.5.
