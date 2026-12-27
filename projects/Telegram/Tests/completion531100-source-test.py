#!/usr/bin/env python3
"""Static contract tests. Not proof of live RPC, rendered UI or iPad compatibility."""
import json, pathlib, sys
root=pathlib.Path(sys.argv[1])
schema=json.loads((root/'Schema/api.json').read_text())
methods={m['method']:m for m in schema['methods']}
catalog=json.loads(json.loads((root/'App/TGManagement53126Methods.h').read_text().split('#define TG26_METHODS_JSON ')[1]))
management=(root/'App/TGManagement53126.m').read_text()
app=(root/'App/TGAppDelegate.m').read_text()
updates=(root/'App/TGUpdateService.m').read_text()
install=(root/'install.sh').read_text()
target='''contacts.getContactIDs contacts.getLocated contacts.getSaved contacts.setBlocked account.confirmPhone account.sendConfirmPhoneCode account.getDefaultGroupPhotoEmojis account.getDefaultProfilePhotoEmojis messages.getPaidReactionPrivacy messages.sendPaidReaction messages.togglePaidReactionPrivacy account.deleteAccount'''.split()
for name in target:
    m=methods[name]
    assert catalog[name]==dict(id=int(m['id'])&0xffffffff,params=m['params'],type=m['type']),name
    assert '@"'+name+'"' in management+app,name
assert '0xaca9fd2eu' in management and 'account.finishTakeoutSession' in management
assert 'TG100BlockFetch(slot,stories,0' in management and '[NSSet setWithArray:original.allKeys]' in management
assert 'self_expires is mandatory' in management and 'requestWhenInUseAuthorization' in management
assert '![selfUser[@"phone"] isEqual:normalized]' in management
assert 'TG82UploadChatPhoto(jpeg,slot' in management and 'videoSizeEmojiMarkup' in management
assert 'timestamp<<32' in management and 'tg100.paid.pending' in management and 'if(confirmed)' in management
assert 'Type DELETE to confirm' in management and 'TG88Password(w,submit)' in management
assert 'account.deleteAccount' in app and 'tg_auth_store_delete();' in app and 'TGCleanupKey' in app
assert 'performFetchWithCompletionHandler' in app and 'TG100PerformBackgroundFetch(completionHandler)' in app
assert 'TG100FetchFinishing' in updates and 'TG100FetchEpoch++' in updates and '20*NSEC_PER_SEC' in updates
assert 'account.getNotifySettings' in updates and 'presentLocalNotificationNow' in updates
assert 'UIBackgroundModes' in install and 'NSLocationWhenInUseUsageDescription' in install
print('completion531100-source-test PASS (12 exact target RPCs, explicit consent, account guards, payment identity, Background Fetch lifecycle; static only)')
