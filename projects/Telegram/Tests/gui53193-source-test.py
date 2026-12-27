#!/usr/bin/env python3
"""Source wiring checks only; native containment/rotation still require an iPad."""
import sys
from pathlib import Path
r=Path(sys.argv[1] if len(sys.argv)>1 else '.')
app=(r/'App/TGAppDelegate.m').read_text()
profile=(r/'App/TGProfileController.m').read_text()
cm=(r/'App/TGChatManagement53119.m').read_text()
appearance=(r/'App/TGAppearance.m').read_text()
show=app.split('- (void)showAuthenticatedUI',1)[1].split('- (BOOL)splitViewController:',1)[0]
for master in ('chats,conversation','profile,TG93Empty','contactsRoot,TG93Empty','callsRoot,TG93Empty'):
    assert 'TG93Split('+master in show
assert 'tabs.viewControllers=@[contacts,calls,split,settings]' in show
assert 'UISplitViewControllerDisplayModeAllVisible' in app
assert 'split.viewControllers=@[left,right]' in app
assert 'split.minimumPrimaryColumnWidth=300;split.maximumPrimaryColumnWidth=390' in app
route=show.split('TGCMRoute openChat=',1)[1].split('UIViewController *contactsRoot',1)[0]
assert 'TGCMSlotValid(contactsSlot)' in route and 'showDetailViewController:nav sender:left.topViewController' in route
assert 'selectedViewController =' not in route and 'selectedViewController=' not in route
assert 'tg96MatchesDialog:row' in route
assert 'TG93SelectedBranch(self)' in cm and cm.count('TG93SelectedBranch(self)')==2
assert 'branch.parentViewController==tab&&tab.selectedViewController==branch' in cm
assert 'tg93Selection!=token' in profile and 'split.viewControllers.lastObject!=detail' in profile and 'TGCMSlotValid(slot)' in profile
for name in ('TG27OpenFolderManager','TG27OpenSavedSources','TG89OpenChatManagement','TG91OpenStickerLibrary','TG33OpenDrafts','TG33OpenActivity','TG26SavedTags','TG80OpenNotifications'):
    assert name+'(owner' in profile
assert 'owner.navigationController pushViewController:editor' in profile
assert 'popToRootViewControllerAnimated:NO' in profile
assert '[c tg93OpenSetting:name owner:host]' in profile
assert '[self tg93OpenSetting:name owner:self]' in profile
assert 'stack.count==1&&[stack.firstObject isKindOfClass:[TG93EmptyDetail class]]' in app
assert 'sidebar/MAX(768,CGRectGetWidth([UIScreen mainScreen].bounds))' in appearance
print('gui53193-source-test PASS (four split roots, scoped detail routes, secondary Settings, compact fallback, lazy theme traversal; static only)')
