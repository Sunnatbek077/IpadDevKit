#!/usr/bin/env python3
"""Construct valid minimal and fully flagged TL samples for every API constructor."""
import collections, json, re, struct, sys
from pathlib import Path
source = json.loads(Path(sys.argv[1]).read_bytes())
constructors = source['constructors']
bytype = collections.defaultdict(list)
for c in constructors:
    bytype[c['type']].append(c)

def u32(n):
    return struct.pack('<I', int(n) & 0xffffffff)

primitives = {'#': bytes(4), 'int': bytes(4), 'long': bytes(8), 'double': bytes(8),
              'int128': bytes(16), 'int256': bytes(32), 'string': bytes(4), 'bytes': bytes(4),
              'true': b'', 'Bool': u32(0xbc799737)}
def value(t, known):
    if t in primitives:
        return primitives[t]
    if t.startswith('Vector<'):
        return u32(0x1cb5c415) + bytes(4)
    return known[t]

def encode(c, known, full=False):
    flags = collections.defaultdict(int)
    if full:
        for f in c['params']:
            if '?' in f['type']:
                flag, bit = f['type'].split('?')[0].split('.')
                flags[flag] |= 1 << int(bit)
    out = u32(c['id'])
    for f in c['params']:
        t = f['type']
        if t == '#':
            out += u32(flags[f['name']])
        elif '?' in t:
            if full:
                out += value(t.split('?')[1], known)
        else:
            out += value(t, known)
    return out

known = {}
while True:
    changed = False
    for typ, entries in bytype.items():
        if typ in known:
            continue
        for c in entries:
            try:
                known[typ] = encode(c, known)
                changed = True
                break
            except KeyError:
                pass
    if not changed:
        break
assert set(known) == set(bytype), set(bytype) - set(known)
fixtures = []
for c in constructors:
    name, typ = c['predicate'], c['type']
    expected = name
    for full in ([False, True] if any('?' in f['type'] for f in c['params']) else [False]):
        data = encode(c, known, full)
        if name == 'vector':
            typ = 'Vector<int>'
            data += u32(1) + u32(42)
            expected = [42]
        elif name in ('boolTrue', 'boolFalse'):
            expected = name == 'boolTrue'
        fixtures.append({'name':name, 'type':typ, 'expected':expected, 'hex':data.hex(), 'full':full})
assert len({f['name'] for f in fixtures}) == 1573
method = next(c for c in source['methods'] if c['method'] == 'updates.getChannelDifference')
assert int(method['id']) == 51854712 and [f['name'] for f in method['params']] == ['flags','force','channel','filter','pts','limit']
assert next(int(c['id']) for c in constructors if c['predicate']=='inputChannel') == -212145112
assert next(int(c['id']) for c in constructors if c['predicate']=='channelMessagesFilterEmpty') == -1798033689
Path(sys.argv[2]).write_text(json.dumps(fixtures, separators=(',', ':')))
print('Layer 225 fixtures: %d TL samples covering all 1573 constructors (including active optional flags)' % len(fixtures))
