"""Run M8 diagnostics against a disposable copy of the live project."""
import argparse
import importlib.util
import json
import os
from pathlib import Path
import re
import shutil
import sys
import tempfile

from m8_loot_trial import apply_loot_trial
from m8_price_trial import apply_price_trial
from m8_contract_trial import apply_contract_trial
from m8_early_trial import apply_early_trial
from m8_road_trial import apply_road_trial

ROOT = Path(__file__).resolve().parents[2]

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report")
    parser.add_argument("tests", nargs="+")
    parser.add_argument("--checkpoint", type=Path)
    parser.add_argument("--visual", action="store_true")
    parser.add_argument("--loot-trial", action="store_true", help="Apply the T5 loot candidate only in the disposable copy.")
    parser.add_argument("--price-trial", action="store_true", help="Apply the T6 price candidate only in the disposable copy.")
    parser.add_argument("--price-variant", choices=("a", "b"), default="a")
    parser.add_argument("--difficulty-trial", action="store_true", help="Stage the T7 contract curve in the disposable copy.")
    parser.add_argument("--difficulty-variant", choices=("a", "b", "c"), default="a")
    parser.add_argument("--study-checkpoints", type=Path, nargs="+", default=[])
    parser.add_argument("--early-trial", action="store_true", help="Stage early agency tuning in the disposable copy.")
    parser.add_argument("--road-trial", action="store_true", help="Stage the Mountain Road HP candidate in the disposable copy.")
    parser.add_argument("--road-variant", choices=("a", "b", "c"), default="a",
                        help="Use c for Trial A with less-rounded HP.")
    args = parser.parse_args()
    if not re.fullmatch(r"[a-z0-9_]+", args.report) or not all(re.fullmatch(r"[a-z0-9_]+", t) for t in args.tests):
        parser.error("Use report and test names containing lowercase letters, digits, and underscores.")
    destination = ROOT / "project/reports" / args.report
    if destination.exists():
        parser.error("Use a fresh report name.")
    with tempfile.TemporaryDirectory(prefix="grimstroke_t4_stage_") as name:
        stage = Path(name)
        shutil.copytree(ROOT / "project", stage / "project",
                        ignore=shutil.ignore_patterns(".godot", "reports", "tmp", "prototype_saves"))
        if args.loot_trial:
            apply_loot_trial(stage / "project")
        if args.price_trial:
            apply_price_trial(stage / "project", args.price_variant)
        if args.difficulty_trial:
            apply_contract_trial(stage / "project", args.difficulty_variant)
        if args.early_trial:
            apply_early_trial(stage / "project")
        if args.road_trial:
            apply_road_trial(stage / "project", args.road_variant)
        for checkpoint in args.study_checkpoints:
            source = checkpoint.resolve(strict=True)
            if not source.is_relative_to((ROOT / "project/reports").resolve()) or source.suffix != ".json":
                parser.error("Use earned JSON checkpoints under project/reports.")
            target = stage / "project/tests/fixtures/m8_study" / source.name
            target.parent.mkdir(exist_ok=True, parents=True)
            if target.exists():
                parser.error(f"Duplicate study fixture name: {source.name}")
            shutil.copyfile(source, target)
        if args.checkpoint:
            source = args.checkpoint.resolve(strict=True)
            if not source.is_relative_to((ROOT / "project/reports").resolve()) or source.suffix != ".json":
                parser.error("Use an earned JSON checkpoint under project/reports.")
            target = stage / "project/tests/fixtures/m8_observation_checkpoint.json"
            target.parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(source, target)
        path = ROOT / "tools/p7/run_foundation_checks.py"
        spec = importlib.util.spec_from_file_location("isolated_runner", path)
        runner = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(runner)
        runner.ROOT = stage
        sys.argv = [str(path), "--report-name", args.report, "--tests", *args.tests, "--timeout", "1800"]
        if args.visual:
            sys.argv.append("--visual")
        result = runner.main()
        shutil.copytree(stage / "project/reports" / args.report, destination)
        (destination / "t4_inputs.json").write_text(json.dumps({
            "checkpoint": str(args.checkpoint) if args.checkpoint else None,
            "loot_trial": args.loot_trial,
            "price_trial": args.price_trial,
            "price_variant": args.price_variant if args.price_trial else None,
            "difficulty_trial": args.difficulty_trial,
            "difficulty_variant": args.difficulty_variant if args.difficulty_trial else None,
            "early_trial": args.early_trial,
            "road_trial": args.road_trial,
            "road_variant": args.road_variant if args.road_trial else None,
            "study_checkpoints": [str(path) for path in args.study_checkpoints],
            "journey_settings": {k: v for k, v in os.environ.items() if k.startswith("M8_")},
        }, indent=2), encoding="utf-8")
        print(f"Retained report: {destination}", flush=True)
        return result


if __name__ == "__main__":
    raise SystemExit(main())
