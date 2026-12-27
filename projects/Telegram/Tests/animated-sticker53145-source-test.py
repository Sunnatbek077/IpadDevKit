from pathlib import Path
import sys
r=Path(sys.argv[1])
def read(n): return (r/'App'/n).read_text()
doc=read('TGDocument.m');vid=read('TGVideo.m');gif=read('TGPickerGIF53141.m');tgs=read('TGAnimatedSticker53145.m');panel=read('TGStickerPanel.m');cell=read('TGMessageCell.m');settings=read('TGStorageController.m')
assert all(x in doc for x in ['application/x-tgsticker','video/webm','documentAttributeSticker','tg45StickerKind','ttl_seconds'])
assert vid.count('if(TG45AnimatedSticker(doc))return NO;')==2
assert all(x in gif for x in ['AV_CODEC_ID_VP9','AV_CODEC_ID_VP8','AV_PKT_DATA_MATROSKA_BLOCKADDITIONAL','alphaOK','avcodec_free_context(&alphaCodec)','hasSuffix:@".tgs"','hasSuffix:@".webm"'])
assert all(x in tgs for x in ['inflateInit2','TG45_JSON_MAX','TG45_DEPTH_MAX','TG45_NODES_MAX','CGContextDrawLinearGradient','DrawLayers','CGPathAddCurveToPoint','@catch(NSException','wanted()'])
assert 'TG45AnimatedSticker(doc)' in panel and 'TG45StickerAutoplay()' in panel and 'keys.count>=8' in panel
assert 'TG45AnimatedSticker(m[@"document"])' in cell and 'sticker?c.tgPhotoImage:c.tgVideoImage' in cell
assert 'Autoplay animated stickers' in settings and 'TG45SetStickerAutoplay(sender.on)' in settings
assert 'TGAnimatedSticker53145.m' in (r/'install.sh').read_text()
assert (r/'VERSION').read_text().strip() in ('0.53.1.45','0.53.1.46','0.53.1.49','0.53.1.50','0.53.1.51','0.53.1.52','0.53.1.53','0.53.1.54','0.53.1.55','0.53.1.56','0.53.1.57','0.53.1.58','0.53.1.59','0.53.1.60')
print('animated-sticker53145-source-test PASS (static wiring only, actual rendering requires iOS)')
