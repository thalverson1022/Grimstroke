"""Verify earned loadouts, paired range trials and the recorded town counterplay."""

import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import statistics


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def overall(rows, control):
    pairs = list(zip(control, rows, strict=True))
    assert all(a["seed"] == b["seed"] for a, b in pairs)
    percentages = [100 * (b["damage"] / a["damage"] - 1) for a, b in pairs if a["damage"] > 0]
    return {"attempts": len(rows), "wins": sum(r["win"] for r in rows),
            "control_wins": sum(r["win"] for r in control),
            "rescued": sum(not a["win"] and b["win"] for a, b in pairs),
            "lost": sum(a["win"] and not b["win"] for a, b in pairs),
            "median_damage_change_pct": round(statistics.median(percentages), 2) if percentages else None}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    args = parser.parse_args()
    profiles = {}
    panels = defaultdict(lambda: ([], []))
    folders = sorted(path for path in args.report.iterdir() if path.is_dir())
    assert len(folders) == 13
    for folder in folders:
        status = folder / "retry_summary.json"
        assert read(status if status.exists() else folder / "summary.json")["pass"], folder
        gate = read(folder / "gate.json")
        source = Path((folder / "source_path.txt").read_text(encoding="utf-8"))
        raw = read(source)
        assert gate["source_sha256"] == hashlib.sha256(source.read_bytes()).hexdigest()
        assert (gate["points"], gate["completed"]) == (raw["build"]["earned_talent_points"], raw["completed_contract_count"])
        replacement = gate.get("baseline_replacement", {})
        if replacement:
            assert any(item["instance_id"] == replacement["id"] for item in raw["shop_offers"])
            assert gate["gold"] == raw["gold"] - replacement["cost"] + replacement["sale_credit"]
            assert all(item["tier"] not in ("LEGENDARY", "UNIQUE") for item in gate["gear"])
        else:
            assert gate["gold"] == raw["gold"]
        assert "thief" not in gate["primary"] and "thief" not in gate["secondary"]
        assert len(gate["seeds"]) == len(set(gate["seeds"])) == 8 and set(gate["seeds"]).isdisjoint(gate["calibration"])
        if gate["band"] == "c10":
            assert (gate["completed"], gate["points"]) == (9, 33)
        for prep in gate["preparations"]:
            if prep["kind"] == "potion" and prep["source"] == "stock":
                offer, = [p for p in raw["town_potion_offers"] if p["offer_id"] == prep["offer_id"]]
                assert not offer["sold"] and (prep["id"], prep["rarity"]) == (offer["id"], offer["rarity"])
            elif prep["kind"] == "potion":
                assert any(p["instance_id"] == prep["instance_id"] for p in raw["carried_potions"])
            assert prep["cost"] <= gate["gold"] + prep.get("sale_credit", 0)
        profile = {key: gate[key] for key in ("band", "primary", "secondary", "completed", "points", "gold", "gear")}
        profile["baseline_replacement"] = replacement
        profile["source"] = source.as_posix()
        rooms = {}
        bosses_only = gate.get("bosses_only", False)
        expected_rooms = {"boss_absorb", "boss_block"}
        if not bosses_only:
            expected_rooms.update({"elite_absorb", "elite_block"})
        assert set(gate["cases"]) == expected_rooms
        for room, case in gate["cases"].items():
            assert gate["completed"] < case["level"]
            live = case["live"]
            tiers = {}
            for level, stage in case["stages"].items():
                for rows in [live, *stage["trials"].values()]:
                    assert [row["seed"] for row in rows] == gate["seeds"]
                    assert all(r["win"] == (r["damage"] >= case["hp"]) for r in rows)
                fixed = stage["trials"]["fixed"]
                affected = "starting_" + case["axis"]
                other = "absorb" if case["axis"] == "block" else "block"
                live_start = live[0][affected]
                assert live_start in (0, case["live_" + case["axis"]])
                effective = 0 if live_start == 0 else int(level)
                assert all(r[affected] == effective and r["starting_" + other] == live[0]["starting_" + other] for r in fixed)
                values = {"live": overall(live, live), "fixed": overall(fixed, live)}
                for arm, rows in stage["trials"].items():
                    if arm != "fixed": values[arm] = overall(rows, fixed)
                tiers[level] = {"results": values, "preparation": stage["preparation"], "macro": stage["macro"]}
                if not bosses_only and int(level) == max(map(int, case["stages"])):
                    for arm, rows in {"live": live, **stage["trials"]}.items():
                        target, control = panels[(gate["band"], case["role"], arm)]
                        target.extend(rows)
                        control.extend(live if arm in ("live", "fixed") else fixed)
            rooms[room] = {"name": case["name"], "level": case["level"],
                           "defense_ignored": live[0]["starting_" + case["axis"]] == 0, "stages": tiers}
        profile["rooms"] = rooms
        profiles[folder.name] = profile
    summary = {"profiles": profiles, "upper_endpoint": {"/".join(key): overall(*rows) for key, rows in sorted(panels.items())}}
    (args.report / "comparison.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    for key, row in summary["upper_endpoint"].items():
        print(key, row)


if __name__ == "__main__":
    main()
