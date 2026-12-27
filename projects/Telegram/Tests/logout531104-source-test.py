#!/usr/bin/env python3
"""Source integration regression check; real Keychain and device testing required."""
import sys
from pathlib import Path
r=Path(sys.argv[1])
a=(r/'App/TGAppDelegate.m').read_text()
c=(r/'Storage/auth_store.c').read_text()
l=(r/'App/TGLoginController.m').read_text()
u=(r/'App/TGUpdateService.m').read_text()
live=a.split('- (void)finishLiveLogout {')[1].split('- (void)performLogout')[0]
rpc=a.split('- (void)beginLogoutRPC {')[1].split('@end')[0]
assert 'tg_auth_store_delete();' in rpc and 'if(revoked)' in rpc
assert 'TGSharedRetireConnection' in rpc and 'finishLiveLogout' in rpc
assert 'reopen' not in rpc and 'reopen' not in live
assert live.index('TGCacheDrainForLogout')<live.index('FinishPendingLogout')<live.index('tg_auth_store_prepare_login')<live.index('[self showLoginUI]')
assert '@"next":nextSlot' in rpc and 'pending[@"next"]' in a
assert 'TG83RetireAccount(owner,slot)' in a
assert 'MediaRegistry-v1' in a and 'TGComposerDraft.thread.v1.' in a
assert 'queued[slot]' in a and '[r removeObjectForKey:slot]' in a
assert 'TG_STORE_NOT_FOUND' not in c.split('bool tg_auth_store_save(')[1].split('bool tg_auth_store_save_login')[0]
assert 'TG_STORE_NOT_FOUND' in c.split('bool tg_auth_store_save_login')[1]
assert '__atomic_store_n(&disabled,false' in c.split('bool tg_auth_store_save_login')[1]
assert 'tg_auth_store_save_login(self.loginSlot.UTF8String' in l
assert 'started&&!paused' in u and 'paused=NO' in u
assert 'retiredDirectories containsObject:directory' in (r/'App/TG83MediaDisk.m').read_text()
print('logout531104-source-test PASS (live transition, scoped cleanup, credential create gate, sync restart; static only)')
