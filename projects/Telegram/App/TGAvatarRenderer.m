#import "TGAvatarRenderer.h"

UIImage *TGAvatarImage(
    NSString *initial,
    NSString *peerKey
)
{
    static NSCache *cache;
    static NSArray *colors;
    static NSDictionary *attributes;
    static dispatch_once_t once;

    dispatch_once(&once, ^{

        cache = [[NSCache alloc] init];

        cache.countLimit = 200;

        cache.totalCostLimit =
            8 * 1024 * 1024;

        colors = @[
            [UIColor colorWithRed:.24
                            green:.60
                             blue:.85 alpha:1],

            [UIColor colorWithRed:.24
                            green:.66
                             blue:.58 alpha:1],

            [UIColor colorWithRed:.56
                            green:.47
                             blue:.75 alpha:1],

            [UIColor colorWithRed:.82
                            green:.53
                             blue:.35 alpha:1],

            [UIColor colorWithRed:.45
                            green:.65
                             blue:.38 alpha:1],

            [UIColor colorWithRed:.76
                            green:.39
                             blue:.49 alpha:1]
        ];

        attributes = @{
            NSFontAttributeName:
                [UIFont systemFontOfSize:21],

            NSForegroundColorAttributeName:
                [UIColor whiteColor]
        };
    });

    NSUInteger index =
        peerKey.hash % colors.count;

    initial = initial ?: @"?";

    NSString *key =
        [NSString stringWithFormat:
            @"%lu:%@",
            (unsigned long)index,
            initial];

    UIImage *cached =
        [cache objectForKey:key];

    if (cached)
        return cached;

    CGSize size = CGSizeMake(50, 50);

    UIGraphicsBeginImageContextWithOptions(
        size, NO, 2.0
    );

    CGContextRef context =
        UIGraphicsGetCurrentContext();

    if (!context) {
        UIGraphicsEndImageContext();
        return nil;
    }

    CGContextSetFillColorWithColor(
        context,
        [colors[index] CGColor]
    );

    CGContextFillEllipseInRect(
        context,
        CGRectMake(0, 0, 50, 50)
    );

    CGSize textSize =
        [initial sizeWithAttributes:attributes];

    [initial drawAtPoint:
        CGPointMake(
            (50 - textSize.width) / 2,
            (50 - textSize.height) / 2
        )
        withAttributes:attributes];

    UIImage *image =
        UIGraphicsGetImageFromCurrentImageContext();

    UIGraphicsEndImageContext();

    if (image) {

        [cache setObject:image
                  forKey:key
                    cost:40000];
    }

    return image;
}
