#!/usr/bin/env python3
"""Decode IEEE 1149.1 SAMPLE captures of the XCKU5P-FFVB676 (from pinprobe.tcl sample).

  bscan.py stats <samples.txt> [active]       per-pin input/driven/output statistics
  bscan.py events <samples.txt>               samples where many cells differ from the median
  bscan.py pulltest <pullup.txt> <pulldown.txt>  classify probe pins: floating / fixed / toggling

Cell 0 of the 1113-bit boundary register is the first bit out of TDO.
"""
import collections
import lzma
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
BSDL_REL = 'data/parts/xilinx/kintexuplus/public/bsdl/xcku5p_ffvb676.bsd'


def find_bsdl():
    """$KU5P_BSDL, else the Vivado/Vitis install tree (BSDL files ship with Vivado)."""
    if os.environ.get('KU5P_BSDL'):
        return os.environ['KU5P_BSDL']
    for var in ('XILINX_VIVADO', 'XILINX_VITIS'):
        if os.environ.get(var):
            p = os.path.join(os.environ[var], '..', BSDL_REL)
            if os.path.exists(p):
                return p
    return os.path.join('/opt/Xilinx/2026.1', BSDL_REL)


BSDL = find_bsdl()

cells = {}
for m in re.finditer(r'"\s*(\d+)\s+\((BC_\d+),\s*([^,]+),\s*(\w+),\s*(\w+)(?:,\s*(\d+),\s*(\d+),\s*(\w+))?\)',
                     open(BSDL).read()):
    n, typ, port, fn, safe, cc, dv, dr = m.groups()
    cells[int(n)] = (port.strip(), fn, int(cc) if cc else None)
pins = collections.defaultdict(dict)       # pin -> {in, out, ctl} cell numbers
for n, (port, fn, cc) in cells.items():
    if port == '*':
        continue
    p = port.split('_')[-1]
    if fn == 'input':
        pins[p]['in'] = n
    elif fn.startswith('output'):
        pins[p]['out'] = n
        pins[p]['ctl'] = cc
pkg = {}
for l in open(os.path.join(HERE, 'data', 'pkgpins.txt')):
    f = l.rstrip('\n').split('\t')
    pkg[f[0]] = f            # name bank pin_func diff_pair byte_idx nibble_idx is_gp bank_type


def load(fn):
    f = lzma.open(fn, 'rt') if fn.endswith('.xz') else open(fn)
    return [x[1] for x in (l.split() for l in f) if len(x) == 2 and len(x[1]) == 1113]


def series(S, cell):
    return [s[cell] for s in S]


def stats(S, p):
    d = pins[p]
    v = series(S, d['in'])
    n = len(S)
    r = dict(in1=v.count('1') / n, tog=sum(v[i] != v[i - 1] for i in range(1, n)))
    if d.get('ctl') is not None:
        r['drv'] = series(S, d['ctl']).count('0') / n      # control cell 0 = output enabled
        r['out1'] = series(S, d['out']).count('1') / n
    return r


def cmd_stats(fn, only_active=False):
    S = load(fn)
    print(f'# {len(S)} samples')
    for p in sorted(pins, key=lambda p: (pkg.get(p, ['', '0'])[1], p)):
        if 'in' not in pins[p] or p not in pkg:
            continue
        r = stats(S, p)
        if only_active and not (r['tog'] or r.get('drv', 0) > 0):
            continue
        f = pkg[p]
        print(f"{f[1]:>4} {p:5} {f[2]:34} in1={r['in1']:.2f} tog={r['tog']:5} "
              f"drv={r.get('drv', float('nan')):.2f} out1={r.get('out1', float('nan')):.2f}")


def cmd_events(fn):
    S = load(fn)
    n = len(S)
    med = ''.join('1' if sum(s[i] == '1' for s in S) > n / 2 else '0' for i in range(len(S[0])))
    c2p = {}
    for p, d in pins.items():
        for k in ('in', 'out', 'ctl'):
            if d.get(k) is not None:
                c2p[d[k]] = (p, k)
    for k, s in enumerate(S):
        diff = [i for i in range(len(s)) if s[i] != med[i]]
        if len(diff) > 12:
            by = collections.defaultdict(list)
            for i in diff:
                p, kind = c2p.get(i, (f'?{i}', '?'))
                by[pkg.get(p, ['', '?'])[1]].append(f'{p}.{kind}')
            print(k, {b: len(v) for b, v in by.items()})


def cmd_pulltest(fu, fd):
    U, D = load(fu), load(fd)
    probe = [l.split('\t')[1] for l in open(os.path.join(HERE, 'data', 'probe_pins.txt'))]
    groups = collections.defaultdict(list)
    for p in probe:
        u, d = stats(U, p), stats(D, p)
        if u['tog'] or d['tog']:
            cls = 'toggling'
        elif u['in1'] == 1 and d['in1'] == 0:
            cls = 'floating (follows the internal pull)'
        elif u['in1'] == 1 and d['in1'] == 1:
            cls = 'held high externally'
        elif u['in1'] == 0 and d['in1'] == 0:
            cls = 'held low externally'
        else:
            cls = 'inverse (reads 0 with pull-up, 1 with pull-down)'
        groups[cls].append(p)
    for cls, ps in sorted(groups.items()):
        print(f'## {cls}: {len(ps)}')
        byb = collections.defaultdict(list)
        for p in ps:
            byb[pkg[p][1]].append(p)
        for b in sorted(byb):
            print(f'  bank {b}: ' + ' '.join(f'{p}({pkg[p][2]})' for p in sorted(byb[b])))


if __name__ == '__main__':
    c = sys.argv[1]
    if c == 'stats':
        cmd_stats(sys.argv[2], len(sys.argv) > 3)
    elif c == 'events':
        cmd_events(sys.argv[2])
    elif c == 'pulltest':
        cmd_pulltest(sys.argv[2], sys.argv[3])
