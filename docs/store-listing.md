# Connect IQ Store listing

This file is the source of the Wellface listing text on the Connect IQ Store. Paste the text into the developer upload form. When a change alters something the listing describes (readings, warnings, Always On, permissions, supported watches), update this file in the same PR. Menu and field names in the form may differ slightly.

The listing follows Q77: Mint theme only, Forerunner 265 only, English only.

## Title

```text
Wellface
```

## Description

```text
Wellness at a glance on one calm, dark face for the Forerunner 265. Body Battery fills a pool that rises and falls behind a big 24-hour clock, with steps, weekly intensity minutes, heart rate, stress and watch battery around it. Always On shows a dim time and date only. Free and open source, with no network access, no accounts and no analytics.

WHAT YOU SEE
• Time: a large 24-hour clock, with small seconds beside the minutes while the screen is active.
• Date: the weekday and the date as day/month.
• Body Battery: a tinted pool rises with your level, with the bolt and number below the two bubbles.
• Steps: the left arc lights 15 ticks toward today's step goal. Its icon lights up when you reach the goal.
• Intensity minutes: the right arc does the same toward this week's goal.
• Heart rate: a bubble with your BPM and an arc sized and colored by your current heart-rate zone.
• Stress: a bubble with your level and its own arc.
• Watch battery: percentage and icon at the top.

WARNINGS
• Body Battery 15-24: the waterline, bolt and number turn orange. At 14 or below, the number sits in a solid red capsule.
• Stress 51-75: the arc and icon turn orange. From 76 to 100 the bubble turns solid red.
• Watch battery 11-20%: orange. At 10% or below: red.
• A reading the watch cannot supply shows dashes instead of a number.

PRESS AND HOLD
Press and hold a reading to open the watch's own detail screen for it: steps, intensity minutes, heart rate, stress or Body Battery. This works while the screen is awake, not in Always On.

ALWAYS ON
Always On draws only the time and date, in a dim tint on black. No health readings appear. The time and date shift one pixel each minute, within 4 pixels of their start position, to help limit burn-in. The design budget is under 6% of the screen's full luminance. No design can remove burn-in risk completely.

GOOD TO KNOW
• One color theme: Mint. There is no settings page; the face works as installed.
• Goals come from your watch: the step goal (including Garmin's automatic goal) and the weekly intensity-minutes goal. You never type them in. With no goal on the watch, the arc stays unlit and the number still shows.
• Heart-rate colors use the heart-rate zones from your user profile on the watch.
• Not shown: sleep score, weather and notifications.
• The weekday follows your watch's language when the face can draw it, and falls back to English otherwise.
• During your watch's Sleep Mode hours, the watch's own setting decides which face is shown.

PRIVACY AND PERMISSIONS
The Store lists two permissions. Both only let the face read data that is already on your watch:
• "Communication & Data Transmission: Read and display data from other apps". The face reads Body Battery, stress and heart rate on the watch so it can show them. Despite the name, Wellface sends nothing anywhere.
• "User Profile: Your Garmin Connect fitness profile". The face reads only your heart-rate zones, to color the heart-rate arc.
Wellface has no network access, no accounts, no ads and no analytics. Nothing leaves the watch.

SUPPORTED WATCH
Forerunner 265 (round 416x416 AMOLED) only. Other watches are not supported.

OPEN SOURCE AND SUPPORT
Wellface is free and open source under the Apache License 2.0.
Source code: https://github.com/fugo101/wellface
Questions, bug reports and ideas: https://github.com/fugo101/wellface/issues
Please do not post health data in an issue.
Font: Saira, Copyright 2016 The Saira Project Authors, under the SIL Open Font License 1.1.

LEGAL
Readings are for informational purposes only. Wellface is not a medical device and is not meant to diagnose, treat or monitor any condition.
Garmin, Forerunner, Body Battery, Garmin Connect and Connect IQ are trademarks of Garmin Ltd. or its subsidiaries. Wellface is an independent project and is not affiliated with, endorsed by or sponsored by Garmin.
```

## What's New

```text
First public release, for the Forerunner 265.
• Body Battery pool behind a 24-hour clock, with steps and weekly intensity-minute goal arcs, heart rate, stress and watch battery.
• Press and hold a reading to open the watch's own detail screen.
• Always On shows a dim time and date only, shifting one pixel a minute.
• Mint color theme.
```

## Form answers

| Field | Answer |
|---|---|
| Category | Digital (watch faces have no subcategory) |
| Collects user data / privacy policy | No. The face asks only for `ComplicationSubscriber` and `UserProfile` (`manifest.xml`) and makes no network requests (`SECURITY.md`) |
| ANT+ / extra hardware / companion app | No |
| Regional limits | No |
| Supported devices | Forerunner 265 only |
| On-device icons | No |
| App Migration | No (off) |
| Monetization | No (free) |
| Source code URL | `https://github.com/fugo101/wellface` |
| Contact email | A non-personal project address. Type it into the form only; it is never written in the repo (Q46, Q77) |
| Language | English |

## Images

Upload these files from `docs/images/store/` in this order. `scripts/export-store-art.sh` exports them from `design/wellface-2/generate.py` (Q77).

| Order | Form slot | File | Size |
|---|---|---|---|
| 1 | Cover (500×500, under 300 KB) | `docs/images/store/cover.png` | 51 KB |
| 2 | Hero (1440×720, up to 2048 KB) | `docs/images/store/hero.png` | 109 KB |
| 3 | Screen image 1 (under 150 KB) | `docs/images/store/screen-1-face.png` | 87 KB |
| 4 | Screen image 2 | `docs/images/store/screen-2-anatomy.png` | 98 KB |
| 5 | Screen image 3 | `docs/images/store/screen-3-always-on.png` | 96 KB |
| 6 | Screen image 4 | `docs/images/store/screen-4-press-and-hold.png` | 109 KB |
| 7 | Screen image 5 | `docs/images/store/screen-5-states.png` | 102 KB |

## Checks

Counted with Python `len` on the text inside the fenced blocks, with LF newlines and no trailing newline.

| Field | Characters | Limit |
|---|---|---|
| Title | 8 | 50 |
| Description | 3872 (3922 if the form counts CRLF) | 4000 |
| Description, first paragraph | 346 | about 400 are shown before "More" |
| What's New | 336 (340 with CRLF) | 4000 |

- The first paragraph ends before the web listing's cut at about 400 characters, so the pitch and the privacy line always show. The cut falls inside the first WHAT YOU SEE bullet.
- The only non-ASCII character is `•`. No email address appears. "Garmin" is not in the title.
- Both URLs returned HTTP 200 on 2026-12-19 (guideline 2a). Test them again before each upload.
- The permission labels were copied from the beta listing (2026-12-19). The label "Garmin Connect" is written without the ™ sign. Check the wording against the live listing before upload.
