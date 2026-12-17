"""Summarize explicitly selected M8 native journey reports and diagnostic branches."""

import argparse
from collections import Counter
import hashlib
import json
import math
from pathlib import Path
import re
from statistics import median


REPORT_NAME = re.compile(r"\d+_(assassin|bladedancer|shadow|thief)_(ordinary|competent|optimized)\.json")
CHECKPOINTS = (0, 1, 2, 3, 5, 8, 9, 10, 13, 15, 18, 20, 25, 30)
ROAD_CHECKPOINTS = (8, 10, 15, 18)
PRIMARIES = ("assassin", "bladedancer", "shadow", "thief")
POLICIES = ("ordinary", "competent", "optimized")
TRANSITIONAL_TIERS = ("BASIC", "MASTER")
BLUE_WHITE_TIERS = ("MASTER", "EPIC")
DEMONIC_TIERS = ("CURSED", "CHAOS")
EQUIPMENT_SLOTS = 7


def distribution(values):
    values = sorted(values)
    if not values:
        return {"n": 0}

    def quantile(probability):
        index = (len(values) - 1) * probability
        low = math.floor(index)
        high = math.ceil(index)
        return values[low] + (index - low) * (values[high] - values[low])
    return {
        "n": len(values), "min": values[0], "p25": quantile(0.25),
        "median": median(values), "p75": quantile(0.75), "max": values[-1],
    }


def proportion(successes, trials):
    row = {"successes": successes, "trials": trials}
    if not trials:
        return row
    ratio = successes / trials
    z = 1.959963984540054
    denominator = 1 + z * z / trials
    center = (ratio + z * z / (2 * trials)) / denominator
    half_width = z * math.sqrt(ratio * (1 - ratio) / trials + z * z / (4 * trials * trials)) / denominator
    return row | {"rate": ratio, "wilson95": [max(0.0, center - half_width), min(1.0, center + half_width)]}


def load_reports(sources):
    cases = {}
    for source in sources:
        paths = sorted(source.rglob("*.json")) if source.is_dir() else [source]
        found = [path for path in paths if REPORT_NAME.fullmatch(path.name)]
        if not found:
            raise ValueError(f"No journey reports in {source}")
        for path in found:
            report = json.loads(path.read_text(encoding="utf-8"))
            key = (report["seed"], report["primary"], report["policy"])
            if f"{key[0]}_{key[1]}_{key[2]}.json" != path.name:
                raise ValueError(f"Journey filename and report identity differ at {path}")
            if key in cases:
                raise ValueError(f"Repeated journey {key} at {path} and {cases[key]['source']}")
            report["source"] = str(path)
            cases[key] = report
    return [cases[key] for key in sorted(cases)]


def checkpoint_metrics(rows, unidentified_purchases):
    if not rows:
        return {"n": 0}
    gear = [item for row in rows for item in row["equipped"]]
    result = {
        "n": len(rows),
        "wallet": distribution(row["wallet"] for row in rows),
        "lives": distribution(row["lives"] for row in rows),
        "points": distribution(row["points"] for row in rows),
        "spent_points": distribution(row["spent_points"] for row in rows),
        "max_points": proportion(sum(row["points"] == 45 for row in rows), len(rows)),
        "equipped_slots": distribution(len(row["equipped"]) for row in rows),
        "empty_slots": distribution(EQUIPMENT_SLOTS - len(row["equipped"]) for row in rows),
        "equipped_rarities": dict(Counter(item["tier"] for item in gear)),
        "legendary_equipped": distribution(
            sum(item["tier"] == "LEGENDARY" for item in row["equipped"]) for row in rows),
        "unique_equipped": distribution(
            sum(item["tier"] == "UNIQUE" for item in row["equipped"]) for row in rows),
        "unique_or_legendary_equipped": distribution(
            sum(item["tier"] in ("LEGENDARY", "UNIQUE") for item in row["equipped"]) for row in rows),
        "unidentified_shop_purchases": sum(unidentified_purchases),
        "unidentified_shop_purchases_by_journey": distribution(unidentified_purchases),
        "potions_in_belt": distribution(len(row["potions"]) for row in rows),
        "native_seconds": distribution(row["native_seconds"] for row in rows),
        "prior_losses": distribution(row["losses"] for row in rows),
        "stats": {
            label: distribution(row["stats"][label] for row in rows)
            for label in ("gold_reward_multiplier", "magic_find", "shop_discount", "physical_multiplier",
                          "elemental_multiplier", "poison_tick_damage", "crit_chance", "attack_speed")
        },
        "income": amounts(rows, "income"),
        "spending": amounts(rows, "spending"),
    }
    for label, tiers in (("basic_master", TRANSITIONAL_TIERS), ("master_epic", BLUE_WHITE_TIERS),
                         ("cursed_chaos", DEMONIC_TIERS)):
        result[f"{label}_share"] = proportion(sum(item["tier"] in tiers for item in gear), len(gear))
        shares = [sum(item["tier"] in tiers for item in row["equipped"]) / len(row["equipped"])
                  for row in rows if row["equipped"]]
        result[f"{label}_share_by_journey"] = distribution(shares)
        if label == "master_epic":
            result["mostly_master_epic"] = proportion(sum(share > 0.5 for share in shares), len(shares))
    return result


def unidentified_shop_purchases(events, before_checkpoint=None):
    # The frozen Shop marks every Chaos offer unidentified before purchase.
    # Earlier report revisions omit the explicit flag, so tier recovers it.
    return sum(
        event.get("purchase", {}).get("unidentified", False) or event.get("purchase", {}).get("tier") == "CHAOS"
        for event in events if event["kind"] == "purchase" and event["category"] == "gear"
        and (before_checkpoint is None or event["completed_contracts"] < before_checkpoint)
    )


def amounts(rows, category):
    keys = sorted({key for row in rows for key in row.get(category, {})})
    direction = -1 if category == "spending" else 1
    return {key: distribution(direction * row.get(category, {}).get(key, 0) for row in rows) for key in keys}


def fight_metrics(cases, match):
    attempts = 0
    fights = []
    journey_margins = []
    for report in cases:
        rows = [fight for fight in report["fights"] if fight["valid"] and match(fight)]
        if rows:
            attacks = [fight for fight in rows if fight["retry"] == 0]
            fights.extend(attacks)
            attempts += len(rows)
            margins = [fight["net_health_loss"] / fight["max_hp"] for fight in attacks if fight["max_hp"] > 0]
            if margins:
                journey_margins.append(median(margins))
    return {
        "journeys": len(journey_margins), "total_attempts": attempts,
        "first_attempt_wins": proportion(sum(fight["won"] for fight in fights), len(fights)),
        "net_damage_over_hp_journey_median": distribution(journey_margins),
        "first_attempt_enemy_hp": distribution(fight["max_hp"] for fight in fights),
        "first_attempt_seconds": distribution(fight["seconds"] for fight in fights),
    }


def acquired_rarities(report):
    """Earliest visible acquisition or ownership evidence per item in the main journey."""
    items = {}

    def count(item, contract, source):
        identity = item.get("instance_id")
        if not identity:
            return
        previous = items.get(identity)
        if previous is None or contract < previous["contract"]:
            items[identity] = {"tier": item["tier"], "contract": contract, "source": source}

    for event in report["events"]:
        if event["kind"] == "reward_gear" and event["chosen"]:
            count(event["chosen"], event["contract"], "fight reward")
        if event["kind"] == "purchase" and event["category"] == "gear":
            count(event["purchase"], event["completed_contracts"], "town purchase")
    for fight in report["fights"]:
        for item in fight.get("gear_after_reward", []):
            count(item, fight["contract"], "equipped after reward")
    for checkpoint in report["checkpoints"]:
        for item in checkpoint["equipped"] + checkpoint["inventory"]:
            count(item, checkpoint["completed_contracts"], "checkpoint ownership")
    return items.values()


def rarity_metrics(cases):
    acquisitions = [list(acquired_rarities(report)) for report in cases]
    first_by_tier = {}
    for tier in sorted({item["tier"] for items in acquisitions for item in items}):
        first = [min(item["contract"] for item in items if item["tier"] == tier)
                 for items in acquisitions if any(item["tier"] == tier for item in items)]
        first_by_tier[tier] = {
            "acquired": proportion(len(first), len(cases)),
            "first_observed_contract_if_acquired": distribution(first),
        }
    legendary_before_c10 = [sum(item["tier"] == "LEGENDARY" and item["contract"] < 10 for item in items)
                            for items in acquisitions]
    return {
        "first_by_tier": first_by_tier,
        "legendary_observed_before_c10": proportion(sum(count > 0 for count in legendary_before_c10), len(cases)),
        "multiple_legendary_observed_before_c10": proportion(sum(count > 1 for count in legendary_before_c10), len(cases)),
    }


def road_metrics(cases):
    results = {}
    for count in ROAD_CHECKPOINTS:
        cohort = [branch for report in cases for branch in report["road"]
                  if branch["source_completed_contracts"] == count]
        for route in ("hermit", "ridge"):
            for services in (False, True):
                road = [branch for branch in cohort
                        if branch["route"] == route and branch.get("town_services_enabled", False) == services]
                if not road:
                    continue
                valid = [branch for branch in road if branch["outcome"] != "internal_error"]
                failures = Counter(branch["fights"][-1]["node"] for branch in valid
                                   if branch["outcome"] != "conquered" and branch["fights"])
                victories = sum(branch["outcome"] == "conquered" for branch in valid)
                opening_fights = [branch["fights"][0] for branch in valid if branch["fights"]]
                label = f"C{count}/{route}/" + ("services" if services else "usual preparation")
                results[label] = {
                    "conquered": proportion(victories, len(valid)), "internal_errors": len(road) - len(valid),
                    "terminal_failure_encounters": dict(failures),
                    "departure_lives": distribution(branch.get("departure", branch["initial"])["lives"] for branch in valid),
                    "remaining_lives": distribution(branch["final"]["lives"] for branch in valid),
                    "native_seconds": distribution(branch["native_seconds"] for branch in valid),
                    "potions_used": distribution(sum(len(fight["potions"]) for fight in branch["fights"]) for branch in valid),
                    "unidentified_shop_purchases": sum(unidentified_shop_purchases(branch["events"]) for branch in valid),
                    "losses": distribution(branch["losses"] for branch in valid),
                    "opening_first_attempt_wins": proportion(sum(row["won"] for row in opening_fights), len(opening_fights)),
                    "opening_net_damage_over_hp": distribution(row["net_health_loss"] / row["max_hp"]
                                                               for row in opening_fights if row["max_hp"] > 0),
                    "finale_reached": proportion(sum(any(fight["node"] == "finale" for fight in branch["fights"])
                                                        for branch in valid), len(valid)),
                    "spending": amounts(valid, "spending"),
                    "income": amounts(valid, "income"),
                }
    return results


def control_metrics(cases):
    outcome_counts = {}
    route_pairs = []
    economic_pairs = []
    for report in cases:
        by_checkpoint = {}
        for branch in report.get("controls", []):
            count = branch["source_completed_contracts"]
            by_checkpoint.setdefault(count, {})[branch["kind"]] = branch
            outcome_counts.setdefault(branch["kind"], Counter())[branch["outcome"]] += 1
        for branches in by_checkpoint.values():
            low = branches.get("pressure_low")
            if low is None or low["outcome"] == "internal_error":
                continue
            high = branches.get("pressure_high")
            if high and high["outcome"] != "internal_error":
                low_route = tuple(event["chosen"] for event in low["events"] if event["kind"] == "route_choice")
                high_route = tuple(event["chosen"] for event in high["events"] if event["kind"] == "route_choice")
                if low_route != high_route:
                    route_pairs.append((low, high))
            economic = branches.get("economic_swap")
            if economic and economic["outcome"] not in ("no_owned_economic_upgrade", "internal_error"):
                economic_pairs.append((low, economic))

    def compare(pairs):
        return {
            "pairs": len(pairs),
            "fight_reward_delta": distribution(second["income"]["fight_reward"] - first["income"]["fight_reward"]
                                               for first, second in pairs),
            "theft_delta": distribution(second["income"]["theft"] - first["income"]["theft"]
                                        for first, second in pairs),
            "native_seconds_delta": distribution(second["native_seconds"] - first["native_seconds"]
                                                  for first, second in pairs),
            "losses_delta": distribution(second["losses"] - first["losses"] for first, second in pairs),
            "completed_first_only": sum(first["outcome"] == "completed" and second["outcome"] != "completed"
                                        for first, second in pairs),
            "completed_second_only": sum(second["outcome"] == "completed" and first["outcome"] != "completed"
                                         for first, second in pairs),
        }

    economic = compare(economic_pairs)
    economic["stat_deltas"] = {
        key: distribution(second["initial"]["stats"][key] - first["initial"]["stats"][key]
                          for first, second in economic_pairs)
        for key in ("gold_reward_multiplier", "magic_find", "shop_discount")
    }
    economic["matched_gear_price_delta"] = distribution(
        cost - first["shop_prices"]["gear"][item]
        for first, second in economic_pairs for item, cost in second["shop_prices"]["gear"].items()
        if item in first["shop_prices"]["gear"]
    )
    economic["matched_potion_price_delta"] = distribution(
        cost - first["shop_prices"]["potions"][item]
        for first, second in economic_pairs for item, cost in second["shop_prices"]["potions"].items()
        if item in first["shop_prices"]["potions"]
    )
    return {
        "outcomes": {kind: dict(counts) for kind, counts in outcome_counts.items()},
        "high_minus_low": compare(route_pairs), "economic_minus_power": economic,
    }


def account_for(cases):
    discrepancies = []
    for report in cases:
        series = [("main", report)]
        series.extend((f"road/C{branch['source_completed_contracts']}/{branch['route']}", branch)
                      for branch in report["road"])
        series.extend((f"control/C{branch['source_completed_contracts']}/{branch['kind']}", branch)
                      for branch in report.get("controls", []))
        for label, branch in series:
            initial_gold = branch.get("initial", {}).get("wallet", 0)
            expected = initial_gold + sum(branch["income"].values()) + sum(branch["spending"].values())
            native = sum(fight["seconds"] for fight in branch["fights"] if fight["valid"])
            legal = []
            earned = branch.get("initial", {}).get("points", 0)
            for fight in branch["fights"]:
                if fight["earned_points"] != earned:
                    legal.append(f'point budget drift at {fight["monster"]}')
                earned += fight.get("reward_points", 0)
                if "lives_after" in fight and fight["lives_before"] - fight["lives_after"] != int(not fight["won"]):
                    legal.append(f'life debit differs from outcome at {fight["monster"]}')
                if not 0 <= earned <= 45:
                    legal.append(f'earned points out of bounds after {fight["monster"]}')
            if earned != branch["final"]["points"]:
                legal.append("final point budget differs from settled rewards")
            for row in [branch["final"], *branch.get("checkpoints", [])]:
                if not sum(row["ranks"].values()) == row["spent_points"] <= row["points"]:
                    legal.append(f"rank total disagrees with point budget at C{row['completed_contracts']}")
                slots = [item["slot"] for item in row["equipped"]]
                ids = [item["instance_id"] for item in row["equipped"] + row["inventory"]]
                if len(set(slots)) != len(slots) or len(set(ids)) != len(ids) or "" in ids:
                    legal.append(f"duplicate slots or missing or duplicate item identities at C{row['completed_contracts']}")
            if any(value > 0 for value in branch["spending"].values()) or any(
                    value < 0 for value in branch["income"].values()):
                legal.append("ledger value has unexpected sign")
            if report.get("policy_revision", 1) == 3 and unidentified_shop_purchases(branch["events"]):
                legal.append("revision 3 purchased unidentified shop gear")
            if expected != branch["final"]["wallet"] or abs(native - branch["native_seconds"]) > 0.001 or legal:
                discrepancies.append({
                    "source": report["source"], "series": label,
                    "wallet_expected": expected, "wallet_observed": branch["final"]["wallet"],
                    "native_seconds_sum": native, "native_seconds_observed": branch["native_seconds"],
                    "legal_checks": legal,
                })
    return {"pass": not discrepancies, "discrepancies": discrepancies}


def group_metrics(reports):
    cases = [report for report in reports if report["outcome"] != "internal_error"]
    checkpoints = {}
    for count in CHECKPOINTS:
        eligible = [report for report in cases if report["max_contracts"] >= count]
        observed = [(report, row) for report in eligible for row in report["checkpoints"] if row["completed_contracts"] == count]
        rows = [row for _, row in observed]
        unidentified = [unidentified_shop_purchases(report["events"], count) for report, _ in observed]
        checkpoints[str(count)] = {"reach": proportion(len(observed), len(eligible)),
                                   **checkpoint_metrics(rows, unidentified)}
    failure_sites = Counter()
    for report in cases:
        if report["outcome"] != "adventure_failed" or not report["fights"]:
            continue
        last = report["fights"][-1]
        site = f"Tavern {last['tavern_fight']}" if last["tavern_fight"] else f"C{last['contract']}"
        failure_sites[f"{site} · {last['monster']}"] += 1
    return {
        "n": len(reports), "gameplay_journeys": len(cases), "checkpoints": checkpoints,
        "outcomes": dict(Counter(report["outcome"] for report in reports)),
        "terminal_failure_sites": dict(failure_sites),
        "final_completed_contracts": distribution(report["final"]["completed_contracts"] for report in cases),
        "final_wallet": distribution(report["final"]["wallet"] for report in cases),
        "native_seconds": distribution(report["native_seconds"] for report in cases),
        "harness_cpu_ms": distribution(report["cpu_ms"] for report in cases),
        "income": amounts(cases, "income"), "spending": amounts(cases, "spending"),
        "unidentified_shop_purchases": {
            "main": sum(unidentified_shop_purchases(report["events"]) for report in cases),
            "road": sum(unidentified_shop_purchases(branch["events"]) for report in cases for branch in report["road"]),
            "main_by_journey": distribution(unidentified_shop_purchases(report["events"]) for report in cases),
        },
        "reward_components": {
            "authored_currency": distribution(sum(row["base_reward_gold"] for row in report["fights"]
                                                   if "reward_gold" in row) for report in cases),
            "overkill_before_reward_multipliers": distribution(sum(row["overkill_gold"] for row in report["fights"]
                                                                   if "reward_gold" in row) for report in cases),
            "net_reward_modifier_currency": distribution(sum(row["reward_gold"] - row["base_reward_gold"] - row["overkill_gold"]
                                                             for row in report["fights"] if "reward_gold" in row)
                                                         for report in cases),
        },
        "tavern": {str(number): fight_metrics(cases, lambda fight: fight["tavern_fight"] == number)
                   for number in range(1, 5)},
        "contract_fights": {str(number): fight_metrics(cases, lambda fight: fight["contract"] == number)
                            for number in (1, 2, 3, 5, 8, 9, 10, 11, 13, 15, 18, 20, 25, 30)},
        "rarity": rarity_metrics(cases), "road": road_metrics(cases), "controls": control_metrics(cases),
    }


def timing_metrics(cases):
    rows = []
    for report in cases:
        series = [report, *report.get("road", []), *report.get("controls", [])]
        calibration = sum(fight.get("macro_policy_ms", 0.0)
                          for branch in series for fight in branch.get("fights", []))
        elapsed = report.get("cpu_ms", 0.0)
        rows.append({"seed": report["seed"], "primary": report["primary"],
                     "policy": report["policy"], "elapsed_ms": elapsed,
                     "calibration_ms": calibration,
                     "calibration_fraction": calibration / elapsed if elapsed else None,
                     "remaining_ms": elapsed - calibration})
    return {"scope": "The raw cpu_ms field is monotonic elapsed harness time, not process CPU time. "
                     "Calibration is repeated model search. Remaining time combines native attempts, "
                     "transactions, preparation and output; neither quantity measures player time.",
            "cases": rows}


def summarize(cases):
    groups = {"all": group_metrics(cases)}
    for primary in PRIMARIES:
        selected = [report for report in cases if report["primary"] == primary]
        if selected:
            groups[primary] = group_metrics(selected)
    for policy in POLICIES:
        selected = [report for report in cases if report["policy"] == policy]
        if selected:
            groups[policy] = group_metrics(selected)
        for primary in PRIMARIES:
            cell = [report for report in selected if report["primary"] == primary]
            if cell:
                groups[f"{policy}/{primary}"] = group_metrics(cell)
    return {
        "journeys": len(cases), "seeds": sorted({report["seed"] for report in cases}),
        "policy_revisions": sorted({report.get("policy_revision", 1) for report in cases}),
        "sources": [report["source"] for report in cases],
        "amount_direction": {"raw_income": "signed wallet credit", "raw_spending": "signed wallet debit",
                             "summary_spending": "positive expenditure"},
        "errors": [{"source": report["source"], "errors": report["errors"],
                    "road_errors": [branch["errors"] for branch in report["road"] if branch["errors"]],
                    "control_errors": [branch["errors"] for branch in report.get("controls", []) if branch["errors"]]}
                   for report in cases if report["errors"] or any(branch["errors"]
                                                                 for branch in report["road"] + report.get("controls", []))],
        "accounting": account_for(cases), "groups": groups,
        "harness_timing": timing_metrics(cases),
    }


def compare_prefixes(cases, references):
    def without_runtime(value):
        if isinstance(value, dict):
            return {key: without_runtime(item) for key, item in value.items() if key not in ("cpu_ms", "macro_policy_ms")}
        if isinstance(value, list):
            return [without_runtime(item) for item in value]
        return value

    def identity(report):
        return report["seed"], report["primary"], report["policy"]

    by_identity = {identity(report): report for report in cases}
    comparisons = []
    for reference in references:
        key = identity(reference)
        candidate = by_identity.get(key)
        if candidate is None:
            comparisons.append({"case": key, "status": "no_matching_case"})
            continue
        if candidate.get("policy_revision", 1) != reference.get("policy_revision", 1):
            comparisons.append({"case": key, "status": "different_policy_revision"})
            continue
        compared = []
        differences = []
        for field in ("fights", "events", "checkpoints"):
            before = reference[field]
            after = candidate[field][:len(before)]
            compared.append({"field": field, "rows": len(before)})
            if without_runtime(before) != without_runtime(after):
                first = next((index for index, pair in enumerate(zip(before, after))
                              if without_runtime(pair[0]) != without_runtime(pair[1])), min(len(before), len(after)))
                differences.append({"field": field, "first_difference_at": first})
        for field, keys in (("road", ("source_completed_contracts", "route", "town_services_enabled")),
                            ("controls", ("source_completed_contracts", "kind"))):
            after = {tuple(branch.get(key) for key in keys): branch for branch in candidate.get(field, [])}
            for branch in reference.get(field, []):
                signature = tuple(branch.get(key) for key in keys)
                if signature not in after:
                    compared.append({"field": field, "branch": signature, "status": "branch_configuration_unmatched"})
                    continue
                compared.append({"field": field, "branch": signature})
                if without_runtime(branch) != without_runtime(after[signature]):
                    differences.append({"field": field, "branch": signature})
        if reference["outcome"] == "adventure_failed" or reference["max_contracts"] == candidate["max_contracts"]:
            compared.append({"field": "final"})
            if without_runtime(reference["final"]) != without_runtime(candidate["final"]):
                differences.append({"field": "final"})
        for checkpoint in reference["checkpoints"]:
            count = checkpoint["completed_contracts"]
            source = Path(reference["source"])
            target = Path(candidate["source"])
            filename = f"{source.stem}_c{count}.json"
            before_path = source.parent / "checkpoints" / filename
            after_path = target.parent / "checkpoints" / filename
            if not before_path.is_file() or not after_path.is_file():
                continue
            before_hash = hashlib.sha256(before_path.read_bytes()).hexdigest()
            after_hash = hashlib.sha256(after_path.read_bytes()).hexdigest()
            compared.append({"field": "serialized_checkpoint", "checkpoint": count,
                             "reference_sha256": before_hash, "candidate_sha256": after_hash})
            if before_hash != after_hash:
                differences.append({"field": "serialized_checkpoint", "checkpoint": count})
        comparisons.append({"case": key, "status": "different" if differences else "matched",
                            "compared": compared, "differences": differences})
    return {"matches": sum(row["status"] == "matched" for row in comparisons),
            "differences": sum(row["status"] == "different" for row in comparisons),
            "cases": comparisons}


def ratio_text(row):
    value = f"{row['successes']}/{row['trials']}"
    if row["trials"]:
        low, high = row["wilson95"]
        value += f" ({low:.0%}–{high:.0%})"
    return value


def median_text(row):
    return f"{row['median']:.1f}" if row["n"] else "—"


def median_percent(row):
    return f"{row['median']:.1%}" if row["n"] else "—"


def write_markdown(summary, path):
    all_cases = summary["groups"]["all"]
    lines = ["# M8 native Adventure journeys", "",
             f"{summary['journeys']} journeys across {len(summary['seeds'])} selected seeds. "
             f"Policy revisions measured {', '.join(map(str, summary['policy_revisions']))}.", "",
             "## Progression by primary and policy", "",
             "| Cohort | Journeys | Tavern cleared | C8 | C10 | C13 | C18 | C30 |",
             "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |"]
    for label, metrics in summary["groups"].items():
        if "/" not in label and label not in ("all", *POLICIES):
            continue
        attempts = [ratio_text(metrics["checkpoints"][str(count)]["reach"]) for count in (0, 8, 10, 13, 18, 30)]
        lines.append(f"| {label} | {metrics['n']} | " + " | ".join(attempts) + " |")
    lines.extend(["", "## Economy and gear at earned checkpoints", "",
                  "| Earned checkpoint | Journeys | Median wallet | Median combat reward | Median theft | Median gear spend | Median potion spend |",
                  "| --- | ---: | ---: | ---: | ---: | ---: | ---: |"])
    for count, checkpoint in all_cases["checkpoints"].items():
        if not checkpoint["n"]:
            continue
        income = checkpoint["income"]
        spending = checkpoint["spending"]
        lines.append(f"| C{count} | {checkpoint['n']} | {median_text(checkpoint['wallet'])} | "
                     f"{median_text(income['fight_reward'])} | {median_text(income['theft'])} | "
                     f"{median_text(spending['gear'])} | {median_text(spending['potion'])} |")
    lines.extend(["", "## Equipped gear at earned checkpoints", "",
                  "| Earned checkpoint | Journeys | Median blue/white share | Journeys mostly blue/white | Median Demonic share | Legendary/Unique total | Median empty slots | Unidentified purchases |",
                  "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |"])
    for count, checkpoint in all_cases["checkpoints"].items():
        if not checkpoint["n"]:
            continue
        rarities = checkpoint["equipped_rarities"]
        lines.append(f"| C{count} | {checkpoint['n']} | {median_percent(checkpoint['master_epic_share_by_journey'])} | "
                     f"{ratio_text(checkpoint['mostly_master_epic'])} | {median_percent(checkpoint['cursed_chaos_share_by_journey'])} | "
                     f"{rarities.get('LEGENDARY', 0)}/{rarities.get('UNIQUE', 0)} | {median_text(checkpoint['empty_slots'])} | "
                     f"{checkpoint['unidentified_shop_purchases']} |")
    lines.extend(["", "Blue and white refer to Master and Epic. Demonic includes Cursed and Chaos. Shares use occupied slots. "
                  "Unidentified purchases are cumulative through the earned checkpoint."])
    lines.extend(["", "## Tavern first attempts", "",
                  "| Fight | First-attempt wins | Median journey net damage / HP |",
                  "| --- | ---: | ---: |"])
    for label, row in all_cases["tavern"].items():
        lines.append(f"| {label} | {ratio_text(row['first_attempt_wins'])} | "
                     f"{median_text(row['net_damage_over_hp_journey_median'])} |")
    lines.extend(["", "## Contracts 9 through 11 first attempts", "",
                  "| Encounter set | First-attempt wins | Median journey net damage / HP |",
                  "| --- | ---: | ---: |"])
    for label in ("9", "10", "11"):
        row = all_cases["contract_fights"][label]
        lines.append(f"| C{label} | {ratio_text(row['first_attempt_wins'])} | "
                     f"{median_text(row['net_damage_over_hp_journey_median'])} |")
    lines.extend(["", "## Road diagnostics", "",
                  "| Earned checkpoint and route | Conquered | Finale reached | Median lives remaining | Median potions used | Median combat seconds |",
                  "| --- | ---: | ---: | ---: | ---: | ---: |"])
    for label, row in all_cases["road"].items():
        lines.append(f"| {label} | {ratio_text(row['conquered'])} | {ratio_text(row['finale_reached'])} | "
                     f"{median_text(row['remaining_lives'])} | {median_text(row['potions_used'])} | "
                     f"{median_text(row['native_seconds'])} |")
    lines.extend(["", "## Acquisition and paired controls", ""])
    rare = all_cases["rarity"]
    lines.append(f"Legendary ownership before C10 {ratio_text(rare['legendary_observed_before_c10'])}. "
                 f"Multiple Legendaries {ratio_text(rare['multiple_legendary_observed_before_c10'])}.")
    purchases = all_cases["unidentified_shop_purchases"]
    lines.append(f"Unidentified gear purchases totaled {purchases['main']} in main journeys and {purchases['road']} in Road diagnostics.")
    lines.append("")
    controls = all_cases["controls"]
    for key, name in (("high_minus_low", "Higher-pressure path minus lower-pressure path"),
                      ("economic_minus_power", "Owned economic outfit minus starting combat outfit")):
        control = controls[key]
        if control["pairs"]:
            lines.append(f"- {name} across {control['pairs']} pairs. Median reward difference "
                         f"{median_text(control['fight_reward_delta'])} gold, median theft difference "
                         f"{median_text(control['theft_delta'])} gold, median life-loss difference "
                         f"{median_text(control['losses_delta'])}.")
    if "seeded_repeatability" in summary:
        comparison = summary["seeded_repeatability"]
        lines.extend(["", "## Seeded repeatability", "",
                      f"{comparison['matches']} matched case prefixes and {comparison['differences']} differences. "
                      "The JSON identifies branch configurations that could not be paired."])
    lines.extend(["", "## Scope and uncertainty", "",
                  "- Intervals are descriptive 95% Wilson intervals. Cohorts can share seeds. Road branches share the earned parent state.",
                  "- Checkpoint economy and gear describe journeys that reached each checkpoint. Combat seconds are committed resolver time.",
                  "- Revision 3 uses displayed room roles and archetype tags, declines unidentified gear and uses displayed enemy stat precision. Macro calibration compares candidate skills on a modeled target with independent RNG.",
                  "- Rarity timing uses the first recorded acquisition or ownership for each item. Fixed items that were never equipped can first appear at a later checkpoint.",
                  "- The JSON includes failure sites, per-cohort distributions, paired route and outfit results, and wallet and native-time reconciliation.",
                  f"- Recorded {len(summary['errors'])} journeys with fixture errors and "
                  f"{len(summary['accounting']['discrepancies'])} accounting discrepancies.", ""])
    path.write_text("\n".join(lines), encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reports", type=Path, nargs="+", help="Explicit journey JSON files or final report directories")
    parser.add_argument("--output", type=Path, required=True, help="Output stem for .json and .md")
    parser.add_argument("--compare-prefix", type=Path, nargs="+", help="Separate earlier reports to compare against selected journeys")
    args = parser.parse_args()
    try:
        cases = load_reports(args.reports)
        references = load_reports(args.compare_prefix) if args.compare_prefix else []
    except (OSError, ValueError, KeyError) as error:
        parser.error(str(error))
    summary = summarize(cases)
    if references:
        summary["seeded_repeatability"] = compare_prefixes(cases, references)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.with_suffix(".json").write_text(json.dumps(summary, indent=2, allow_nan=False) + "\n", encoding="utf-8")
    write_markdown(summary, args.output.with_suffix(".md"))
    print(f"Summarized {summary['journeys']} journeys in {args.output.with_suffix('.json')}")
    return int(bool(summary["errors"]) or not summary["accounting"]["pass"]
               or summary.get("seeded_repeatability", {}).get("differences", 0) > 0)


if __name__ == "__main__":
    raise SystemExit(main())
