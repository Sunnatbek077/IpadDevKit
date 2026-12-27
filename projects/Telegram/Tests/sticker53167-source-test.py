#!/usr/bin/env python3
"""Static integration guards for layout and shared compressed sticker storage."""
from pathlib import Path
import sys
root=Path(sys.argv[1])
a=root/'App'
cell=(a/'TGMessageCell.m').read_text()
photo=(a/'TGPhotoService.m').read_text()
anim=(a/'TGPickerGIF53141.m').read_text()
logout=(a/'TGAppDelegate.m').read_text()
assert (root/'VERSION').read_text().strip() in ('0.53.1.67','0.53.1.68','0.53.1.69','0.53.1.70','0.53.1.71','0.53.1.72','0.53.1.73','0.53.1.74','0.53.1.75','0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
for token in ['TG67ReactionIconSide=24.0','TG67ReactionHeight=30.0',
              'TG67ReactionHeight+TG67ReactionGap','y+TG67ReactionHeight+1',
              'TG67ReactionIconSide+10','custom?TG67ReactionIconSide+3:0',
              'CGRectMake(5,(TG67ReactionHeight-TG67ReactionIconSide)/2']:
    assert token in cell,token
assert '@[@"-p256",@"-r64"]' in photo
assert 'renderKey.length-suffix.length' in photo
assert 'sticker?TG67StickerSourceKey(key):key' in photo
assert '[key substringToIndex:key.length-5]' not in photo
assert 'sticker67_webp_disk_hit' in photo
assert 'TG67CachePath(slot,TG67RawAnimationKey(key))' in anim
assert 'TG67RawAnimationKey(active) isEqual:rawKey' in anim
assert 'if(reservations[path])return NO' in anim
assert 'count<=256' in anim and 'count>256' in anim
assert 'TG41_DISK_MAX (64u*1024u*1024u)' in (a/'TGPickerGIFPolicy53141.h').read_text()
assert 'TG67CachePath(slot,legacy)' in anim and '[old fileSize]!=size' in anim
assert 'TG58ReadRaster(key)' in anim and 'TG58WriteRaster(key,animation)' in anim
assert 'TelegramLegacy/TGS58' in logout and '[name hasPrefix:prefix]' in logout and '[name hasSuffix:@".rgba"]' in logout
assert 'TG66.Reactions.' in logout
print('sticker53167-source-test PASS (reaction geometry, WebP source identity, animation source normalization, cache bounds, account cleanup)')
