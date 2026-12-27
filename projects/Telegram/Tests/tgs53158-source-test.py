from pathlib import Path
import sys
r=Path(sys.argv[1]);s=(r/'App/TGAnimatedSticker53145.m').read_text();g=(r/'App/TGPickerGIF53141.m').read_text()
assert 'NSPointerFunctionsObjectPointerPersonality' in s
assert 'cache.paths.count<256' in s and 'cache.values.count<1024' in s
assert 'if(!TG58StaticShape(shape))return TG58BuildShapePath(shape,t)' in s
assert 'if(old)thread[TG58ContextKey]=old' in s and 'removeAllObjects];thread[TG58ContextKey]' in s
assert 'BOOL isolate=type!=4||bm!=0||alpha!=1||' in s
assert 'TG58ReadRaster(key)' in g and 'dispatch_async(TG60TGSLocal()' in g and 'download();' in g[g.index('TG58ReadRaster(key)'):]
assert 'TG58_DISK_LIMIT (48u*1024u*1024u)' in g
assert 'count!=[animation[@"tg56Total"] unsignedIntegerValue]' in g
assert 'NSDataWritingAtomic' in g and 'if(busy)return;busy=YES' in g
assert 'h.poster>=h.count' in g and 'data.length!=sizeof(h)+bytes*h.count' in g
assert 'session version=%s' in (r/'App/TGAppDelegate.m').read_text()
assert (r/'VERSION').read_text().strip()in ('0.53.1.58','0.53.1.59','0.53.1.60','0.53.1.61','0.53.1.62','0.53.1.63','0.53.1.64','0.53.1.65','0.53.1.66','0.53.1.67','0.53.1.68','0.53.1.69','0.53.1.70','0.53.1.71','0.53.1.72','0.53.1.73','0.53.1.74','0.53.1.75','0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
print('tgs53158-source-test PASS (identity cache, bounded disk raster, session version; static only)')
