#import <UIKit/UIKit.h>
typedef void (^TGGalleryReply)(NSDictionary *photo, NSString *caption, NSString *error);
@interface TGPhotoViewer : UIViewController
- (instancetype)initWithPhoto:(NSDictionary *)photo;
- (instancetype)initWithAlbum:(NSArray *)pages index:(NSUInteger)index;
- (void)setGalleryNavigation:(void (^)(NSInteger direction, TGGalleryReply reply))navigation caption:(NSString *)caption;
- (void)configureGalleryNeighbors:(NSDictionary *(^)(NSInteger direction))provider;
- (void)setExpansionSource:(UIImageView *)source;
- (void)setGalleryManagement:(void (^)(NSInteger action, NSDictionary *photo))management;
@end
