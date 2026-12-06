"""Writes resources/levels/level_6.tres to level_10.tres from the table below.

The level files are ordinary Godot resources and can be edited in the editor afterwards; this
script only exists so the five new levels can be regenerated consistently while tuning them.
Run from the project root: python tools/make_levels.py
"""

LEVELS = [
    {
        "number": 6, "title": "The Darkening Sea", "allowed_losses": 2, "time_limit": 300,
        "darkness": 0.6, "flare_interval": 10.0, "flare_beyond_beam_only": True,
        "min_spacing": 170.0, "search_seconds": 3.0,
        "intro": "Night is falling. Past the end of your beam, only a flare shows where someone is.",
        "teaser": "Night is falling over the sea. Your beam will not reach as far.",
        "survivors": [((150, 200), 35), ((330, 470), 50), ((520, 220), 65), ((700, 520), 85), ((110, 380), 110), ((860, 180), 140)],
    },
    {
        "number": 7, "title": "Distress Signal", "allowed_losses": 2, "time_limit": 300,
        "darkness": 0.35, "flare_interval": 4.0,
        "min_spacing": 160.0, "search_seconds": 2.0,
        "intro": "Flares in every corner of the chart. The one with the least air goes first.",
        "teaser": "Distress flares across the whole chart. Who do you save first?",
        "survivors": [((130, 170), 30), ((120, 500), 40), ((420, 240), 55), ((470, 500), 70), ((640, 180), 90), ((720, 515), 115), ((280, 340), 140)],
    },
    {
        "number": 8, "title": "Race Against the Dark", "allowed_losses": 2, "time_limit": 360,
        "darkness": 0.15, "darkness_end": 0.9, "darkness_ramp_seconds": 100.0, "flare_interval": 9.0,
        "min_spacing": 150.0, "search_seconds": 3.0,
        "intro": "The dark is closing in. Every minute your beam grows shorter. Find them now.",
        "teaser": "The light is fading fast. Find them before the dark does.",
        "survivors": [((160, 260), 30), ((300, 500), 40), ((560, 200), 50), ((500, 450), 65), ((820, 190), 85), ((860, 500), 110), ((110, 430), 135)],
    },
    {
        "number": 9, "title": "The Breaking Point", "allowed_losses": 2, "time_limit": 420,
        "darkness": 0.45, "flare_interval": 8.0,
        "min_spacing": 100.0, "cluster_size": 3, "search_seconds": 3.0,
        "intro": "A ship has broken apart far out. Its people drift together in groups.",
        "teaser": "A ship has broken apart. Whole groups are in the water.",
        "survivors": [((120, 200), 35), ((150, 300), 45), ((310, 170), 55), ((110, 470), 70), ((230, 515), 85), ((420, 430), 100), ((500, 520), 120), ((420, 230), 145)],
    },
    {
        "number": 10, "title": "One Last Light", "allowed_losses": 2, "time_limit": 420,
        "darkness": 0.5, "darkness_end": 1.0, "darkness_ramp_seconds": 120.0, "flare_interval": 7.0,
        "min_spacing": 145.0, "search_seconds": 3.0, "finale": True,
        "intro": "The longest night. Keep the light burning until everyone is home.",
        "teaser": "The longest night. One last rescue.",
        "survivors": [((140, 190), 30), ((130, 500), 40), ((400, 220), 55), ((430, 480), 70), ((650, 190), 90), ((700, 520), 115), ((280, 350), 140)],
        "last_signal": [((80, 330), 45)],
    },
]


def fmt(value):
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, float):
        return ("%.2f" % value).rstrip("0").rstrip(".") if value != int(value) else "%d.0" % value
    return str(value)


def quote(text):
    return '"' + text.replace('\\', '\\\\').replace('"', '\\"') + '"'


def write(level):
    specs = [(pos, air, False) for pos, air in level["survivors"]] + [(pos, air, True) for pos, air in level.get("last_signal", [])]
    lines = ['[gd_resource type="Resource" script_class="LevelDefinition" load_steps=%d format=3]' % (3 + len(specs)), ""]
    lines += ['[ext_resource type="Script" path="res://scripts/level_definition.gd" id="1_level"]',
              '[ext_resource type="Script" path="res://scripts/survivor_spec.gd" id="2_spec"]', ""]
    for index, (pos, air, signal) in enumerate(specs, start=1):
        lines += ['[sub_resource type="Resource" id="Resource_s%d"]' % index, 'script = ExtResource("2_spec")',
                  "survivor_id = %d" % index, "position = Vector2(%d, %d)" % pos, "oxygen_seconds = %d" % air]
        if signal:
            lines.append("last_signal = true")
        lines.append("")
    subs = ", ".join('SubResource("Resource_s%d")' % i for i in range(1, len(specs) + 1))
    lines += ["[resource]", 'script = ExtResource("1_level")', "level_number = %d" % level["number"],
              "title = %s" % quote(level["title"]), 'survivors = Array[ExtResource("2_spec")]([%s])' % subs,
              "time_limit = %d" % level["time_limit"], "allowed_losses = %d" % level["allowed_losses"],
              "show_mouse_cue = false", "intro_text = %s" % quote(level["intro"]), "teaser = %s" % quote(level["teaser"])]
    if level.get("finale"):
        lines.append("finale = true")
    for key in ["darkness", "darkness_end", "darkness_ramp_seconds", "flare_interval", "flare_beyond_beam_only", "min_spacing", "cluster_size", "search_seconds"]:
        if key in level:
            lines.append("%s = %s" % (key, fmt(level[key])))
    lines += ["air_order = 1", "reward_scale = 1.5", ""]
    with open("resources/levels/level_%d.tres" % level["number"], "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(lines))


for entry in LEVELS:
    write(entry)
print("wrote %d levels" % len(LEVELS))
