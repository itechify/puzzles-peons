"""#93: summarises the sim's tournament rows (tools/sim/sim.lua's "tournament" filter) for the grade thresholds.
Usage: bash tools/sim/par.sh 30 160 tournament | python -I tools/sim/tournament_scores.py
Prints, per week and pooled: wins, score percentiles (p10 p25 p50 p75 p85 p90 max) and the share of wins at each grade.
The grade thresholds are read from Content/Tournament.lua.
"""
import re, sys
from pathlib import Path

src = (Path(__file__).resolve().parents[2] / 'PuzzlesPeons' / 'Content' / 'Tournament.lua').read_text(encoding='utf-8')
grades = [(m[1], int(m[2])) for m in re.finditer(r'\{ id = "([SABC])", min = (\d+)', src)]

def pct(values, p):
    s = sorted(values)
    if not s:
        return '-'
    import math
    k = max(1, min(len(s), math.ceil(p * len(s))))
    return str(s[k - 1])

weeks, rule_rows, label = {}, {}, None
for line in sys.stdin:
    line = line.rstrip('\r\n')
    m = re.search(r'tournament:(\d+) L(\d+)', line)
    if m:
        label = (int(m[1]), line.split()[0], int(m[2]), 'barred' in line)
        if label[3]:
            weeks.setdefault(label[0], {'scores': [], 'barred': 0, 'rows': 0, 'trimmed': 0})['barred'] += 1
        continue
    m = re.match(r'scores\[([^\]:]*)(?::(\d+))?\]: ?(.*)$', line)
    if m and label:
        w = weeks.setdefault(label[0], {'scores': [], 'barred': 0, 'rows': 0, 'trimmed': 0})
        w['rows'] += 1
        w['rule'] = m[1]
        w['trimmed'] = w.get('trimmed', 0) + (1 if m[2] else 0)
        w['scores'] += [int(x) for x in m[3].split(',') if x]

def report(name, scores, extra=''):
    shares = []
    for gid, gmin in grades:
        n = sum(1 for v in scores if v >= gmin)
        shares.append(f'{gid}>={gmin}: {round(100 * n / max(1, len(scores)))}%')
    ps = ' '.join(f'{k}={pct(scores, p)}' for k, p in
                  (('p10', .1), ('p25', .25), ('p50', .5), ('p75', .75), ('p85', .85), ('p90', .9), ('max', 1)))
    print(f'{name:<10} wins={len(scores):<5} {ps}  {"  ".join(shares)}{extra}')

pool, by_rule = [], {}
for wk in sorted(weeks):
    w = weeks[wk]
    pool += w['scores']
    report(f'week {wk}', w['scores'], f'  ({w.get("rule", "?")}: rows {w["rows"]}, trimmed {w.get("trimmed", 0)}, barred {w["barred"]})')
    by_rule.setdefault(w.get('rule', '?'), []).extend(w['scores'])
for rule in sorted(by_rule):
    report(rule, by_rule[rule])
report('pooled', pool)
