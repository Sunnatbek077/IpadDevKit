"""Execute the production cache wrapper against isolated synthetic tools."""
from pathlib import Path
import os,sys,subprocess,tempfile,shutil
r=Path(sys.argv[1]).resolve()
with tempfile.TemporaryDirectory() as td:
    base=Path(td);root=base/'project';dev=base/'dev';bin=base/'bin'
    for d in (root/'Tools',dev/'.theos/sdks/iPhoneOS8.4.1.sdk',dev/'.theos/toolchain/ld64-classic',bin):d.mkdir(parents=True)
    shutil.copy2(r/'Tools/rlottie-cache53165.sh',root/'Tools')
    (dev/'.theos/toolchain/ld64-classic/ld').write_text('linker')
    (root/'Tools/patch-rlottie53162.py').write_text('# initial patch')
    (root/'Tools/build-rlottie53159.sh').write_text('''#!/bin/bash
set -e
mkdir -p "$3/src/inc" "$3/cmake"
echo library > "$3/librlottie.a"
echo header > "$3/src/inc/rlottie_capi.h"
echo notice > "$3/src/LICENSE"
echo compiled >> "$1/events"
''')
    for name in ('xcrun','cmake','lipo'):
        f=bin/name;f.write_text('#!/bin/bash\necho mock-'+name+'\n');f.chmod(0o755)
    env=dict(os.environ,PATH=str(bin)+':'+os.environ['PATH'])
    for k in ('TG_RLOTTIE_SRC','TG_CXX_HEADERS','TG_CLEAN_BUILD'):env.pop(k,None)
    def run(n,expected,extra=None):
        dest=base/f'release{n}'
        result=subprocess.check_output(['bash',str(root/'Tools/rlottie-cache53165.sh'),str(root),str(dev),str(dest)],env=dict(env,**(extra or {})),text=True)
        assert expected in result,result
        assert (dest/'librlottie.a').read_text()=='library\n'
        assert (dest/'src/LICENSE').exists()
    run(1,'MISS')
    run(2,'HIT')
    assert len((root/'events').read_text().splitlines())==1
    (root/'Tools/patch-rlottie53162.py').write_text('# changed patch')
    run(3,'MISS')
    run(4,'HIT')
    assert len((root/'events').read_text().splitlines())==2
    for lib in (root/'Build/DependencyCache/RLottie53165').glob('*/librlottie.a'):lib.write_text('corrupt')
    run(5,'MISS')
    run(6,'HIT')
    run(7,'bypass',{'TG_CLEAN_BUILD':'1'})
    assert len((root/'events').read_text().splitlines())==4
s=(r/'install.sh').read_text()
assert 'wait_batch\necho "Compile phase:' in s and 'if ! wait "$pid"; then failed=1' in s
assert 'test "$LOCAL_HASH" = "$REMOTE_HASH"' in s and 'verified stream fallback' in s
print('build53165-cache-test PASS (cold/warm, input invalidation, corruption repair, clean bypass, parallel guard, SHA fallback)')
