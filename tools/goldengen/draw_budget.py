"""Apply the named renderer rules in README.md to the design's draw calls."""

from collections import Counter

TIERS = ("static", "minute", "second")


def move_lit_ticks(tiers, calls):
    ticks = calls.get("lit-tick", [])
    if any(op != "drawLine" for op in ticks):
        raise ValueError("lit-tick: expected lines")
    tiers["minute"] -= len(ticks)
    tiers["static"] += len(ticks)


def clear_background(tiers, calls, awake):
    if awake:
        tiers["static"] += 1
    elif calls.get("aod-background") != ["fillRectangle"]:
        raise ValueError("AOD: expected one background fill to replace with clear")


# Each icon role (and valid design primitive signature) becomes one drawText.
# Goal icons are absent when the goal is missing or nonpositive.
ICON_RULES = {
    "steps-icon": ("minute", ({}, {"fillCircle": 2, "fillRoundedRectangle": 2})),
    "im-icon": ("minute", ({}, {"drawLine": 4})),
    "bb-bolt": ("minute", ({"fillPolygon": 1},)),
    "stress-icon": ("minute", ({"drawLine": 1}, {"drawLine": 12})),
    "hr-icon": ("second", ({"fillCircle": 2, "fillPolygon": 1},)),
}


def reduce_icon(tiers, calls, role):
    tier, signatures = ICON_RULES[role]
    paints = calls.get(role, [])
    if Counter(paints) not in signatures:
        raise ValueError(f"{role}: unexpected icon paints {paints}")
    if paints:
        tiers[tier] -= len(paints) - 1


def reduce_battery_outline(tiers, calls):
    if calls.get("battery", [])[:2] != ["drawRoundedRectangle", "fillRectangle"]:
        raise ValueError("battery: expected outline and nub before fill and label")
    tiers["minute"] -= 1


def check_text_calls(calls):
    for role in ("time", "weekday", "date"):
        if calls.get(role) != ["drawText"]:
            raise ValueError(f"{role}: expected one drawText")


def check_clip_and_copies(calls):
    if calls.get("pool", []) not in ([], ["setClip", "fillCircle", "setClip"]):
        raise ValueError("pool: expected clip, fill and clip restoration")
    if any(op == "drawBitmap" for paints in calls.values() for op in paints):
        raise ValueError("buffer copies must be accounted for outside the draw budget")


def adjusted(raw, calls, awake):
    tiers = {tier: raw[tier]["total"] for tier in TIERS}
    check_text_calls(calls)
    check_clip_and_copies(calls)
    clear_background(tiers, calls, awake)
    if awake:
        move_lit_ticks(tiers, calls)
        for role in ICON_RULES:
            reduce_icon(tiers, calls, role)
        reduce_battery_outline(tiers, calls)
    return tuple(tiers[tier] for tier in TIERS)
