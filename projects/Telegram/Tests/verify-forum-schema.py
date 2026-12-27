#!/usr/bin/env python3
"""Verify that the inherited bundle's decoder understands the source layer's forum types."""
import json, sys
from pathlib import Path
source = json.loads(Path(sys.argv[1]).read_text())
bundle = json.loads(Path(sys.argv[2]).read_text())
names = {'channel', 'forumTopic', 'forumTopicDeleted', 'messages.forumTopics', 'messageReplyHeader', 'message', 'messageService', 'messageEmpty', 'messages.messages', 'messages.messagesSlice', 'messages.channelMessages'}
errors = []
seen = set()
for item in source['constructors']:
    name = item['predicate']
    if name not in names:
        continue
    seen.add(name)
    key = '%08x' % (int(item['id']) & 0xffffffff)
    expected = {'name': name, 'type': item['type'], 'params': item['params']}
    actual = bundle.get(key, {})
    if any(actual.get(k) != v for k, v in expected.items()):
        errors.append('%s (%s)' % (name, key))
errors += sorted(names - seen)
if errors:
    raise SystemExit('Forum schema mismatch: ' + ', '.join(errors) + '. The inherited TLSchema.json must match the source API layer.')
print('Bundled forum schema compatibility: PASS')
