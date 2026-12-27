from pathlib import Path
import sys
r=Path(sys.argv[1]); a=r/'App'
read=lambda n:(a/n).read_text()
q=read('TGNetworkQueue.m');send=read('TGSendService.m');cell=read('TGMessageCell.m');emoji=read('TGAnimatedSticker53145.m');up=read('TGUpdateService.m')
assert 'TG52BackgroundAdmitted||TG52UrgentCount' in q and 'TG52Pending addObject:[work copy]' in q and 'TGNetworkUrgentPending' in q
assert 'TGNetworkUrgent(^{' in send and '[Send52] queue=' in send and 'TGUAccountValid(slot)?message:nil' in send
assert up.count('tg_tcp_set_continue(TG52PollContinue,NULL)')==2 and up.count('tg_tcp_set_continue(NULL,NULL)')==2
assert 'TG46EmojiNext=[NSDate dateWithTimeIntervalSinceNow:15]' in emoji and 'if(TG46EmojiByText.count)TG46EmojiNext=' in emoji and 'attr[@"alt"]' in emoji
assert 'TG46EmojiCandidate(message)?88:20' in cell and 'c.tg46EmojiIdentity=nil;c.tg52EmojiRetry=' in cell
assert 'TG51StaticSticker(doc)' in cell and 'TG52PhotoRetry(TGCellPhoto(row))' in cell and 'fetchAround:origin messageID:mid.unsignedIntValue' in cell
assert 'ps.alignment=self.textAlignment;NSMutableAttributedString *a=' in cell
assert 'TG46EmojiCandidate(self.message)||self.tg46EmojiDoc' in cell
assert (r/'VERSION').read_text().strip()in ('0.53.1.52','0.53.1.53','0.53.1.54','0.53.1.55','0.53.1.56','0.53.1.57','0.53.1.58','0.53.1.59','0.53.1.60')
print('send-sticker53152-source-test PASS')
