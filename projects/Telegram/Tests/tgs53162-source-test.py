from pathlib import Path
import sys
r=Path(sys.argv[1])
g=(r/'App/TGPickerGIF53141.m').read_text()
b=(r/'Tools/build-rlottie53159.sh').read_text()
p=(r/'Tools/patch-rlottie53162.py').read_text()
assert (r/'VERSION').read_text().strip()in ('0.53.1.62','0.53.1.63','0.53.1.64','0.53.1.65','0.53.1.66','0.53.1.67','0.53.1.68','0.53.1.69','0.53.1.70','0.53.1.71','0.53.1.72','0.53.1.73','0.53.1.74','0.53.1.75','0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
assert g.count('0x54475362')==2 and '0x54475361' not in g
assert '-q61-' in g and 'tgs61_reuse_compressed' in g
assert 'mRenderPointCost' in p and 'frame.value_.start_.mPoints.size()' in p and 'frame.value_.end_.mPoints.size()' in p
assert 'kMaxShapeContentBudget = 15000;' in p and 'contentBudget -= cost;' in p
assert b.index('archive "$REV"') < b.index('patch-rlottie53162.py') < b.index('cmake -S')
assert 'neon-macho.o' in b and 'lipo -verify_arch armv7s' in b
print('tgs53162-source-test PASS (actual maximum point cost, retained safety guard, cache revision, NEON)')
