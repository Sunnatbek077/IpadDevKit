from pathlib import Path
import sys
r=Path(sys.argv[1]);d=(r/'App/TGDocument.m').read_text()
assert (r/'VERSION').read_text().strip() in ('0.53.1.108','0.53.1.109')
for token in ('<MobileCoreServices/MobileCoreServices.h>','UIActivityCategoryAction','applicationActivities:@[open]','presentOpenInMenuFromRect:anchor inView:c.view animated:YES','UIDocumentInteractionControllerDelegate','org.matroska.mkv','org.videolan.webm','public.mpeg-4','UTTypeCreatePreferredIdentifierForTag','TG108DocumentSessionKey','TGDocumentCanExport(doc)','willBeginSendingToApplication:','didEndSendingToApplication:','!self.sending&&!self.handedOff','30*NSEC_PER_SEC','TG108DeleteStage(stage)'):
    assert token in d, token
delivery=d[d.index('static void TG106Deliver('):d.index('@interface TG106ExportWait')]
assert delivery.index('moveItemAtPath:staged toPath:target')<delivery.index('if(saveLocal&&ok){TG108Toast')
assert 'if(!ok){TG106Notice(v,@"Export failed",failure);return;}' in delivery
assert 'UIAlertController alertControllerWithTitle:@"File saved"' not in d
assert 'completed&&!activityError&&[type isEqualToString:TG108OpenActivityType]' in delivery
handoff=delivery[delivery.index('if(completed&&!activityError'):delivery.index('TG108DeleteStage(stage);',delivery.index('if(completed&&!activityError'))]
assert 'TG108OpenIn' in handoff and 'return;' in handoff
result=d[d.index('static void TG108ShareResult'):d.index('static void TG106Deliver')]
assert result.index('if(error)')<result.index('if(!completed)return;')<result.index('@"Saved to Filza"')
assert 'UIActivityTypeSaveToCameraRoll' in result and '@"filza"' in result
assert 'toast.userInteractionEnabled=NO' in d and '2100*NSEC_PER_MSEC' in d and 'UIAccessibilityAnnouncementNotification' in d
assert 'MobileCoreServices' in (r/'install.sh').read_text()
print('share531108-source-test PASS (registered document handlers, original file lifetime, confirmed save feedback, cancel/error guard, iOS 8 API wiring; UIKit runtime not tested)')
