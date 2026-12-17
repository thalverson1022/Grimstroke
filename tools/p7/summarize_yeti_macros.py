"""Audit fixed earned setups and summarize Yeti basic versus smart macros."""

import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import statistics


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def metrics(basic, smart):
    assert [r["seed"] for r in basic] == [r["seed"] for r in smart]
    if not basic:
        return {"attempts": 0}
    a, b = (statistics.mean(r["dps"] for r in arm) for arm in (basic, smart))
    clear = [[row["clear_ms"] for row in arm if row["clear_ms"] is not None] for arm in (basic, smart)]
    return {"attempts": len(basic), "basic_dps": round(a, 1), "smart_dps": round(b, 1),
            "dps_gain_pct": round(100 * (b / a - 1), 2) if a else None,
            "basic_clears": len(clear[0]), "smart_clears": len(clear[1]),
            "basic_median_clear_seconds": round(statistics.median(clear[0]) / 1000, 2) if clear[0] else None,
            "smart_median_clear_seconds": round(statistics.median(clear[1]) / 1000, 2) if clear[1] else None,
            "paired_dps_gains": sum(t["dps"] > r["dps"] for r, t in zip(basic, smart, strict=True))}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    parser.add_argument("boar", type=Path)
    parser.add_argument("fork", type=Path)
    parser.add_argument("ezmerelda", type=Path)
    args = parser.parse_args()
    profiles = {}
    groups = defaultdict(lambda: ([], []))
    for folder in sorted(p for p in args.report.iterdir() if (p / "source_path.txt").is_file()):
        assert read(folder / "summary.json")["pass"], folder
        d = read(folder / "yeti.json")
        source = Path((folder / "source_path.txt").read_text(encoding="utf-8"))
        boar = read(args.boar / folder.name / "boar_gate.json")
        forks = read(args.fork / folder.name / "gormac.json")
        ez = read(args.ezmerelda / folder.name / "absorb_comparison.json")
        assert d["source_sha256"] == hashlib.sha256(source.read_bytes()).hexdigest()
        assert all(x["source_sha256"] == d["source_sha256"] for x in (boar, forks, ez))
        assert d["seeds"] == forks["seeds"] == ez["seeds"] and len(set(d["seeds"])) == 12
        assert set(d["seeds"]).isdisjoint([d["screen_seed"], *d["calibration"]])
        assert d["basic"]["ids"] == ez["basic_requested_ids"]
        basic, smart = (d[key]["trials"] for key in ("basic", "smart"))
        for arm in (basic, smart):
            assert [r["seed"] for r in arm] == d["seeds"]
            for r in arm:
                assert (r["clear_ms"] is not None) == (r["full_damage"] >= 150000)
                assert r["clear_ms"] is None or 0 <= r["clear_ms"] <= 60000
        boar_seeds = {v["seed"] for v in boar["profiles"]["live"]["outcomes"]["none"] if v["win"]}
        gormac_seeds = {v["seed"] for v in forks["results"]["gormac_live"]["none"] if v["win"]}
        ez_seeds = {v["seed"] for v in ez["profiles"]["higher_absorb_lower_hp"]["smart"] if v["win"]}
        eligible = boar_seeds & (gormac_seeds | ez_seeds)
        selections = {"all": (basic, smart), "after_fork": tuple([r for r in arm if r["seed"] in eligible] for arm in (basic, smart))}
        profiles[folder.name] = {key: d[key] for key in ("primary", "secondary", "completed", "points", "candidates", "finalists")}
        profiles[folder.name]["basic_macro"] = d["basic"]["names"]
        profiles[folder.name]["smart_macro"] = d["smart"]["names"]
        profiles[folder.name]["smart_ids"] = d["smart"]["ids"]
        for scope, arms in selections.items():
            profiles[folder.name][scope] = metrics(*arms)
            for primary in ("all", d["primary"]):
                bucket = groups[(d["points"], primary, scope)]
                bucket[0].extend(arms[0])
                bucket[1].extend(arms[1])
    assert len(profiles) == 14
    totals = {"/".join(map(str, key)): metrics(*rows) for key, rows in sorted(groups.items())}
    (args.report / "comparison.json").write_text(json.dumps({"profiles": profiles, "groups": totals}, indent=2) + "\n", encoding="utf-8")
    for key, row in totals.items():
        print(key, row)


if __name__ == "__main__":
    main()
