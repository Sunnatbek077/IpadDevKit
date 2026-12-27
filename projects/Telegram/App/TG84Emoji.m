#import "TG84Emoji.h"
#include <math.h>
NSString *TG84ToneBase(NSString *text,NSUInteger *tone){
    if(tone)*tone=0;if(![text isKindOfClass:[NSString class]]||!text.length||text.length>32)return nil;
    NSMutableString *base=[NSMutableString string];NSUInteger found=0;
    for(NSUInteger i=0;i<text.length;i++){
        unichar hi=[text characterAtIndex:i];
        if(hi>=0xd800&&hi<=0xdbff){
            if(i+1>=text.length)return nil;unichar lo=[text characterAtIndex:i+1];if(lo<0xdc00||lo>0xdfff)return nil;
            if(hi==0xd83c&&lo>=0xdffb&&lo<=0xdfff){if(found||!base.length)return nil;found=lo-0xdffb+1;i++;continue;}
            [base appendString:[text substringWithRange:NSMakeRange(i,2)]];i++;
        }else{if(hi>=0xdc00&&hi<=0xdfff)return nil;[base appendString:[text substringWithRange:NSMakeRange(i,1)]];}
    }
    if(!base.length)return nil;if(tone)*tone=found;return base;
}
NSDictionary *TG84ResolveEmoji(NSDictionary *byText,NSString *text){
    if(!text.length)return nil;
    NSUInteger tone=0;NSString *base=TG84ToneBase(text,&tone);
    NSDictionary *exact=byText[text],*doc=base?byText[base]:nil;
    if(exact&&(!tone||!doc||![exact[@"id"] isEqual:doc[@"id"]]))return exact;
    if(!base||!tone)return exact;
    // A raster/video cannot be recolored using a Lottie skin palette.
    if(![doc[@"mime_type"] isEqual:@"application/x-tgsticker"])return nil;
    NSMutableDictionary *copy=[doc mutableCopy];copy[@"tg84Tone"]=@(tone);return copy;
}
static BOOL color(NSMutableArray *a,NSUInteger offset,NSDictionary *map){
    if(![a isKindOfClass:[NSMutableArray class]]||a.count<offset+3)return NO;
    unsigned v=0;for(NSUInteger i=0;i<3;i++){id n=a[offset+i];if(![n isKindOfClass:[NSNumber class]])return NO;double x=[n doubleValue];if(!isfinite(x)||x<0||x>1)return NO;v=(v<<8)|(unsigned)lround(x*255);}
    NSNumber *r=map[@(v)];if(!r)return NO;unsigned rgb=r.unsignedIntValue;
    for(NSUInteger i=0;i<3;i++)a[offset+i]=@(((rgb>>(16-8*i))&255)/255.0);return YES;
}
static NSUInteger vector(id value,NSUInteger stops,NSDictionary *map){
    if(![value isKindOfClass:[NSMutableArray class]])return 0;
    NSMutableArray *a=value;NSUInteger hits=0;
    if(a.count&&[a[0] isKindOfClass:[NSDictionary class]]){
        for(NSDictionary *f in a){hits+=vector(f[@"s"],stops,map);hits+=vector(f[@"e"],stops,map);}return hits;
    }
    if(a.count==1&&[a[0] isKindOfClass:[NSArray class]])return vector(a[0],stops,map);
    if(stops){if(stops>128||a.count<4*stops)return 0;for(NSUInteger i=0;i<stops;i++)hits+=color(a,4*i+1,map);return hits;}
    if(a.count==3||a.count==4)return color(a,0,map);return 0;
}
static NSUInteger walk(id x,NSDictionary *map,NSUInteger depth){
    if(depth>48)return 0;NSUInteger hits=0;
    if([x isKindOfClass:[NSMutableDictionary class]]){
        NSMutableDictionary *d=x;id ty=d[@"ty"];
        if([ty isEqual:@"fl"]||[ty isEqual:@"st"]){id c=d[@"c"];if([c isKindOfClass:[NSDictionary class]])hits+=vector(c[@"k"],0,map);}
        else if([ty isEqual:@"gf"]||[ty isEqual:@"gs"]){id g=d[@"g"];if([g isKindOfClass:[NSDictionary class]]&&[g[@"k"] isKindOfClass:[NSDictionary class]])hits+=vector(g[@"k"][@"k"],[g[@"p"] unsignedIntegerValue],map);}
        if([ty isKindOfClass:[NSNumber class]]&&[ty intValue]==1&&[d[@"sc"] isKindOfClass:[NSString class]]){
            NSString *s=d[@"sc"];if(s.length==7&&[s hasPrefix:@"#"]){unsigned rgb=0;NSScanner *scan=[NSScanner scannerWithString:[s substringFromIndex:1]];if([scan scanHexInt:&rgb]&&scan.isAtEnd&&map[@(rgb)]){d[@"sc"]=[NSString stringWithFormat:@"#%06x",[map[@(rgb)] unsignedIntValue]];hits++;}}
        }
        for(id key in [d allKeys])if(![key isEqual:@"fitz"])hits+=walk(d[key],map,depth+1);
    }else if([x isKindOfClass:[NSArray class]])for(id child in x)hits+=walk(child,map,depth+1);
    return hits;
}
BOOL TG84ApplyTone(NSMutableDictionary *root,NSUInteger tone){
    if(!tone)return YES;if(tone>5||![root[@"fitz"] isKindOfClass:[NSArray class]])return NO;
    NSString *field=@[@"f12",@"f3",@"f4",@"f5",@"f6"][tone-1];NSMutableDictionary *map=[NSMutableDictionary new];
    for(id row in root[@"fitz"])if([row isKindOfClass:[NSDictionary class]]&&[row[@"o"] isKindOfClass:[NSNumber class]]&&[row[field] isKindOfClass:[NSNumber class]]&&[row[@"o"] unsignedLongLongValue]<=0xffffff&&[row[field] unsignedLongLongValue]<=0xffffff)map[row[@"o"]]=row[field];
    return map.count&&walk(root,map,0)>0;
}
