#!/usr/bin/env python3
"""Generate and verify the decoder's complete, pinned Layer 225 constructor table."""
import hashlib
import json
import re
import sys
from pathlib import Path

PIN = '41184a3013dc6494beced0b5e033fa5bf43a149047dca362b9af51606254f46e'

def unique_object(pairs):
    obj = {}
    for k, v in pairs:
        if k in obj:
            raise ValueError('Duplicate JSON key: ' + k)
        obj[k] = v
    return obj

def load(raw):
    return json.loads(raw, object_pairs_hook=unique_object)

def table(raw):
    if hashlib.sha256(raw).hexdigest() != PIN:
        raise ValueError('Source is not the audited Layer 225 schema')
    source = load(raw)
    result = {}
    for category, namekey, expected in [('constructors', 'predicate', 1573), ('methods', 'method', 783)]:
        names, ids = set(), set()
        if len(source[category]) != expected:
            raise ValueError('Unexpected ' + category + ' count')
        for item in source[category]:
            cid = int(item['id'])
            if not -(1 << 31) <= cid < (1 << 32):
                raise ValueError('Invalid ID')
            key = '%08x' % (cid & 0xffffffff)
            name = item[namekey]
            if key in ids or name in names or not name or not item['type']:
                raise ValueError('Invalid/duplicate entry: ' + name)
            ids.add(key); names.add(name)
            fields = {}
            for field in item['params']:
                n, t = field['name'], field['type']
                if not n or n in fields or not t:
                    raise ValueError('Invalid field: ' + name)
                if '?' in t:
                    m = re.fullmatch(r'(\w+)\.(\d+)\?(.+)', t)
                    if not m or fields.get(m[1]) != '#' or int(m[2]) > 31:
                        raise ValueError('Invalid flag: ' + name + ':' + t)
                fields[n] = t
            if category == 'constructors':
                result[key] = {'name': name, 'type': item['type'], 'params': item['params']}
    return result

def main():
    action, source, bundle = sys.argv[1:]
    result = table(Path(source).read_bytes())
    path = Path(bundle)
    if action == 'generate':
        path.write_text(json.dumps(result, sort_keys=True, separators=(',', ':'), ensure_ascii=True) + '\n', encoding='utf-8')
    elif action != 'verify':
        raise ValueError('Expected generate or verify')
    if load(path.read_bytes()) != result:
        raise ValueError('Bundle does not exactly match complete Layer 225 constructor map')
    print('Layer 225 schema: PASS (1573 constructors, 783 methods audited, exact bundle parity)')

if __name__ == '__main__':
    main()
