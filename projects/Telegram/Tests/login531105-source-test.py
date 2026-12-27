#!/usr/bin/env python3
"""Static integration checks, not a substitute for UIKit/server runtime testing."""
from pathlib import Path
import sys
r=Path(sys.argv[1])
def read(name):return (r/'App'/name).read_text()
login=read('TGLoginController.m')
profile=read('TGProfileController.m')
service=read('TGProfileService.m')
app=read('TGAppDelegate.m')
dialogs=read('TGDialogsService.m')
chats=read('TGChatsController.m')
assert 'self.phonePanel.frame' in login and 'self.qrPanel.frame' in login and 'TG105LoginMeasure(width,height,both)' in login
assert 'self.qrPanel.hidden=phase!=0' in login and '[self showPhase:5' not in login
assert 'self.next=[UIButton buttonWithType:UIButtonTypeCustom]' in login and 'self.qrStart=[UIButton buttonWithType:UIButtonTypeCustom]' in login
assert 'b.backgroundColor=b.enabled?accent' in login and 'UIKeyboardWillChangeFrameNotification' in login
assert 'if(leaveQR){[self closeTransport];tg_auth_clear' in login and 'if(fresh){[self closeTransport];tg_auth_clear' in login
assert 'self.qrActive&&!self.busy&&!self.field.isFirstResponder' in login
assert 'self.qrRetryAt=[NSDate date].timeIntervalSince1970+5' in login
assert 'self.authorizedProfile=@{' in login and 'showAuthenticatedUIWithProfile:weakLogin.authorizedProfile' in app
assert 'TGCacheWrite(@"profile:self:v105",@[seed])' in app and 'TGCacheRead(@"profile:self:v105"' in profile
assert 'TGNetworkUrgent(' in service and 'fetchAvatarForRow:' not in service
assert profile.index('[controller tg105ApplyProfile:profile avatar:avatar]')<profile.index('[controller tg105LoadAvatar]')
assert 'tg_auth_store_matches(slot.UTF8String)' in profile and '@[@"id",@"photoID",@"photoDC"]' in profile
assert 'fetchVisiblePageAfter:self.cursor' in chats
assert 'foreground?TGSharedConnect' in dialogs and 'foreground?tg_rpc_call' in dialogs
assert 'if(foreground)TGNetworkUrgent(work);else TGNetworkBackground(work)' in dialogs
assert 'foreground&&attempt==0&&transient' in dialogs and 'foreground:YES attempt:1' in dialogs
assert 'presenceSlot' in app
assert 'tg105SeedProfile:self.profile avatar:self.avatar.image' in profile
editor=read('TGProfileEditController.m')
assert 'self.tg105Partial||self.values.count!=4' in editor and 'TGNetworkUrgent(' in editor
print('login531105-source-test PASS (unified form, QR isolation, account snapshot and independent avatar, foreground dialog retry; static only)')
