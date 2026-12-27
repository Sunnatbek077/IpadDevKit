#import "TGPoll53127.h"
#import "TGAppearance.h"
#include <math.h>

static NSArray *Answers(NSDictionary *p){return [p[@"answers"] isKindOfClass:[NSArray class]]?p[@"answers"]:@[];}
static BOOL Chosen(NSDictionary *p){for(NSDictionary *a in Answers(p))if([a[@"chosen"] boolValue])return YES;return NO;}
static BOOL Closed(NSDictionary *p){return [p[@"closed"] boolValue]||([p[@"closeDate"] doubleValue]>0&&[p[@"closeDate"] doubleValue]<=[[NSDate date] timeIntervalSince1970]);}
BOOL TG27PollCanVote(NSDictionary *p){return [p[@"id"] unsignedLongLongValue]&&Answers(p).count&&!Closed(p)&&!(Chosen(p)&&([p[@"quiz"] boolValue]||[p[@"revotingDisabled"] boolValue]));}
BOOL TG27PollOptionsValid(NSDictionary *p,NSArray *options){
 if(!TG27PollCanVote(p)||![options isKindOfClass:[NSArray class]]||options.count>100||(![p[@"multiple"] boolValue]&&options.count>1))return NO;
 if(!options.count)return Chosen(p)&&![p[@"quiz"] boolValue]&&![p[@"revotingDisabled"] boolValue];
 NSMutableSet *seen=[NSMutableSet new];for(id token in options){if(![token isKindOfClass:[NSData class]]||![token length]||[token length]>100||[seen containsObject:token])return NO;BOOL found=NO;for(NSDictionary *a in Answers(p))if([a[@"option"] isEqual:token]){found=YES;break;}if(!found)return NO;[seen addObject:token];}return YES;
}
static CGFloat TextHeight(NSString *s,CGFloat w,UIFont *f){if(![s isKindOfClass:[NSString class]])return 0;return ceil([s boundingRectWithSize:CGSizeMake(MAX(1,w),CGFLOAT_MAX) options:NSStringDrawingUsesLineFragmentOrigin|NSStringDrawingUsesFontLeading attributes:@{NSFontAttributeName:f} context:nil].size.height);}
static UIFont *QuestionFont(void){return [UIFont boldSystemFontOfSize:TGThemeFontSize()];}
static UIFont *OptionFont(void){return [UIFont systemFontOfSize:TGThemeFontSize()];}
static CGFloat QuestionHeight(NSDictionary *p,CGFloat w){return MAX(22,TextHeight(p[@"question"],w,QuestionFont()));}
static CGFloat RowHeight(NSDictionary *a,CGFloat w){return MAX(48,TextHeight(a[@"text"],w-78,OptionFont())+22);}
static CGFloat SolutionHeight(NSDictionary *p,CGFloat w){return [p[@"solution"] length]?TextHeight(p[@"solution"],w,[UIFont systemFontOfSize:13])+8:0;}
CGFloat TG27PollHeight(NSDictionary *p,CGFloat w){
 if(!Answers(p).count)return 0;CGFloat h=QuestionHeight(p,w)+26;for(NSDictionary *a in Answers(p))h+=RowHeight(a,w);return h+22+SolutionHeight(p,w)+44+([p[@"public"] boolValue]?44:0);
}
@interface TG27Answer : UIButton
@property(nonatomic,strong) UILabel *check,*answer,*percent;
@property(nonatomic,strong) UIView *track,*fill;
@end
@implementation TG27Answer
- (void)setHighlighted:(BOOL)highlighted{[super setHighlighted:highlighted];self.alpha=highlighted?.65:1.0;}
- (instancetype)initWithFrame:(CGRect)f{if((self=[super initWithFrame:f])){self.check=[UILabel new];self.check.textAlignment=NSTextAlignmentCenter;self.answer=[UILabel new];self.answer.numberOfLines=0;self.percent=[UILabel new];self.percent.textAlignment=NSTextAlignmentRight;self.track=[UIView new];self.fill=[UIView new];self.track.layer.cornerRadius=2;self.fill.layer.cornerRadius=2;for(UIView *v in @[self.check,self.answer,self.percent,self.track,self.fill]){v.userInteractionEnabled=NO;[self addSubview:v];}}return self;}
@end
@interface TGPoll53127 ()
@property(nonatomic,strong) NSDictionary *poll;
@property(nonatomic,strong) NSMutableSet *selected;
@property(nonatomic,strong) UILabel *question,*subtitle,*total,*solution;
@property(nonatomic,strong) NSMutableArray *buttons;
@property(nonatomic,strong) UIButton *submit,*refresh,*retract,*voters;
@property(nonatomic) NSUInteger themeRevision;
@end
@implementation TGPoll53127
- (instancetype)initWithFrame:(CGRect)f{if((self=[super initWithFrame:f])){self.selected=[NSMutableSet new];self.buttons=[NSMutableArray new];self.question=[UILabel new];self.question.numberOfLines=0;self.subtitle=[UILabel new];self.total=[UILabel new];self.solution=[UILabel new];self.solution.numberOfLines=0;for(UILabel *l in @[self.question,self.subtitle,self.total,self.solution]){l.userInteractionEnabled=NO;[self addSubview:l];}self.submit=[self button:@"Vote" action:@selector(vote)];self.refresh=[self button:@"Refresh" action:@selector(refreshTap)];self.retract=[self button:@"Undo vote" action:@selector(retractTap)];self.voters=[self button:@"View voters" action:@selector(votersTap)];}return self;}
- (UIButton *)button:(NSString *)title action:(SEL)sel{UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:title forState:UIControlStateNormal];b.titleLabel.font=[UIFont boldSystemFontOfSize:13];[b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];[self addSubview:b];return b;}
- (void)configure:(NSDictionary *)p{
 if(p&&[self.poll isEqual:p]&&self.themeRevision==TGThemeRevision()){[self updateSelection];return;}self.themeRevision=TGThemeRevision();
 if(![self.poll[@"id"] isEqual:p[@"id"]]||![self.poll[@"answers"] isEqual:p[@"answers"]]){[self.selected removeAllObjects];for(NSDictionary *a in Answers(p))if([p[@"multiple"] boolValue]&&[a[@"chosen"] boolValue])[self.selected addObject:a[@"option"]];}
 self.poll=p;self.hidden=!Answers(p).count;self.question.font=QuestionFont();self.question.text=p[@"question"];self.question.textColor=TGThemeColor(@"text");self.subtitle.font=self.total.font=self.solution.font=[UIFont systemFontOfSize:13];self.subtitle.textColor=self.total.textColor=self.solution.textColor=TGThemeColor(@"secondary");self.subtitle.text=[NSString stringWithFormat:@"%@ · %@",[p[@"quiz"] boolValue]?@"Quiz":@"Poll",Closed(p)?@"Closed":([p[@"public"] boolValue]?@"Public":@"Anonymous")];self.total.text=p[@"total"]?[NSString stringWithFormat:@"%@ voters",p[@"total"]]:@"Results not available";self.solution.text=p[@"solution"];
 NSArray *answers=Answers(p);while(self.buttons.count<answers.count){TG27Answer *b=[[TG27Answer alloc]initWithFrame:CGRectZero];[b addTarget:self action:@selector(answerTap:) forControlEvents:UIControlEventTouchUpInside];[self addSubview:b];[self.buttons addObject:b];}for(NSUInteger i=0;i<self.buttons.count;i++){TG27Answer *b=self.buttons[i];b.hidden=i>=answers.count;b.tag=i;if(!b.hidden){NSDictionary *a=answers[i];b.answer.text=a[@"text"];b.answer.font=OptionFont();b.answer.textColor=TGThemeColor(@"text");b.check.font=[UIFont boldSystemFontOfSize:18];b.percent.font=[UIFont boldSystemFontOfSize:12];b.track.backgroundColor=[TGThemeColor(@"secondary") colorWithAlphaComponent:.2];b.fill.backgroundColor=TGThemeColor(@"accent");b.enabled=TG27PollCanVote(p);b.accessibilityLabel=a[@"text"];}}
 [self updateSelection];[self setNeedsLayout];
}
- (void)updateSelection{BOOL multi=[self.poll[@"multiple"] boolValue],can=TG27PollCanVote(self.poll);NSUInteger i=0;for(NSDictionary *a in Answers(self.poll)){TG27Answer *b=self.buttons[i++];BOOL checked=multi&&can?[self.selected containsObject:a[@"option"]]:[a[@"chosen"] boolValue];b.enabled=can;b.check.text=[a[@"correct"] boolValue]?@"✓":(checked?@"✓":@"○");b.check.textColor=TGThemeColor([a[@"correct"] boolValue]?@"accent":checked?@"accent":@"secondary");b.accessibilityTraits=UIAccessibilityTraitButton|(checked?UIAccessibilityTraitSelected:0)|(!can?UIAccessibilityTraitNotEnabled:0);b.accessibilityValue=checked?@"Selected":@"Not selected";}
 self.submit.hidden=!(multi&&can);self.submit.enabled=self.selected.count>0;self.retract.hidden=!(can&&Chosen(self.poll)&&![self.poll[@"quiz"] boolValue]&&![self.poll[@"revotingDisabled"] boolValue]);self.voters.hidden=![self.poll[@"public"] boolValue];for(UIButton *b in @[self.submit,self.refresh,self.retract,self.voters])b.tintColor=TGThemeColor(@"accent");}
- (void)answerTap:(TG27Answer *)b{NSArray *a=Answers(self.poll);if(!TG27PollCanVote(self.poll)||b.tag<0||(NSUInteger)b.tag>=a.count)return;NSData *token=a[b.tag][@"option"];if(!token)return;if([self.poll[@"multiple"] boolValue]){if([self.selected containsObject:token])[self.selected removeObject:token];else [self.selected addObject:token];[self updateSelection];}else if(self.action)self.action(@[token]);}
- (void)vote{NSMutableArray *tokens=[NSMutableArray new];for(NSDictionary *a in Answers(self.poll))if([self.selected containsObject:a[@"option"]])[tokens addObject:a[@"option"]];if(TG27PollOptionsValid(self.poll,tokens)&&self.action)self.action(tokens);}
- (void)votersTap{if([self.poll[@"public"] boolValue]&&self.votersAction)self.votersAction();}
- (void)refreshTap{if(self.action)self.action(nil);}
- (void)retractTap{if(TG27PollOptionsValid(self.poll,@[])&&self.action)self.action(@[]);}
- (void)layoutSubviews{[super layoutSubviews];CGFloat w=CGRectGetWidth(self.bounds),y=0,h=QuestionHeight(self.poll,w);self.question.frame=CGRectMake(0,y,w,h);y+=h;self.subtitle.frame=CGRectMake(0,y,w,22);y+=26;NSUInteger i=0;double total=[self.poll[@"total"] doubleValue];for(NSDictionary *a in Answers(self.poll)){TG27Answer *b=self.buttons[i++];CGFloat rh=RowHeight(a,w);b.frame=CGRectMake(0,y,w,rh);b.check.frame=CGRectMake(0,0,26,rh-8);b.answer.frame=CGRectMake(30,0,MAX(1,w-78),rh-12);BOOL known=a[@"voters"]!=nil&&total>0;double fraction=known?MAX(0,MIN(1,[a[@"voters"] doubleValue]/total)):0;b.percent.text=known?[NSString stringWithFormat:@"%.0f%%",100*fraction]:@"";b.percent.textColor=TGThemeColor(@"secondary");b.percent.frame=CGRectMake(MAX(0,w-44),0,44,rh-8);b.track.hidden=b.fill.hidden=!known;b.track.frame=CGRectMake(30,rh-8,MAX(0,w-30),4);b.fill.frame=CGRectMake(30,rh-8,MAX(0,w-30)*fraction,4);y+=rh;}self.total.frame=CGRectMake(0,y,w,22);y+=22;CGFloat sh=SolutionHeight(self.poll,w);self.solution.frame=CGRectMake(0,y,w,sh);y+=sh;NSUInteger count=1+!self.submit.hidden+!self.retract.hidden;CGFloat bw=w/count,x=0;for(UIButton *b in @[self.submit,self.retract,self.refresh])if(!b.hidden){b.frame=CGRectMake(x,y,bw,44);x+=bw;}if(!self.voters.hidden)self.voters.frame=CGRectMake(0,y+44,w,44);}
@end
