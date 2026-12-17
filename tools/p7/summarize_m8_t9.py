"""Compare Road trials and summarize paired mechanic diagnostics."""

import argparse
from collections import Counter, defaultdict
import json
from pathlib import Path
from statistics import median


def study(path):
    report = json.loads(path.read_text(encoding='utf-8'))
    routes = {}
    for row in report['routes']:
        key = row['file'], row['source_sha256'], row['preparation'], row['route']
        if key in routes or row['errors'] or not row['fights']:
            raise ValueError(f'Invalid or duplicate route: {key}')
        expected_wallet = row['initial']['wallet'] + sum(row['income'].values()) + sum(row['spending'].values())
        if row['final']['wallet'] != expected_wallet:
            raise ValueError(f'Wallet does not reconcile: {key}')
        routes[key] = row
    return report, routes


def summarize(routes):
    wins = sum(row['outcome'] == 'conquered' for row in routes)
    walls = Counter((fight['node'], fight['round']) for row in routes if row['outcome'] != 'conquered'
                    for fight in [row['fights'][-1]])
    print(f'{wins}/{len(routes)} conquests. Terminal rounds: {dict(walls)}')


def mechanics(rows):
    groups = defaultdict(list)
    for row in rows:
        groups[row['mechanic']].append(row)
    for label, group in sorted(groups.items()):
        both = [row for row in group if row['on']['valid'] and row['off']['valid']]
        ratios = [row['on']['damage'] / row['off']['damage'] for row in both
                  if row['off']['damage'] > 0 and not row['on']['won'] and not row['off']['won']]
        flips = sum(row['off']['won'] and not row['on']['won'] for row in both)
        delta = [row['off']['margin'] - row['on']['margin'] for row in both if row['off']['won'] and row['on']['won']]
        print(label, f'{len(both)}/{len(group)} valid pairs, {flips} losses attributable to the mechanic',
              f'damage ratio in double losses {median(ratios):.2f}' if ratios else '',
              f'median time lost in double wins {median(delta) / 1000:.1f}s' if delta else '')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('baseline', type=Path)
    parser.add_argument('trial', nargs='?', type=Path)
    args = parser.parse_args()
    report, baseline = study(args.baseline)
    summarize(list(baseline.values()))
    mechanics(report['mechanics'])
    if not args.trial:
        return
    _, trial = study(args.trial)
    if baseline.keys() != trial.keys():
        raise ValueError('Road routes must use identical checkpoint bytes, plans and branches')
    print('\nTrial')
    summarize(list(trial.values()))
    for key, before in baseline.items():
        after = trial[key]
        print(key[0], key[2], key[3],
              *(f'{row["outcome"]} {row["fights"][-1]["node"]} R{row["fights"][-1]["round"]}'
                for row in (before, after)),
              f'lives {before["final"]["lives"]}->{after["final"]["lives"]}')


if __name__ == '__main__':
    main()
