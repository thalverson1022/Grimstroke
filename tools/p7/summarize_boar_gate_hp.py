"""Audit paired Boarceratops trials and report the earned early-gate outcomes."""

import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import statistics


PROFILES = {"prior": (100000, 60), "hp_only": (118750, 60), "live": (100000, 220), "higher_hp": (118750, 220)}


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def metrics(rows):
    wins = [row["clear_ms"] for row in rows if row["win"]]
    losses = [row["damage"] for row in rows if not row["win"]]
    return {"attempts": len(rows), "wins": len(wins),
            "median_clear_seconds": round(statistics.median(wins) / 1000, 2) if wins else None,
            "median_damage_on_losses": round(statistics.median(losses)) if losses else None}


def check_receipt(receipt, raw, kind, gold):
    if not receipt:
        assert kind == "none"
        return
    assert receipt["rarity"] in ({"Basic", "Master"} if kind == "common" else {"Epic"})
    assert receipt["cost"] <= gold + receipt.get("sale_credit", 0)
    if receipt["source"] == "stock":
        offer, = [row for row in raw["town_potion_offers"] if row["offer_id"] == receipt["offer_id"]]
        assert not offer["sold"] and (offer["id"], offer["rarity"]) == (receipt["id"], receipt["rarity"])
    else:
        assert any(item["instance_id"] == receipt["instance_id"] for item in raw["carried_potions"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    args = parser.parse_args()
    aggregate = defaultdict(list)
    records = {}
    folders = sorted(path for path in args.report.iterdir() if path.is_dir())
    assert len(folders) == 14
    for folder in folders:
        assert read(folder / "summary.json")["pass"], folder
        gate = read(folder / "boar_gate.json")
        source = Path((folder / "source_path.txt").read_text(encoding="utf-8"))
        raw = read(source)
        assert gate["source_sha256"] == hashlib.sha256(source.read_bytes()).hexdigest()
        assert (gate["points"], gate["completed"], gate["gold"]) == (
            raw["build"]["earned_talent_points"], raw["completed_contract_count"], raw["gold"])
        assert (gate["completed"], gate["points"]) in ((8, 30), (9, 33))
        assert len(set(gate["holdout"])) == 20 and set(gate["holdout"]).isdisjoint(gate["calibration"])
        assert set(gate["profiles"]) == PROFILES.keys()
        thief = gate["primary"] == "thief" or gate["secondary"] == "tree.thief"
        for name, receipt in gate["receipts"].items():
            check_receipt(receipt, raw, name, gate["gold"])
        outcomes = {}
        for name, (hp, flat) in PROFILES.items():
            profile = gate["profiles"][name]
            assert (profile["hp"], profile["block"], profile["absorb"]) == (hp, flat, flat)
            assert set(profile["outcomes"]) == set(gate["receipts"])
            outcomes[name] = {}
            for kind, rows in profile["outcomes"].items():
                assert [row["seed"] for row in rows] == gate["holdout"]
                assert all(row["win"] == (row["damage"] >= hp) == (row["clear_ms"] is not None) for row in rows)
                for group in {"thief" if thief else "non_thief", gate["primary"]}:
                    aggregate[(gate["points"], name, kind, group)].extend(rows)
                outcomes[name][kind] = metrics(rows)
        for kind in gate["receipts"]:
            for a, b in (("prior", "hp_only"), ("live", "higher_hp")):
                assert all(not y["win"] or (x["win"] and y["clear_ms"] >= x["clear_ms"])
                           for x, y in zip(gate["profiles"][a]["outcomes"][kind],
                                           gate["profiles"][b]["outcomes"][kind], strict=True))
        records[folder.name] = {key: gate[key] for key in ("primary", "secondary", "points", "equipped", "macro", "receipts")}
        records[folder.name]["profiles"] = outcomes
    grouped = {"/".join(map(str, key)): metrics(rows) for key, rows in sorted(aggregate.items())}
    (args.report / "comparison.json").write_text(json.dumps({"profiles": records, "groups": grouped}, indent=2) + "\n", encoding="utf-8")
    for name, row in grouped.items():
        if name.endswith(("/non_thief", "/thief")):
            print(name, row)


if __name__ == "__main__":
    main()
