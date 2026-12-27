from pathlib import Path
import sys
r=Path(sys.argv[1])
s=(r/'App/TGAnimatedSticker53145.m').read_text()
assert 'for(NSInteger j=(NSInteger)items.count-1;j>=0&&ok;j--)' in s
assert 'TG54CollectPaths(paths,items,(NSUInteger)j,t,depth,budget)' in s
assert 'CGPathAddPath(dst,&transform,child)' in s
assert 'cp<=ap?TG54Limit' in s and 'alphaCount' in s
assert 'BOOL reverse=[shape[@"d"] intValue]==3' in s
assert 'static double TG54Component(' in s and 'static double Component(' not in s
assert 'NSUInteger objectLimit;' in (r/'App/TGSchemaDecoder.m').read_text()
assert (r/'VERSION').read_text().strip() in ('0.53.1.54','0.53.1.55','0.53.1.56','0.53.1.57','0.53.1.58','0.53.1.59','0.53.1.60')
# Generate production code for the native pixel assertions without including UIKit.
if len(sys.argv)>2:
    start=s.index('static NSArray *TG54Arr(')
    end=s.index('static BOOL TG54DrawLayers(',start)
    Path(sys.argv[2]).write_text(s[start:end])
print('lottie53154-source-test PASS (static checks; native pixel tests run via apply.sh on Mac)')
