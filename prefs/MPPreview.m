#import "MPPreview.h"
#import "MPMoon.h"
#import "MPEffects.h"
#import "MPRender.h"
#import "MPSettings.h"

static UIView *sCover;
static UIImageView *sMoon;
static NSTimer *sTimer;

static UILabel *MPGhost(NSString *text, UIFont *font, CGFloat y, CGFloat width) {
	UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(0, y, width, font.lineHeight)];
	label.text = text;
	label.font = font;
	label.textAlignment = NSTextAlignmentCenter;
	label.textColor = [UIColor colorWithWhite:1 alpha:0.75];
	return label;
}

@implementation MPPreview

+ (void)build:(UIWindow *)window {
	CGSize screen = window.bounds.size;
	sCover = [[UIView alloc] initWithFrame:window.bounds];
	sCover.userInteractionEnabled = NO;       // the slider underneath keeps working
	sCover.backgroundColor = [UIColor colorWithWhite:0 alpha:0.6];
	sCover.alpha = 0;
	// Where the clock and date roughly sit, to judge the place by.
	NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
	formatter.timeStyle = NSDateFormatterShortStyle;
	[sCover addSubview:MPGhost([formatter stringFromDate:[NSDate date]], [UIFont systemFontOfSize:64 weight:UIFontWeightThin], screen.height * 0.08, screen.width)];
	formatter.timeStyle = NSDateFormatterNoStyle;
	[formatter setLocalizedDateFormatFromTemplate:@"EEEEMMMMd"];
	[sCover addSubview:MPGhost([formatter stringFromDate:[NSDate date]], [UIFont systemFontOfSize:19], screen.height * 0.08 + 76, screen.width)];
	sMoon = [[UIImageView alloc] initWithFrame:CGRectZero];
	[sCover addSubview:sMoon];
	[window addSubview:sCover];
}

+ (void)showIn:(UIWindow *)window size:(double)size down:(double)down across:(double)across opacity:(double)opacity {
	if (!window) return;
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(fade) object:nil];
	if (sCover.superview != window) {
		[sCover removeFromSuperview];
		MPLoadSettings();
		[self build:window];
	}
	// The same sums as the Lock Screen uses.
	CGFloat width = MIN(window.bounds.size.width, window.bounds.size.height), height = MAX(window.bounds.size.width, window.bounds.size.height);
	CGFloat d = round(MPDiameter(size, width));
	sMoon.bounds = CGRectMake(0, 0, d, d);
	sMoon.center = CGPointMake(width * across / 100, height * down / 100);
	sMoon.image = MPMoonImage(MPPhaseNow(), d, MP.lockPhoto, [UIColor whiteColor]);
	sMoon.alpha = MAX(opacity, 10) / 100;
	[sCover.layer removeAllAnimations];
	sCover.alpha = 1;
}

+ (void)play:(int)kind super:(int)super in:(UIWindow *)window {
	if (!window) return;
	[self dismiss];
	MPLoadSettings();
	[self build:window];
	CGFloat d = 220;
	sMoon.bounds = CGRectMake(0, 0, d, d);
	sMoon.center = CGPointMake(window.bounds.size.width / 2, window.bounds.size.height / 2 + 40);
	UIImage *moon = MPMoonImage(kind == MPSolar ? 0 : 0.5, d, MP.lockPhoto, [UIColor whiteColor]);
	sCover.backgroundColor = [UIColor colorWithWhite:0 alpha:0.85];
	sCover.alpha = 1;
	__block int step = 0;
	sTimer = [NSTimer timerWithTimeInterval:1.0 / 30 repeats:YES block:^(NSTimer *timer) {
		double t = ++step / (30 * MP_SECONDS), scale = MPEffectScale(super, MIN(t, 1));
		sMoon.transform = CGAffineTransformMakeScale(scale, scale);
		sMoon.image = MPEffectImage(moon, kind, MIN(t, 1));
		if (t >= 1) {
			[timer invalidate];
			[self releaseSoon];
		}
	}];
	[[NSRunLoop mainRunLoop] addTimer:sTimer forMode:NSRunLoopCommonModes];
}

+ (void)releaseSoon {
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(fade) object:nil];
	[self performSelector:@selector(fade) withObject:nil afterDelay:1.5 inModes:@[NSRunLoopCommonModes]];
}

+ (void)fade {
	UIView *cover = sCover;
	[UIView animateWithDuration:0.25 animations:^{ cover.alpha = 0; } completion:^(BOOL finished) {
		// Not if a new drag brought it back meanwhile.
		if (finished && sCover == cover && cover.alpha == 0) [self dismiss];
	}];
}

+ (void)dismiss {
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(fade) object:nil];
	[sTimer invalidate];
	sTimer = nil;
	[sCover removeFromSuperview];
	sCover = nil;
	sMoon = nil;
}

@end
