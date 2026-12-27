#!/usr/bin/env python3
import json,pathlib,sys,re
root=pathlib.Path(sys.argv[1]);app=root/'App'
f=(app/'TG81Form.m').read_text(); m=(app/'TGManagement53126.m').read_text()
compose=m.split('void TG80OpenCompose(',1)[1].split('static void TG81EditGroupField',1)[0]
assert 'TG81OpenForm' in compose and 'Input(' not in compose and 'Ask(' not in compose
assert 'New supergroup' not in compose and 'TG81NewGroup' in compose and 'TG81NewChannel' in compose
assert 'UISegmentedControl' in f and 'TGThemeField' in f and 'TGThemeIsDark()' in f
assert 'name.length<=128' in f and 'self.aboutField.text.length<=255' in f
assert 'UIKeyboardWillChangeFrameNotification' in f and 'keyboardInset' in f
assert 'TGCMSlotValid(self.slot)' in f and '!self.working&&!self.locked' in f
assert 'TG81ChooseMembers' in m and 'reloadRowsAtIndexPaths:paths' in m
assert 'TG81CreateBasic' in m and 'messages.createChat' in m
assert '@"about":about' in m and 'channels.createChannel' in m
assert 'channels.getFullChannel' in m and 'full[@"about"]' in m
assert 'tg81Toggle:' in m and 'UISwitch' in m and 'TG81SetDetail(w,@"Views"' in m
assert 'TG81Form.m' in (root/'install.sh').read_text()
assert (root/'VERSION').read_text().strip() in ('0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
print('ui53181-source-test PASS (push forms, input/keyboard, member picker, server-prefilled editing, notifications, source integration)')
