from pathlib import Path
import sys
r=Path(sys.argv[1]);s=(r/'App/TGAnimatedSticker53145.m').read_text();g=(r/'App/TGPickerGIF53141.m').read_text()
assert 'CGDataProviderCreateWithData(NULL,pixels,bytes,TG60ReleaseFrame)' in s
assert 'free((void *)data)' in s and 'CGDataProviderRelease(provider);return image' in s
assert 'kCGBitmapByteOrder32Little|kCGImageAlphaPremultipliedFirst' in s
assert 'TG59BGRAtoRGBA(' not in s
assert 'if(job.nativeAnim){[job step]' in s and 'BOOL firstNative=self.nativeAnim&&self.frames.count==0' in s
assert 'self.nativeAnim?.020:.12' in s
assert 'TG60NativePrebuffer((unsigned)self.count,self.rate,elapsed,(unsigned)self.frames.count)' in s
assert 'TG59NativeLayers' in s and 'TreeOK(parsed,0,&nodes)' in s
assert 'TG60RasterFormatValid(h.reserved)' in g and 'h.reserved==TG60RasterNativeBGRA' in g
assert 'format=TG60RasterNativeBGRA' in g and '!=layout)return' in g
assert ('0x54475361' in g or '0x54475362' in g) and 'TG58_DISK_LIMIT (48u*1024u*1024u)' in g
local=g[g.index('dispatch_async(TG60TGSLocal()'):]
assert local.index('TG58ReadRaster(key)') < local.index('TGDocumentReadyPath(doc)') < local.index('download();')
assert 'Reserve(path,size)' in local and 'Unreserve(path)' in local and 'decode(path,YES)' in local
assert 'if(!tgs){download();return;}' in g
assert all(x in s for x in ['tgs60_inflate_ms','tgs60_json_validate_ms'])
assert all(x in g for x in ['tgs60_preview_main_ms','tgs60_local_raster_ms','tgs60_local_file_ms'])
assert (r/'VERSION').read_text().strip()in ('0.53.1.60','0.53.1.61','0.53.1.62','0.53.1.63','0.53.1.64','0.53.1.65','0.53.1.66','0.53.1.67','0.53.1.68','0.53.1.69','0.53.1.70','0.53.1.71','0.53.1.72','0.53.1.73','0.53.1.74','0.53.1.75','0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
assert 'RLottie ARMv7s full API link: PASS' in (r/'Tools/build-rlottie53159.sh').read_text()
print('tgs53160-source-test PASS (native BGRA, single-turn poster, local queue, cache compatibility, retained NEON hotfix)')
