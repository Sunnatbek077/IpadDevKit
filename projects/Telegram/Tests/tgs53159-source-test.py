from pathlib import Path
import sys
r=Path(sys.argv[1]);s=(r/'App/TGAnimatedSticker53145.m').read_text();g=(r/'App/TGPickerGIF53141.m').read_text();b=(r/'Tools/build-rlottie53159.sh').read_text();i=(r/'install.sh').read_text()
assert 'lottie_animation_from_data' in s and 'lottie_animation_render(anim,index,pixels' in s
assert 'TG59NativeLayers' in s and '[active containsObject:ref]' in s
assert 'TG59SourceFrame(i,self.count,self.nativeFrames)' in s and 'TG60NativeImage(self.nativeAnim' in s
assert 'self.nativeAnim?self.fr:TG56Rate' in s
assert 'self.nativeAnim?TG60NativePrebuffer' in s
assert 'if(_nativeAnim)lottie_animation_destroy(_nativeAnim)' in s
assert 'TG59.DisableRLottie' in s and 'TG59.DisableRLottie' in g
assert 'TG54DrawLayers(c,TG54Arr(self.root[@"layers"])' in s
assert ('0x54475361' in g or '0x54475362' in g) and '0x54475358' not in g
assert 'TG58_DISK_LIMIT (48u*1024u*1024u)' in g
assert 'ea06d2f29ba01b8d06c00a838d107f5e484ae59b' in b and 'git -C "$SRC" archive "$REV"' in b
assert "('string','tuple')" in b
assert 'LOTTIE_THREAD=OFF' in b and 'LOTTIE_CACHE=OFF' in b
assert 'build-rlottie53159.sh' in i and '"$RLOTTIE/librlottie.a"' in i and '-lc++' in i
assert 'ThirdPartyLicenses/RLottie' in i
assert (r/'VERSION').read_text().strip()in ('0.53.1.59','0.53.1.60','0.53.1.61','0.53.1.62','0.53.1.63','0.53.1.64','0.53.1.65','0.53.1.66','0.53.1.67','0.53.1.68','0.53.1.69','0.53.1.70','0.53.1.71','0.53.1.72','0.53.1.73','0.53.1.74','0.53.1.75','0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
print('tgs53159-source-test PASS (integration, native fallback, disk revision, pinned dependencies)')
