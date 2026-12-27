from pathlib import Path
import sys
a=Path(sys.argv[1])/'App'
p=(a/'TGStickerPanel.m').read_text()
c=(a/'TGConversationController.m').read_text()
assert 'UITextBorderStyleNone;TGThemeField(self.tg43SearchField)' in p
assert 'attributedPlaceholder=[[NSAttributedString alloc] initWithString:@"Search GIFs"' in p
assert 'tg44SearchRow.hidden=!open' in p and 'tg44SearchSubmit.frame=' in p
assert 'tg44ClearTap' in p and 'if(self.tg101StickerSearch){[self tg43SearchChanged];return;}[self tg37Saved]' in p
assert 'tg44SearchStatus.text=message' in p and 'Searching…' in p and 'Tap the search icon to retry.' in p
start=p.index('- (void)tg43SubmitSearch{');end=p.index('- (void)tg37GIFActions:',start)
s=p[start:end]
assert 'p.documents=nil' not in s and 'p.tg44InFlight' in s and 'p.tg44PendingSubmit=YES' in s
assert 'tg44FinishRPC:g' in p and 'p.tg44DisplayedQuery=p.gifQuery' in p
assert '![self.tg44DisplayedQuery isEqual:self.gifQuery]' in p
assert c.count('base>self.bottomLayoutGuide.length+1?MIN(300')==2
print('gif-search53144-source-test PASS (explicit theme, inline controls, coalesced queries, stale-identity gate, keyboard layout; static only)')
