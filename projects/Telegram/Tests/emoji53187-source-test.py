from pathlib import Path
import sys
r=Path(sys.argv[1]);a=r/'App'
cell=(a/'TGMessageCell.m').read_text();s=(a/'TGAnimatedSticker53145.m').read_text()
assert 'TG87EmojiGeometry(' in cell and 'self.messageLabel.frame=emojiFrame' in cell and 'self.tg46EmojiImage.frame=emojiFrame' in cell
assert 'BOOL freeEmoji=TG46EmojiCandidate(self.message)' in cell and 'TG61Pixels(TG87_EMOJI_POINTS' in cell
assert 'colored?nil:TGStickerPhoto(doc)' in cell
assert 'Emoji87Standard.plist' in s and 'TG87_STANDARD_BYTES' in s and 'TG87_STANDARD_COUNT' in s
assert 'TG87ReadStandard(s);return s' in s and 'if(s.standardReading)' in s and 'TG87SaveStandard(s)' in s
assert 'TG46EmojiSlotOK(slot)' in s and 'NSDataWritingAtomic' in s and 'TG87StandardPath(slot)' in s
assert 'standardLoadWait.count>=64' in s
print('emoji53187-source-test PASS (geometry, variant poster safety, bounded standard metadata, account scope)')
