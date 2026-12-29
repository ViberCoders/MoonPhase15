// The details card and the full moon heads-up. Everything is worked out on the phone.

#import <objc/runtime.h>
#import "MPDetails.h"
#import "MPEffects.h"
#import "MPMoon.h"
#import "MPRender.h"
#import "MPSettings.h"
#import "MPShared.h"

static NSString *MPNameOfFull(double when) {
	char name[48];
	MPFullName(when, name, sizeof name);
	return [NSString stringWithUTF8String:name];
}

static NSString *MPDay(double when, NSString *template) {
	NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
	[formatter setLocalizedDateFormatFromTemplate:template];
	return [formatter stringFromDate:[NSDate dateWithTimeIntervalSince1970:when]];
}

// "F Jan 22": TH and SU tell Thursday and Sunday apart.
static NSString *MPDate(double when) {
	static NSString *const days[] = { @"SU", @"M", @"T", @"W", @"TH", @"F", @"S" };
	NSDate *date = [NSDate dateWithTimeIntervalSince1970:when];
	NSInteger weekday = [[NSCalendar currentCalendar] component:NSCalendarUnitWeekday fromDate:date];
	return [NSString stringWithFormat:@"%@ %@", days[weekday - 1], MPDay(when, @"MMMd")];
}

// Whole calendar days from one moment to another.
static NSInteger MPDaysBetween(double from, double to) {
	NSCalendar *calendar = [NSCalendar currentCalendar];
	NSDate *a = [calendar startOfDayForDate:[NSDate dateWithTimeIntervalSince1970:from]];
	NSDate *b = [calendar startOfDayForDate:[NSDate dateWithTimeIntervalSince1970:to]];
	return [calendar components:NSCalendarUnitDay fromDate:a toDate:b options:0].day;
}

static NSString *MPRiseLine(double now) {
	double lat = MP.lat, lon = MP.lon;
	if (!MP.hasPlace && !MPZonePlace([[NSTimeZone localTimeZone].name UTF8String], &lat, &lon)) return nil;
	double rise = MPNextRise(now, lat, lon);
	if (!rise) return nil;
	NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
	formatter.timeStyle = NSDateFormatterShortStyle;
	NSString *time = [formatter stringFromDate:[NSDate dateWithTimeIntervalSince1970:rise]];
	NSInteger days = MPDaysBetween(now, rise);
	NSString *when = days == 0 ? @"" : days == 1 ? @" tomorrow" : [@" " stringByAppendingString:MPDate(rise)];
	return [NSString stringWithFormat:@"Moonrise %@%@", time, when];
}

static NSString *MPDaysLine(double now) {
	double next = MPNextPhase(now, 0.5), last = MPNextPhase(now - 31 * 86400, 0.5), after;
	while ((after = MPNextPhase(last + 86400, 0.5)) <= now) last = after;
	NSInteger since = MPDaysBetween(last, now), until = MPDaysBetween(now, next);
	return [NSString stringWithFormat:@"%ld %@ since full \u00b7 %ld until next", (long)since, since == 1 ? @"day" : @"days", (long)until];
}

// Below the moon, or above it if there is no room, and always on the screen.
static CGPoint MPBeside(CGRect moon, CGSize size, CGRect screen) {
	CGFloat x = MIN(MAX(CGRectGetMidX(moon), size.width / 2 + 8), screen.size.width - size.width / 2 - 8);
	CGFloat y = CGRectGetMaxY(moon) + 8 + size.height / 2;
	if (y + size.height / 2 > screen.size.height - 8) y = MAX(CGRectGetMinY(moon) - 8 - size.height / 2, size.height / 2 + 8);
	return CGPointMake(x, y);
}

static UILabel *MPPill(void) {
	UILabel *label = [[UILabel alloc] init];
	label.textAlignment = NSTextAlignmentCenter;
	label.textColor = [UIColor whiteColor];
	label.backgroundColor = [UIColor colorWithWhite:0 alpha:0.72];
	label.layer.cornerRadius = 14;
	label.layer.masksToBounds = YES;
	return label;
}

@interface MPCard : NSObject <UIGestureRecognizerDelegate>
@end

static UILabel *sCard;
static UITapGestureRecognizer *sAway;
static MPCard *sOwner;

void MPHideDetails(void) {
	[NSObject cancelPreviousPerformRequestsWithTarget:sOwner];
	[sAway.view removeGestureRecognizer:sAway];
	[sCard removeFromSuperview];
	sCard = nil;
	sAway = nil;
}

@implementation MPCard
- (void)hide { MPHideDetails(); }
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)one shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {
	return YES;
}
@end

void MPShowDetails(UIView *moon) {
	MPHideDetails();
	UIWindow *window = moon.window;
	if (!window || !MP.details) return;
	double now = [[NSDate date] timeIntervalSince1970], phase = MPPhase(now);
	NSMutableArray *lines = [NSMutableArray array];
	if (MP.showName) [lines addObject:[NSString stringWithUTF8String:MPPhaseName(phase)]];
	if (MP.showLit) [lines addObject:[NSString stringWithFormat:@"%.0f%% lit", MPLit(phase) * 100]];
	NSString *rise = MP.showRise ? MPRiseLine(now) : nil;
	if (rise) [lines addObject:rise];
	if (MP.showDays) [lines addObject:MPDaysLine(now)];
	if (MP.showNext) {
		double full = MPNextPhase(now, 0.5);
		[lines addObject:[NSString stringWithFormat:@"%@ \u00b7 %@", MPNameOfFull(full), MPDate(full)]];
	}
	if (!lines.count) return;
	if (!sOwner) sOwner = [[MPCard alloc] init];
	sCard = MPPill();
	sCard.numberOfLines = 0;
	sCard.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
	sCard.text = [lines componentsJoinedByString:@"\n"];
	CGSize text = [sCard sizeThatFits:CGSizeMake(window.bounds.size.width - 40, CGFLOAT_MAX)];
	CGSize size = CGSizeMake(text.width + 28, text.height + 20);
	sCard.bounds = CGRectMake(0, 0, size.width, size.height);
	sCard.center = MPBeside([moon convertRect:moon.bounds toView:window], size, window.bounds);
	[window addSubview:sCard];
	// Any tap puts it away, and so does waiting.
	sAway = [[UITapGestureRecognizer alloc] initWithTarget:sOwner action:@selector(hide)];
	sAway.cancelsTouchesInView = NO;
	sAway.delegate = sOwner;
	[window addGestureRecognizer:sAway];
	[sOwner performSelector:@selector(hide) withObject:nil afterDelay:6 inModes:@[NSRunLoopCommonModes]];
}

@interface MPHeadsUp : UILabel <UIGestureRecognizerDelegate> {
@public
	NSString *_night;
	__weak UITapGestureRecognizer *_tap;
}
@end

@implementation MPHeadsUp

- (void)dismiss {
	CFPreferencesSetAppValue(CFSTR("headsUpDismissed"), (__bridge CFStringRef)_night, MP_PREFS_ID);
	CFPreferencesAppSynchronize(MP_PREFS_ID);
	self.hidden = YES;
}

// Watched from the window, like the moon's own taps.
- (void)didMoveToWindow {
	[super didMoveToWindow];
	[_tap.view removeGestureRecognizer:_tap];
	if (!self.window) return;
	UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismiss)];
	tap.cancelsTouchesInView = NO;
	tap.delegate = self;
	[self.window addGestureRecognizer:tap];
	_tap = tap;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)recognizer shouldReceiveTouch:(UITouch *)touch {
	for (UIView *v = self; v; v = v.superview) if (v.hidden || v.alpha < 0.05) return NO;
	return [self pointInside:[touch locationInView:self] withEvent:nil];
}

@end

static char kHeadsUp;

void MPPlaceHeadsUp(UIView *clock, UIView *moon) {
	MPHeadsUp *label = objc_getAssociatedObject(clock, &kHeadsUp);
	double when = 0;
	int super = 0, kind = moon && MP.headsUp ? MPSpecialNight([[NSDate date] timeIntervalSince1970], &when, &super) : -1;
	NSString *night = kind >= 0 ? MPDay(when, @"yyyyMMdd") : nil;
	NSString *dismissed = night ? CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("headsUpDismissed"), MP_PREFS_ID)) : nil;
	if (!night || [night isEqual:dismissed]) {
		[label removeFromSuperview];
		objc_setAssociatedObject(clock, &kHeadsUp, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
		return;
	}
	if (!label) {
		label = [[MPHeadsUp alloc] init];
		label.textAlignment = NSTextAlignmentCenter;
		label.textColor = [UIColor whiteColor];
		label.backgroundColor = [UIColor colorWithWhite:0 alpha:0.55];
		label.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
		label.layer.cornerRadius = 14;
		label.layer.masksToBounds = YES;
		objc_setAssociatedObject(clock, &kHeadsUp, label, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
	}
	label->_night = night;
	NSString *news = kind == MPSolar ? @"Solar Eclipse on Earth today"
		: kind == MPLunarTotal ? @"Total Lunar Eclipse tonight"
		: kind == MPLunarPartial ? @"Partial Lunar Eclipse tonight"
		: kind == MPLunarShade ? @"Lunar Eclipse tonight"
		: [MPNameOfFull(when) stringByAppendingString:@" tonight"];
	NSString *text = [news stringByAppendingString:@"  \u2715"];
	if (![label.text isEqual:text]) label.text = text;
	CGSize size = CGSizeMake(ceil([label sizeThatFits:CGSizeMake(400, 28)].width) + 22, 28);
	if (!CGSizeEqualToSize(label.bounds.size, size)) label.bounds = CGRectMake(0, 0, size.width, size.height);
	// Placed by the screen, then turned into the clock's own coordinates.
	CGPoint origin = CGPointMake(clock.center.x - clock.bounds.size.width / 2, clock.center.y - clock.bounds.size.height / 2);
	CGRect onScreen = CGRectOffset(moon.frame, origin.x, origin.y);
	CGPoint at = MPBeside(onScreen, size, [UIScreen mainScreen].bounds);
	CGPoint center = CGPointMake(at.x - origin.x, at.y - origin.y);
	if (!CGPointEqualToPoint(label.center, center)) label.center = center;
	if (label.superview != clock) [clock addSubview:label];
}
