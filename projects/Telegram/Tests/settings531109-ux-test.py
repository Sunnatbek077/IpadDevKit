#!/usr/bin/env python3
"""Verify all category nodes map to existing leaf routes, no inactive root rows or export preview."""
from pathlib import Path
import re,sys
root=Path(sys.argv[1])
s=(root/'App/TGProfileController.m').read_text()
app=(root/'App/TGAppDelegate.m').read_text()
def strings(x): return re.findall(r'@"([^"]+)"',x)
rootsec=s.split('static NSArray *TG110RootSections(void) {',1)[1].split('static NSDictionary',1)[0]
rootnames=strings(rootsec)
assert len(rootnames)==len(set(rootnames))==13,rootnames
groupsrc=s.split('static NSDictionary *TG110Groups(void) {',1)[1].split('static UIImage',1)[0]
groups={k:strings(v) for k,v in re.findall(r'@"([^"]+)":@\[([^\]]+)\]',groupsrc)}
assert set(groups)<=set(rootnames)|{'Account'}
leaves=set(rootnames)-set(groups)
for group in groups.values(): leaves.update(group)
leafsrc=s.split('- (void)tg110OpenLeaf:(NSString *)name owner:(UIViewController *)owner {',1)[1].split('- (void)refreshProfile',1)[0]
for leaf in leaves-{'Auto-Correction'}:
    assert '@"'+leaf+'"' in leafsrc,leaf
icons=s.split('NSDictionary *kinds=',1)[1].split('NSString *kind=',1)[0]
mapping=dict(re.findall(r'@"([^"]+)":@"([^"]+)"',icons))
assert set(rootnames)|leaves|{'Account'} <= mapping.keys()
assert len({mapping[n] for n in rootnames})==len(rootnames)
assert 'if(!kind)return nil;' in s
assert 'TG109OpenExport(' not in s
assert 'Export Data' not in rootnames and all('Export Data' not in v for v in groups.values())
assert 'Language' not in rootnames and 'Coming later' not in s
assert 'TGThemeSearch(self.search)' in s and 'No matching settings' in s
assert 'TG110Groups()[name]' in s and 'tg110OpenLeaf:leaf owner:host' in s
assert 'TGCMSlotValid(self.settingsSlot)' in s and 'TGCMSlotValid(self.slot)' in s
assert 'split.minimumPrimaryColumnWidth=300;split.maximumPrimaryColumnWidth=390' in app
assert 'TGComposerAutoCorrection' in s and 'UIAccessibilityTraitSelected' in s
assert 'TGCacheRead(@"profile:self:v105"' in s and 'tg105SeedProfile:self.profile avatar:self.avatar.image' in s
print(f'settings531109-ux-test PASS ({len(rootnames)} categories, {len(leaves)} leaf paths, icon mapping, split and account guards; source only)')
