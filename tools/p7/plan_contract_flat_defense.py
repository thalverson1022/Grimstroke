"""Summarize live defense rolls and select native encounters for paired trials."""

import argparse
import json
from pathlib import Path
import statistics


BANDS = {
    "c10": (range(10, 11), (120, 250), "middle"),
    "c15_18": (range(15, 19), (180, 350), "late"),
    "c25_30": (range(25, 31), (250, 500), "ultra_late"),
}


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("census", type=Path)
    parser.add_argument("road_comparison", type=Path, help="Prior Middle/Late Boarceratops macros")
    args = parser.parse_args()
    census = read(args.census / "contract_flat_census.json")
    assert read(args.census / "summary.json")["pass"]
    cues = read(args.road_comparison)
    plan = {"bands": {}, "macros": {key: row["fixed_macro_ids"] for key, row in cues.items()}}
    for band, (levels, tested_values, bracket) in BANDS.items():
        cases = []
        for role in ("elite", "boss"):
            rows = [r for r in census["encounters"] if r["level"] in levels and r["role"] == role]
            for axis in ("block", "absorb"):
                positive = [row for row in rows if row[axis] > 0]
                values = [row[axis] for row in positive]
                median = statistics.median(values)
                opposite = "block" if axis == "absorb" else "absorb"
                selected = min(positive, key=lambda row: (abs(row[axis] - median), row[opposite],
                                                          row["route"] != "medium", row["level"], row["seed"], row["node"]))
                assert tested_values[0] > selected[axis]
                case = {**selected, "axis": axis, "values": tested_values,
                        "id": f"{role}_{axis}", "positive": len(positive), "sampled": len(rows),
                        "roll_min": min(values), "roll_median": median, "roll_max": max(values)}
                cases.append(case)
                print(band, role, axis, f"{len(positive)}/{len(rows)}", f"{min(values)}/{median}/{max(values)}",
                      f"selected C{selected['level']} {selected['name']} ({selected[axis]})")
        plan["bands"][band] = {"bracket": bracket, "cases": cases}
    (args.census / "counterplay_plan.json").write_text(json.dumps(plan, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
