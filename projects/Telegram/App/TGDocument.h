#import <UIKit/UIKit.h>
NSDictionary *TGDocumentMetadata(NSDictionary *media);
void TGOpenDocument(NSDictionary *doc,UIViewController *controller);
NSDictionary *TGDocumentStatus(NSDictionary *doc);
NSString *TGDocumentSize(uint64_t bytes);
void TGCancelDocument(NSDictionary *doc);

BOOL TGDeleteDocumentCache(NSDictionary *doc);

void TGDownloadSettings(UIViewController *controller);

void TGStreamDocument(NSDictionary *doc,UIViewController *controller);

void TGDocumentsStopForAccountTransition(void);

// Account-scoped, fully downloaded file; never returns a partial path.
NSString *TGDocumentReadyPath(NSDictionary *doc);

// Explicit user export; never expose protected or incomplete media.
BOOL TGDocumentCanExport(NSDictionary *doc);
NSDictionary *TGDocumentExportOrigin(NSDictionary *doc,NSDictionary *row,NSDictionary *dialog);
void TGDocumentExport(NSDictionary *doc,UIViewController *controller,BOOL saveLocal);
