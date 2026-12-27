from pathlib import Path
import sys
s=(Path(sys.argv[1])/'App/TGMessageCell.m').read_text()
layout=s[s.index('BOOL freeEmoji='):s.index('NSArray *album=self.message',s.index('BOOL freeEmoji='))]
assert 'BOOL freeEmoji=TG46EmojiCandidate(self.message);' in layout
assert 'if(freeEmoji)self.bubble.backgroundColor=[UIColor clearColor];' in layout
assert 'BOOL tail=!freeEmoji' in layout
assert 'BOOL emojiHeader=freeEmoji&&emojiHeaderHeight>0' in layout
assert 'CGRectMake(0,0,size.width,emojiHeaderHeight+4)' in layout
assert 'insertSubview:self.tg90EmojiHeaderBackground atIndex:0' in layout
assert 'tg46EmojiImage' not in layout
assert 'self.bubble.backgroundColor=(TG46EmojiCandidate(message)||' in s
stop=s[s.index('- (void)tg43StopGIF{'):s.index('- (void)tg43RegisterGIF{')]
assert 'self.tg46EmojiImage.hidden=YES' not in stop and 'self.tg46EmojiImage.image=nil' not in stop
assert 'TG56StopPlayback(self.tg46EmojiImage)' in stop
assert 'hasPrefix:[slot stringByAppendingString:@":"]' in stop
reset=s[s.index('- (void)tg90ClearEmojiFrame{'):s.index('- (void)tg43StopGIF{')]
assert 'self.tg46EmojiImage.image=nil' in reset and 'self.tg46EmojiImage.hidden=YES' in reset
assert '[self tg43StopGIF];[self tg90ClearEmojiFrame];self.tg43ManualGIF=NO' in s
assert '[self tg43StopGIF];[self tg90ClearEmojiFrame];self.tg90EmojiHeaderBackground.hidden=YES' in s
assert '[c tg43StopGIF];[c tg90ClearEmojiFrame];c.tg46EmojiIdentity=nil' in s
assert 'TG56PresentPlayback(image,key,a,animate);\n            if(emoji&&image.image&&image.hidden)' in s
assert 'if(posterFrame||!emoji)image.image=posterFrame' in s
print('emoji53190-source-test PASS (stable bubble by identity, quote-only decoration, retained frame on pause, reuse/account reset, first frame guard)')
