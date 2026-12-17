"""Audit paired Gormac diagnostics and match forks to earned Boarceratops clears."""

import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import statistics


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def metrics(rows):
    clears = [row["clear_ms"] for row in rows if row["win"]]
    total = sum(row["damage"] for row in rows)
    return {"attempts": len(rows), "wins": len(clears),
            "median_clear_seconds": round(statistics.median(clears) / 1000, 2) if clears else None,
            "mean_damage": round(statistics.mean(row["damage"] for row in rows), 1) if rows else None,
            "poison_tick_share_pct": round(100 * sum(row["poison_tick_damage"] for row in rows) / total, 1) if total else None,
            "stunned_fights": sum(row["stuns"] > 0 for row in rows),
            "interrupted_fights": sum(row["interrupts"] > 0 for row in rows),
            "cleanses": sum(row.get("cleanses", 0) for row in rows),
            "cleansed_stacks": {key: sum(row.get("cleansed_stacks", {}).get(key, 0) for row in rows)
                                for key in ("poison", "shred", "decay")}}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    parser.add_argument("boar_report", type=Path)
    args = parser.parse_args()
    profiles = {}
    groups = defaultdict(list)
    for folder in sorted(p for p in args.report.iterdir() if (p / "source_path.txt").is_file()):
        assert read(folder / "summary.json")["pass"], folder
        run = read(folder / "gormac.json")
        source = Path((folder / "source_path.txt").read_text(encoding="utf-8"))
        assert run["source_sha256"] == hashlib.sha256(source.read_bytes()).hexdigest()
        boar = read(args.boar_report / folder.name / "boar_gate.json")
        assert run["source_sha256"] == boar["source_sha256"]
        assert len(set(run["seeds"])) == 12 and set(run["seeds"]).isdisjoint(run["calibration"])
        eligible = {row["seed"] for row in boar["profiles"]["live"]["outcomes"]["none"] if row["win"]}
        results = {}
        for profile, arms in run["results"].items():
            results[profile] = {}
            hp = 134750 if profile == "gormac_live" else run["variants"].get(profile, {}).get("hp", 150000)
            for arm, rows in arms.items():
                assert [row["seed"] for row in rows] == run["seeds"]
                assert all(row["win"] == (row["damage"] >= hp) == (row["clear_ms"] is not None) for row in rows)
                passed_boar = [row for row in rows if row["seed"] in eligible]
                results[profile][arm] = {"all": metrics(rows), "after_no_potion_boar": metrics(passed_boar)}
                for kind in {run["primary"], "all"}:
                    groups[(run["points"], kind, profile, arm, "all")].extend(rows)
                    groups[(run["points"], kind, profile, arm, "after_no_potion_boar")].extend(passed_boar)
        keys = ("primary", "secondary", "points", "completed", "gormac_macro", "ezmerelda_macro", "armor_bypass",
                "conversion", "gormac_potion", "ezmerelda_potion")
        profiles[folder.name] = {**{key: run[key] for key in keys}, "results": results}
        if "shred_cleanse_immune" in run:
            profiles[folder.name]["shred_cleanse_immune"] = run["shred_cleanse_immune"]
    assert len(profiles) == 14
    totals = {"/".join(map(str, group)): metrics(rows) for group, rows in sorted(groups.items())}
    (args.report / "comparison.json").write_text(json.dumps({"profiles": profiles, "groups": totals}, indent=2) + "\n", encoding="utf-8")
    for key, value in totals.items():
        if "/all/" in key and key.endswith("/after_no_potion_boar"):
            print(key, value)


if __name__ == "__main__":
    main()
