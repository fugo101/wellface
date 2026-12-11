# Per-size overrides

One file per generated screen size, `round-<W>x<H>.toml`, read by `tools/layoutgen/generate.py` when it derives `source-round-<W>x<H>/Layout.mc` from the master (decisions M7, M13). Overrides fix what scaling gets wrong for that size, such as text that no longer fits. One entry per value, each with its reason; the reasons are copied into the generated file's header. The 416x416 master is never overridden (M2): change `source-round-416x416/Layout.mc` itself.

```toml
[layout]
BATTERY_INSET = { value = 23, reason = "..." }

[fonts]
NumberMedium = { value = 22, reason = "..." }
```

- `[layout]` sets a literal constant of the master by name. A formula cannot be overridden: override its inputs. Arrays, `SCREEN_WIDTH` and `SCREEN_HEIGHT` cannot be overridden either.
- `[fonts]` sets a V1 font's pixel size by role: `V1Time`, `Date`, `NumberLarge`, `NumberMedium`, `NumberSmall`, `NumberXSmall`, `Goal` (`tools/fontgen/roles.py`). Override the icons' `ICON_SIZE` and the Wellface 2 sizes `TIME_SIZE`, `BB_SIZE`, `TEXT_SIZE` and `SMALL_SIZE` in `[layout]`.
- Each entry is a table with exactly `value` (an integer; `true` and `false` are not) and `reason` (one non-empty line). A font size is 1 px or more.
- An override equal to the value scaling already gives is stale and fails: remove it.
- Any other table or key, an unknown constant or role, and an override file for 416x416 fail too, with a message that names the file and the key.

After a change, run `scripts/gen-size.sh <W>x<H>` and commit the override file with everything it regenerates. See `docs/build.md` › Screen sizes.
