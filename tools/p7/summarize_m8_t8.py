"""Compare paired native Tavern-to-C3 journeys."""

import argparse
from collections import Counter
from pathlib import Path

from summarize_m8_journeys import PRIMARIES, account_for, load_reports


EARLY_POLICIES = ('ordinary', 'optimized')


def read_matrix(path):
    cases = load_reports([path])
    runs = {(row['seed'], row['primary'], row['policy']): row for row in cases}
    seeds = {seed for seed, _, _ in runs}
    expected = {(seed, primary, policy) for seed in seeds for primary in PRIMARIES
                for policy in EARLY_POLICIES}
    if runs.keys() != expected or any(row['errors'] or row['max_contracts'] != 3 for row in cases):
        raise ValueError(f'Incomplete or invalid Tavern-to-C3 matrix: {path}')
    ledger = account_for(cases)
    if not ledger['pass']:
        raise ValueError(f'Journey accounting failed: {ledger["discrepancies"][0]}')
    return runs


def milestones(runs):
    return [sum(any(fight['tavern_fight'] == 4 and fight['won'] for fight in row['fights']) for row in runs),
            *(sum(row['final']['completed_contracts'] >= number for row in runs) for number in (1, 2, 3))]


def wall(row):
    return row['fights'][-1]['monster'] if row['outcome'] == 'adventure_failed' else '—'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('baseline', type=Path)
    parser.add_argument('trial', type=Path)
    parser.add_argument('--common-purchases', action='store_true')
    args = parser.parse_args()
    baseline, trial = (read_matrix(path) for path in (args.baseline, args.trial))
    if baseline.keys() != trial.keys():
        raise ValueError('Both sides must use the same seeds, primaries, and policies')
    print(f'Paired cases: {len(baseline)}. Milestones: Tavern, C1, C2, C3.')
    for primary in PRIMARIES:
        for policy in EARLY_POLICIES:
            keys = [key for key in baseline if key[1:] == (primary, policy)]
            before = [baseline[key] for key in keys]
            after = [trial[key] for key in keys]
            print(f'{primary:12} {policy:9} {milestones(before)} → {milestones(after)}')
    print(f'Total: {milestones(baseline.values())} → {milestones(trial.values())}')
    for label, runs in [('Baseline', baseline), ('Trial', trial)]:
        tiers = Counter(event['purchase']['tier'] for row in runs.values() for event in row['events']
                        if event['kind'] == 'purchase' and event['category'] == 'gear')
        if args.common_purchases and tiers.keys() - {'BASIC', 'MASTER'}:
            raise ValueError(f'Unexpected gear purchases: {dict(tiers)}')
        print(f'{label} losses: {sum(row["losses"] for row in runs.values())}, shop gear: {dict(tiers)}')
    for key, before in baseline.items():
        after = trial[key]
        print(*key, f'C{before["final"]["completed_contracts"]} / {before["losses"]} losses / {wall(before)}', '→',
              f'C{after["final"]["completed_contracts"]} / {after["losses"]} losses / {wall(after)}')


if __name__ == '__main__':
    main()
