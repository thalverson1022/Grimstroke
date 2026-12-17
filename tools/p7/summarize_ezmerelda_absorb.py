"""Audit fixed basic/smart Ezmerelda trials and report their paired outcomes."""

import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import statistics


PROFILES = {"live": (150000, 100), "lower_hp": (139750, 100),
            "higher_absorb": (150000, 250), "higher_absorb_lower_hp": (139750, 250)}


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def summarize(rows):
    times = [row["clear_ms"] for row in rows if row["win"]]
    return {"attempts": len(rows), "wins": len(times),
            "median_clear_seconds": round(statistics.median(times) / 1000, 2) if times else None,
            "mean_damage_on_losses": round(statistics.mean(r["damage"] for r in rows if not r["win"]))
            if len(times) < len(rows) else None}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    parser.add_argument("fork", type=Path)
    parser.add_argument("boar", type=Path)
    args = parser.parse_args()
    details = {}
    grouped = defaultdict(list)
    folders = sorted(p for p in args.report.iterdir() if p.is_dir())
    assert len(folders) == 14
    for folder in folders:
        assert read(folder / "summary.json")["pass"], folder
        result = read(folder / "absorb_comparison.json")
        previous = read(args.fork / folder.name / "gormac.json")
        source = Path((folder / "source_path.txt").read_text(encoding="utf-8"))
        assert result["source_sha256"] == previous["source_sha256"] == hashlib.sha256(source.read_bytes()).hexdigest()
        assert result["seeds"] == previous["seeds"] and len(set(result["seeds"])) == 12
        assert result["prior_reproduced"] and result["smart_names"] == previous["ezmerelda_macro"]
        boar = read(args.boar / folder.name / "boar_gate.json")
        eligible = {row["seed"] for row in boar["profiles"]["live"]["outcomes"]["none"] if row["win"]}
        assert set(result["profiles"]) == PROFILES.keys()
        cases = {}
        for key, (hp, absorb) in PROFILES.items():
            case = result["profiles"][key]
            assert (case["hp"], case["absorb"]) == (hp, absorb)
            if key in ("live", "lower_hp"):
                reference = "live" if key == "live" else "hp_139750"
                assert case["smart"] == previous["results"][reference]["none"]
            cases[key] = {}
            for kind in ("basic", "smart"):
                rows = case[kind]
                assert [row["seed"] for row in rows] == result["seeds"]
                assert all(row["win"] == (row["damage"] >= hp) == (row["clear_ms"] is not None) for row in rows)
                surviving = [row for row in rows if row["seed"] in eligible]
                cases[key][kind] = {"all": summarize(rows), "after_boar": summarize(surviving)}
                for group in ("all", result["primary"]):
                    grouped[(result["points"], group, key, kind, "all")].extend(rows)
                    grouped[(result["points"], group, key, kind, "after_boar")].extend(surviving)
        details[folder.name] = {key: result[key] for key in (
            "primary", "secondary", "points", "basic_requested_ids", "basic_active_ids", "basic_names", "smart_ids", "smart_names")}
        details[folder.name]["profiles"] = cases
    aggregate = {"/".join(map(str, key)): summarize(rows) for key, rows in sorted(grouped.items())}
    (args.report / "comparison.json").write_text(json.dumps({"profiles": details, "aggregate": aggregate}, indent=2) + "\n", encoding="utf-8")
    for name, value in aggregate.items():
        if "/all/" in name and name.endswith("/after_boar"):
            print(name, value)


if __name__ == "__main__":
    main()
