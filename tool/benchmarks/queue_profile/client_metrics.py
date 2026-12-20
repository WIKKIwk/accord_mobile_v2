"""Summarize a client.patch wave without exporting fixture data or identifiers."""

from collections import defaultdict
import json
import math
from pathlib import Path
from statistics import median
import sys


def require(condition, message):
    if not condition:
        raise ValueError(message)


def ms(values):
    ordered = sorted(values)
    return [round(x / 1000, 4) for x in (
        median(ordered), ordered[math.ceil(len(ordered) * .95) - 1], ordered[-1])]


def profile(folder):
    def read(key):
        return json.loads((folder / key).read_text())

    require(not (folder / 'abort').exists() and (folder / 'done').exists(), 'unfinished wave')
    require('All tests passed' in (folder / 'flutter.log').read_text(), 'client failure')
    d = read('results')
    mode = (folder / 'bytes').read_text().strip()
    require(mode in ('skip', 'count'), 'unknown measurement mode')
    require(min(d['connections']) >= 1000, 'missing connections')
    require(len(d['commits']) == len(d['notify']) == 22, 'missing commit')
    require(d['kinds'] == ['queue'] * 22, 'unexpected notification')
    sizes = [1] + [read(f'fan{g}')[1] for g in range(1, 4)]
    require(sum(sizes) == 1000 and min(sizes) > 0, 'wrong subscriber count')
    per_group = [defaultdict(list) for _ in sizes]
    timers = [read(f'loop{g}') for g in range(4)]
    all_times = defaultdict(list)
    groups = defaultdict(list)
    single = defaultdict(list)
    previous = None
    last = 0
    for i in range(22):
        begin, end, success = read(f'http{i}')
        commit, (notify, verified) = d['commits'][i], d['notify'][i]
        require(success and last <= begin < end, 'action failed or overlapped')
        require(begin <= commit <= notify <= verified, 'commit order')
        ui = read(f'ui{i}')
        revision = ui[3]
        require(previous is None or revision == previous + 1, 'revision gap')
        previous = revision
        require(ui[4] >= ui[1], 'premature widget pump')
        last = max(ui[4], end, verified)
        for g in range(4):
            metrics = single if g == 0 else groups
            rows = [ui[:4] + ui[5:]] if g == 0 else read(f'fan{g}_{i}')
            count = sizes[g]
            require(len(rows) == count and {r[4] for r in rows} == set(range(1, count + 1)),
                    'missing or duplicate peer')
            for event, applied, size, rev, _, arrival, decoded, counted, returned in rows:
                require(rev == revision, 'mixed revisions')
                require(commit <= arrival <= returned <= decoded <= event <= applied <= counted,
                        'invalid client timestamp order')
                require(0 < size < 128 * 1024 if mode == 'count' else size == 0,
                        'unexpected payload size')
                last = max(last, applied)
                if i < 2:
                    continue
                all_times['applied'].append(applied - begin)
                all_times['start' if i % 2 == 0 else 'cancel'].append(applied - begin)
                metrics['before_string'].append(arrival - begin)
                metrics['commit_to_string'].append(arrival - commit)
                metrics['decode_call'].append(returned - arrival)
                metrics['decode_completion'].append(decoded - returned)
                metrics['decode'].append(decoded - arrival)
                metrics['dispatch'].append(event - decoded)
                metrics['apply'].append(applied - event)
                metrics['string_to_apply'].append(applied - arrival)
                metrics['post_apply'].append(counted - applied)
                metrics['applied'].append(applied - begin)
                per_group[g]['applied'].append(applied - begin)
                per_group[g]['string_to_apply'].append(applied - arrival)
            if i < 2:
                continue
            first = min(r[5] for r in rows)
            final = max(r[1] for r in rows)
            ticks = [gap for at, gap in timers[g] if begin <= at and at - gap <= final]
            require(ticks, 'missing event loop samples')
            metrics['max_timer_overrun'].append(max(0, max(ticks) - 2000))
            if g:
                metrics['arrival_spread'].append(max(r[5] for r in rows) - first)
                per_group[g]['arrival_spread'].append(metrics['arrival_spread'][-1])
                per_group[g]['max_timer_overrun'].append(metrics['max_timer_overrun'][-1])
                metrics['first_to_last_apply'].append(final - first)
                metrics['sum_decode'].append(sum(r[6] - r[5] for r in rows))
                metrics['sum_apply'].append(sum(r[1] - r[0] for r in rows))
                metrics['sum_post_apply'].append(sum(r[7] - r[1] for r in rows))
            else:
                metrics['apply_to_pump'].append(ui[4] - ui[1])
    require(len(all_times['applied']) == 20000, 'wrong observation count')
    split = {}
    if len(set(sizes[1:])) > 1:
        for g in range(1, 4):
            split[f'group{g}'] = dict(subscribers=sizes[g], cpu_seconds=d['cpu'][g],
                                      **{k: ms(v) for k, v in per_group[g].items()})
    return dict(mode=mode, split=split, deliveries=20000, fan_cpu_seconds=round(sum(d['cpu'][1:]), 4),
                admin_cpu_seconds=d['cpu'][0],
                **{name: {key: ms(seq) for key, seq in data.items()}
                   for name, data in [('all', all_times), ('fan', groups), ('widget', single)]})


if __name__ == '__main__':
    print(json.dumps([profile(Path(arg)) for arg in sys.argv[1:]], indent=2))
