from pathlib import Path
import sys,json
r=Path(sys.argv[1]);a=r/'App'
v=(a/'TGVideo.m').read_text();g=(a/'TGPickerGIF53141.m').read_text();c=(a/'TGMessageCell.m').read_text();p=(a/'TGStickerPanel.m').read_text();s=(a/'TGStorageController.m').read_text();cc=(a/'TGConversationController.m').read_text()
assert 'documentAttributeAnimated' in v and 'tg43Protected' in v and 'TG43KnownGIFs containsObject:doc[@"id"]' in v
assert 'avcodec_find_decoder' in g and 'avcodec_receive_frame' in g and 'avcodec_free_context' in g and 'codec->max_pixels=2048*2048' in g
assert 'TG43SoftwareFrames(path,key' in g and 'TG43Interrupt' in g and 'gif_ffmpeg_decode_ok' in g
assert '[wanted containsObject:key]||[chatWanted containsObject:key]' in g
assert 'TG43GIFAutoplayEnabled' in g and 'return v?[v boolValue]:YES' in g and 'Autoplay GIFs' in s
assert 'p.muted=YES' in c and 'AVPlayerItemDidPlayToEndTimeNotification' in c and 'animationRepeatCount=0' in c
assert 'cells.count>=4' in c and 'tg43GIFVisible' in c and 'TG43GIFSetChatWanted(keys)' in c
assert 'self.tgVideoInfo.text=@"GIF"' in c and 'self.tgDocButton.hidden=YES;return;' in c
assert 'tg43SearchField' in p and 'UIControlEventEditingChanged' in p and 'afterDelay:.4' in p
segment=p[p.index('- (void)tg37Search{'):p.index('- (void)tg37GIFActions:',p.index('- (void)tg37Search{'))]
assert 'UIAlertController' not in segment and 'tg37GIFPage' in segment and 'generation' in segment
assert cc.count('bottom=base+panelHeight;')==2
print('gif53143-source-test PASS (GIF typing, software fallback, inline search, setting, bounded chat loop; static only)')
