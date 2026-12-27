#import "TG82Icon.h"
#import <CoreGraphics/CoreGraphics.h>
static void line(CGContextRef c,CGFloat x,CGFloat y,CGFloat a,CGFloat b){CGContextMoveToPoint(c,x,y);CGContextAddLineToPoint(c,a,b);}
static void ellipse(CGContextRef c,CGFloat x,CGFloat y,CGFloat w,CGFloat h){CGContextAddEllipseInRect(c,CGRectMake(x,y,w,h));}
static void person(CGContextRef c,CGFloat x,CGFloat y,CGFloat s){ellipse(c,x-3*s,y-5*s,6*s,6*s);CGContextMoveToPoint(c,x-6*s,y+8*s);CGContextAddQuadCurveToPoint(c,x-6*s,y+2*s,x,y+2*s);CGContextAddQuadCurveToPoint(c,x+6*s,y+2*s,x+6*s,y+8*s);}
UIImage *TG82Icon(NSString *name,UIColor *color,CGFloat size){
    if(!name.length||!color||size<=0)return nil;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(size,size),NO,0);CGContextRef c=UIGraphicsGetCurrentContext();if(!c){UIGraphicsEndImageContext();return nil;}
    CGContextScaleCTM(c,size/24,size/24);CGContextSetStrokeColorWithColor(c,color.CGColor);CGContextSetLineWidth(c,1.75);CGContextSetLineCap(c,kCGLineCapRound);CGContextSetLineJoin(c,kCGLineJoinRound);
    if([name isEqual:@"message"]){CGContextMoveToPoint(c,4,4);CGContextAddLineToPoint(c,20,4);CGContextAddLineToPoint(c,20,16);CGContextAddLineToPoint(c,11,16);CGContextAddLineToPoint(c,5,21);CGContextAddLineToPoint(c,5,16);CGContextAddLineToPoint(c,4,16);CGContextClosePath(c);line(c,8,8,16,8);line(c,8,12,14,12);}
    else if([name isEqual:@"group"]||[name isEqual:@"invite"]){person(c,9,8,0.9);ellipse(c,15,5,5,5);CGContextMoveToPoint(c,16,13);CGContextAddQuadCurveToPoint(c,22,13,22,20);if([name isEqual:@"invite"]){line(c,19,17,19,23);line(c,16,20,22,20);}}
    else if([name isEqual:@"channel"]){CGContextMoveToPoint(c,3,9);CGContextAddLineToPoint(c,9,9);CGContextAddLineToPoint(c,19,4);CGContextAddLineToPoint(c,19,20);CGContextAddLineToPoint(c,9,15);CGContextAddLineToPoint(c,3,15);CGContextClosePath(c);line(c,7,15,10,21);line(c,22,9,22,15);}
    else if([name isEqual:@"camera"]){CGContextMoveToPoint(c,3,7);CGContextAddLineToPoint(c,8,7);CGContextAddLineToPoint(c,10,4);CGContextAddLineToPoint(c,15,4);CGContextAddLineToPoint(c,17,7);CGContextAddLineToPoint(c,21,7);CGContextAddLineToPoint(c,21,20);CGContextAddLineToPoint(c,3,20);CGContextClosePath(c);ellipse(c,8,9,8,8);}
    else if([name isEqual:@"edit"]){CGContextMoveToPoint(c,4,20);CGContextAddLineToPoint(c,5,15);CGContextAddLineToPoint(c,17,3);CGContextAddLineToPoint(c,21,7);CGContextAddLineToPoint(c,9,19);CGContextClosePath(c);line(c,14,6,18,10);}
    else if([name isEqual:@"list"]||[name isEqual:@"activity"]){for(int i=0;i<3;i++){line(c,4,6+6*i,6,6+6*i);line(c,10,6+6*i,20,6+6*i);}}
    else if([name isEqual:@"clock"]){ellipse(c,3,3,18,18);line(c,12,6,12,12);line(c,12,12,16,15);}
    else if([name isEqual:@"topic"]){line(c,9,3,6,21);line(c,18,3,15,21);line(c,3,9,21,9);line(c,2,15,20,15);}
    else if([name isEqual:@"link"]){CGContextMoveToPoint(c,9,14);CGContextAddLineToPoint(c,15,8);CGContextMoveToPoint(c,12,6);CGContextAddQuadCurveToPoint(c,17,1,21,5);CGContextAddQuadCurveToPoint(c,24,9,18,14);CGContextMoveToPoint(c,12,18);CGContextAddQuadCurveToPoint(c,7,23,3,19);CGContextAddQuadCurveToPoint(c,0,15,6,10);}
    else if([name isEqual:@"eye"]){CGContextMoveToPoint(c,2,12);CGContextAddQuadCurveToPoint(c,12,-1,22,12);CGContextAddQuadCurveToPoint(c,12,25,2,12);ellipse(c,9,9,6,6);}
    else if([name isEqual:@"bell"]){CGContextMoveToPoint(c,4,17);CGContextAddQuadCurveToPoint(c,7,14,7,8);CGContextAddQuadCurveToPoint(c,7,3,12,3);CGContextAddQuadCurveToPoint(c,17,3,17,8);CGContextAddQuadCurveToPoint(c,17,14,20,17);CGContextClosePath(c);CGContextMoveToPoint(c,9,20);CGContextAddQuadCurveToPoint(c,12,23,15,20);}
    else if([name isEqual:@"refresh"]){CGContextAddArc(c,12,12,8,0.1,5.6,0);line(c,18,3,18,7);line(c,18,7,22,7);}
    else if([name isEqual:@"sticker"]){CGContextAddArc(c,12,12,9,0,6.28318,0);ellipse(c,7,7,2,2);ellipse(c,15,7,2,2);CGContextMoveToPoint(c,7,13);CGContextAddQuadCurveToPoint(c,12,19,17,13);}
    else if([name isEqual:@"add"]){line(c,12,4,12,20);line(c,4,12,20,12);}
    else if([name isEqual:@"remove"]){line(c,6,6,18,18);line(c,18,6,6,18);}
    else if([name isEqual:@"check"]){line(c,4,12,10,18);line(c,10,18,20,6);}
    else if([name isEqual:@"lock"]){CGContextAddRect(c,CGRectMake(5,10,14,11));CGContextMoveToPoint(c,8,10);CGContextAddLineToPoint(c,8,6);CGContextAddQuadCurveToPoint(c,8,2,12,2);CGContextAddQuadCurveToPoint(c,16,2,16,6);CGContextAddLineToPoint(c,16,10);line(c,12,14,12,17);}
    else{ellipse(c,3,3,18,18);line(c,12,10,12,17);ellipse(c,11.5,6,1,1);}
    CGContextStrokePath(c);UIImage *i=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();return i;
}
