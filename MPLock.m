// The big moon on the Lock Screen. It lives in the clock's view, so it fades and
// slides with the clock. Tapping it runs through a whole month, or plays the
// animation on a full moon or eclipse night; holding it shows the details.

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "MPDetails.h"
#import "MPEffects.h"
#import "MPHooks.h"
#import "MPMoon.h"
#import "MPRender.h"
#import "MPSettings.h"

@interface MPMoonView : UIImageView <UIGestureRecognizerDelegate> {
@public
	double _offset;          // added to the phase while animating
	NSInteger _step;
	NSTimer *_timer;
	int _kind, _super;       // the animation being played
	__weak UITapGestureRecognizer *_tap;
	__weak UILongPressGestureRecognizer *_hold;
}
- (void)redraw;
- (void)stop;
@end

static NSHashTable *sClockViews;           // weak
static char kMoon;
static const NSInteger kSteps = 116;       // one per photo

@implementation MPMoonView

// What tonight's moon has to show, or -1.
static int MPSpecialNow(int *super) {
	double when = 0;
	*super = 0;
	return MP.animations ? MPSpecialNight([[NSDate date] timeIntervalSince1970], &when, super) : -1;
}

- (void)redraw {
	if (_timer && _kind >= 0) return;       // the animation is drawing
	double phase = fmod(MPPhaseNow() + _offset, 1);
	UIImage *image = MPMoonImage(phase, self.bounds.size.width, MP.lockPhoto, [UIColor whiteColor]);
	int super = 0;
	// The glasses stay on all day.
	if (!_timer && MPSpecialNow(&super) == MPSolar) image = MPEffectImage(image, MPSolar, 0.5);
	if (self.image != image) self.image = image;
}

- (void)stop {
	[_timer invalidate];
	_timer = nil;
	_offset = 0;
	self.transform = CGAffineTransformIdentity;
}

- (void)tick:(NSTimer *)timer {
	++_step;
	if (_kind < 0) {
		_offset = (double)_step / kSteps;
		if (_step >= kSteps || !self.window) [self stop];
		[self redraw];
		return;
	}
	double t = _step / (30 * MP_SECONDS);
	if (t >= 1 || !self.window) {
		[self stop];
		[self redraw];
		return;
	}
	double scale = MPEffectScale(_super, t);
	self.transform = CGAffineTransformMakeScale(scale, scale);
	UIImage *moon = MPMoonImage(MPPhaseNow(), self.bounds.size.width, MP.lockPhoto, [UIColor whiteColor]);
	self.image = MPEffectImage(moon, _kind, t);
}

- (void)tapped {
	if (_timer) return;
	_step = 0;
	_kind = MPSpecialNow(&_super);
	_timer = [NSTimer timerWithTimeInterval:1.0 / (_kind < 0 ? 40 : 30) target:self selector:@selector(tick:) userInfo:nil repeats:YES];
	[[NSRunLoop mainRunLoop] addTimer:_timer forMode:NSRunLoopCommonModes];
}

// The tap is watched from the window, because the moon can sit outside the
// clock's own area. Only taps on the moon count.
- (void)held:(UILongPressGestureRecognizer *)hold {
	if (hold.state == UIGestureRecognizerStateBegan) MPShowDetails(self);
}

- (void)didMoveToWindow {
	[super didMoveToWindow];
	[_tap.view removeGestureRecognizer:_tap];
	[_hold.view removeGestureRecognizer:_hold];
	MPHideDetails();
	if (!self.window) return;
	UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapped)];
	tap.cancelsTouchesInView = NO;
	tap.delegate = self;
	[self.window addGestureRecognizer:tap];
	_tap = tap;
	UILongPressGestureRecognizer *hold = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(held:)];
	hold.cancelsTouchesInView = NO;
	hold.delegate = self;
	[self.window addGestureRecognizer:hold];
	_hold = hold;
	// So that a hold doesn't also start the month.
	[tap requireGestureRecognizerToFail:hold];
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)one shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {
	return one == _hold;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)recognizer shouldReceiveTouch:(UITouch *)touch {
	for (UIView *v = self; v; v = v.superview) if (v.hidden || v.alpha < 0.05) return NO;
	if (recognizer == _hold && !MP.details) return NO;
	return [self pointInside:[touch locationInView:self] withEvent:nil];
}

@end

static void MPPlace(UIView *clock) {
	MPMoonView *moon = objc_getAssociatedObject(clock, &kMoon);
	BOOL wanted = MP.enabled && MP.lock;
	if (!wanted) {
		[moon stop];
		[moon removeFromSuperview];
		objc_setAssociatedObject(clock, &kMoon, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
		MPPlaceHeadsUp(clock, nil);
		return;
	}
	CGSize screen = [UIScreen mainScreen].bounds.size;
	CGFloat width = MIN(screen.width, screen.height), height = MAX(screen.width, screen.height);
	CGFloat d = round(MPDiameter(MP.size, width));
	if (!moon) {
		moon = [[MPMoonView alloc] initWithFrame:CGRectZero];
		moon.userInteractionEnabled = NO;
		objc_setAssociatedObject(clock, &kMoon, moon, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
	}
	if (moon.superview != clock) [clock addSubview:moon];
	// The sliders give the moon's center as a share of the screen. The clock's
	// view spans the screen's width, so only its own origin has to come off.
	CGPoint origin = CGPointMake(clock.center.x - clock.bounds.size.width / 2, clock.center.y - clock.bounds.size.height / 2);
	CGPoint center = CGPointMake(width * MP.horizontal / 100 - origin.x, height * MP.vertical / 100 - origin.y);
	if (!CGSizeEqualToSize(moon.bounds.size, CGSizeMake(d, d))) moon.bounds = CGRectMake(0, 0, d, d);
	if (!CGPointEqualToPoint(moon.center, center)) moon.center = center;
	moon.alpha = MAX(MP.opacity, 10) / 100;
	[moon redraw];
	MPPlaceHeadsUp(clock, moon);
}

static void (*orig_clockLayout)(UIView *, SEL);
static void new_clockLayout(UIView *self, SEL _cmd) {
	orig_clockLayout(self, _cmd);
	[sClockViews addObject:self];
	MPPlace(self);
}

static void (*orig_clockFrame)(UIView *, SEL, CGRect);
static void new_clockFrame(UIView *self, SEL _cmd, CGRect frame) {
	orig_clockFrame(self, _cmd, frame);
	[self setNeedsLayout];
}

void MPLockRefresh(void) {
	for (UIView *clock in sClockViews.allObjects) {
		MPPlace(clock);
		[clock setNeedsLayout];
	}
}

void MPLockStart(void) {
	sClockViews = [NSHashTable weakObjectsHashTable];
	Class clock = NSClassFromString(@"SBFLockScreenDateView");
	MPHook(clock, @selector(layoutSubviews), (IMP)new_clockLayout, (IMP *)&orig_clockLayout);
	MPHook(clock, @selector(setFrame:), (IMP)new_clockFrame, (IMP *)&orig_clockFrame);
}
