"""Run added M8 measurement fixtures against the frozen, unchanged gameplay."""
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import shutil
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
BASELINE = ROOT / "project/reports/p7_m8_t2_baseline_20261211_a"


def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report-name", required=True)
    parser.add_argument("--tests", nargs="+", required=True)
    parser.add_argument("--seeds", default="1001")
    parser.add_argument("--policies", default="ordinary,competent,optimized")
    parser.add_argument("--primaries", default="assassin,bladedancer,shadow,thief")
    parser.add_argument("--samples", type=int, default=2000)
    parser.add_argument("--max-contracts", type=int, default=30)
    parser.add_argument("--timeout", type=int, default=900)
    parser.add_argument("--visual", action="store_true")
    parser.add_argument("--road", default="1")
    parser.add_argument("--controls", default="0")
    parser.add_argument("--road-services", default="0")
    parser.add_argument("--checkpoint", type=Path)
    args = parser.parse_args()
    if not re.fullmatch(r"[a-z0-9_]+", args.report_name):
        parser.error("Invalid report name")
    for name in args.tests:
        if not re.fullmatch(r"p7_m8_[a-z0-9_]+", name):
            parser.error("Only M8 fixtures are allowed")
    output = ROOT / "project/reports" / args.report_name
    output.mkdir(parents=True, exist_ok=False)
    meta = json.loads((BASELINE / "baseline.json").read_text())
    assert sha(BASELINE / "source_manifest.json") == meta["manifest_sha256"]
    manifest = json.loads((BASELINE / "source_manifest.json").read_text())
    frozen = BASELINE / "snapshot"
    for name, row in manifest.items():
        assert sha(frozen / name) == row["sha256"], name
    stage = Path(tempfile.mkdtemp(prefix="grimstroke_m8_stage_"))
    shutil.copytree(frozen / "project", stage / "project",
                    ignore=shutil.ignore_patterns(".godot", "reports", "tmp", "prototype_saves"))
    overlay = {}
    requested = {name + ".gd" for name in args.tests}
    pending = list(requested)
    while pending:
        name = pending.pop()
        source = ROOT / "project/tests" / name
        assert source.is_file(), name
        for dependency in re.findall(r'res://tests/(p7_m8_[a-z0-9_]+\.gd)', source.read_text(encoding="utf-8")):
            if dependency not in requested:
                requested.add(dependency)
                pending.append(dependency)
    for source in sorted(ROOT / "project/tests" / name for name in requested):
        relative = "project/tests/" + source.name
        if relative in manifest:
            assert sha(source) == manifest[relative]["sha256"], "Captured fixture changed: " + relative
            continue
        shutil.copy2(source, stage / relative)
        overlay[relative] = sha(source)
    if args.checkpoint:
        checkpoint = args.checkpoint.resolve()
        assert checkpoint.is_relative_to((ROOT / "project/reports").resolve()) and checkpoint.suffix == ".json"
        target = stage / "project/tests/fixtures/m8_observation_checkpoint.json"
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(checkpoint, target)
        overlay["project/tests/fixtures/m8_observation_checkpoint.json"] = sha(checkpoint)
    for name in args.tests:
        assert (stage / "project/tests" / (name + ".gd")).is_file(), name
    for key, value in {"M8_SEEDS": args.seeds, "M8_POLICIES": args.policies,
                       "M8_PRIMARIES": args.primaries, "M8_SAMPLES": str(args.samples),
                       "M8_MAX_CONTRACTS": str(args.max_contracts), "M8_ROAD": args.road,
                       "M8_CONTROLS": args.controls, "M8_ROAD_SERVICES": args.road_services,
                       "M8_VISUAL": "1" if args.visual else "0"}.items():
        os.environ[key] = value
    run_record = {"baseline": str(BASELINE), "manifest_sha256": meta["manifest_sha256"],
                  "overlay": overlay, "stage": str(stage), "arguments": {k: str(v) if isinstance(v, Path) else v for k, v in vars(args).items()}}
    (output / "measurement_protocol.json").write_text(json.dumps(run_record, indent=2))
    sys.path.insert(0, str(frozen / "tools/p7"))
    spec = importlib.util.spec_from_file_location("frozen_p7_runner", frozen / "tools/p7/run_foundation_checks.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    module.ROOT = stage
    sys.argv = ["run_foundation_checks.py", "--report-name", args.report_name,
                "--timeout", str(args.timeout), "--tests", *args.tests]
    if args.visual:
        sys.argv.append("--visual")
    code = module.main()
    evidence = stage / "project/reports" / args.report_name
    shutil.copytree(evidence, output, dirs_exist_ok=True)
    workspace = json.loads((output / "workspace.json").read_text())
    executed = Path(workspace["project"])
    differences = {}
    for name, row in manifest.items():
        if not name.startswith("project/") or name == "project/reports/.gdignore":
            continue
        path = executed / Path(name).relative_to("project")
        if not path.is_file() or sha(path) != row["sha256"]:
            differences[name] = "missing_or_changed"
    (output / "baseline_correspondence.json").write_text(json.dumps({
        "pass": not differences, "unexpected_differences": differences,
        "expected_exclusion": "project/reports/.gdignore", "test_overlay": overlay}, indent=2))
    print("M8_EVIDENCE=" + str(output), flush=True)
    return code if not differences else 2


if __name__ == "__main__":
    raise SystemExit(main())
