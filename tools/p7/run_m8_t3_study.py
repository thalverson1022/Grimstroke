import argparse
from pathlib import Path
import hashlib
import json
import os
import re
import subprocess
import sys
root = Path(__file__).resolve().parents[2]
reports = root / 'project/reports'
cases = {
    'assassin': [(1006, 'ordinary', [0, 8, 10, 15, 18]), (1004, 'optimized', [10, 15]), (1001, 'competent', [0])],
    'bladedancer': [(1006, 'optimized', [0, 8, 10, 15, 18]), (1003, 'competent', [10, 15])],
    'shadow': [(1003, 'competent', [0, 8, 10, 15, 18]), (1004, 'optimized', [10, 15])],
}
prepare = {'1006_assassin_ordinary_c8', '1006_assassin_ordinary_c15',
           '1006_bladedancer_optimized_c10', '1006_bladedancer_optimized_c18',
           '1003_shadow_competent_c15', '1004_assassin_optimized_c15'}
checkpoints = []
def add(name, path, policy, prep=False):
    checkpoints.append({'name': name, 'path': str(path.resolve()),
                        'sha256': hashlib.sha256(path.read_bytes()).hexdigest(),
                        'policy': policy, 'preparation': prep})
for tree, selections in cases.items():
    for seed, policy, depths in selections:
        for depth in depths:
            name = f'{seed}_{tree}_{policy}_c{depth}'
            path, = (reports / f'p7_m8_t2_final_{tree}').rglob(name + '.json')
            add(name, path, policy, name in prepare)
path, = (reports / 'p7_m8_t2_secondary_thief').rglob('1001_assassin_secondary_thief_c1.json')
add(path.stem, path, 'optimized')
parser = argparse.ArgumentParser(description="Run the isolated T3 power attribution or Coated Weapons probe.")
parser.add_argument("report_name")
parser.add_argument("reuse_curves_from", nargs="?")
parser.add_argument("--coated-candidate", action="store_true")
parser.add_argument("--earned-from", help="Verified earned checkpoint comparison report for Legendary effect controls")
args = parser.parse_args()
for report_name in (args.report_name, args.reuse_curves_from, args.earned_from):
    if report_name is not None and not re.fullmatch(r"[a-z0-9_]+", report_name):
        parser.error("report names must use lowercase letters, digits, and underscores")
if args.coated_candidate and not args.reuse_curves_from:
    parser.error("--coated-candidate needs the name of a report containing curves_and_tavern.json")
name = args.report_name
report_dir = reports / (name + '_inputs')
if (reports / name).exists():
    parser.error("choose a fresh report name")
report_dir.mkdir()
inputs = report_dir / 'inputs.json'
protocol = {'selection': 'Same-parent trajectories plus stalled and successful contrasts; selected for attribution and coverage, not prevalence.', 'checkpoints': checkpoints}
if args.reuse_curves_from:
    prior, = (reports / args.reuse_curves_from).rglob('curves_and_tavern.json')
    protocol['reused_curves'] = {'path': str(prior.resolve()), 'sha256': hashlib.sha256(prior.read_bytes()).hexdigest()}
if args.earned_from:
    earned, = (reports / args.earned_from).rglob("power_study.json")
    protocol["earned_comparisons"] = {"path": str(earned.resolve()), "sha256": hashlib.sha256(earned.read_bytes()).hexdigest()}
inputs.write_text(json.dumps(protocol, indent=2), encoding='utf-8')
env = os.environ | {'GRIMSTROKE_T3_INPUTS': str(inputs)}
probe = "p7_m8_t3_coated_candidate" if args.coated_candidate else "p7_m8_t3_power_probe"
raise SystemExit(subprocess.call([sys.executable, str(root / 'tools/p7/run_foundation_checks.py'),
    '--report-name', name, '--tests', probe, '--timeout', '1800'], cwd=root, env=env))
