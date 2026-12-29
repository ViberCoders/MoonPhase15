#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "MPHooks.h"
#import "MPRender.h"
#import "MPSettings.h"

NSString *const NSFontAttributeName = @"font", *const NSForegroundColorAttributeName = @"color";
static int sFails, sWrites;
#define CHECK(c, what) do { if (c) printf("PASS %s\n", what); else { printf("FAIL %s\n", what); sFails++; } } while (0)

@implementation UIColor
+ (UIColor *)whiteColor { static UIColor *c; if (!c) c = [UIColor new]; return c; }
+ (UIColor *)blackColor { static UIColor *c; if (!c) c = [UIColor new]; return c; }
@end
@implementation UIFont
@synthesize pointSize=_pointSize, capHeight=_capHeight;
@end
@implementation UIImage
@end
@implementation NSTextAttachment
@synthesize image=_image, bounds=_bounds;
@end
@implementation NSAttributedString (Attach)
+ (NSAttributedString *)attributedStringWithAttachment:(NSTextAttachment *)a {
	return [[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"%C", (unichar)NSAttachmentCharacter]];
}
@end
@implementation UIView
@synthesize superview=_superview, subviews=_subviews, hidden=_hidden, userInteractionEnabled=_userInteractionEnabled, alpha=_alpha, frame=_frame;
- (instancetype)initWithFrame:(CGRect)f { self = [super init]; self.frame = f; self.alpha = 1; self.subviews = [NSMutableArray array]; return self; }
- (instancetype)init { return [self initWithFrame:CGRectMake(0, 0, 0, 0)]; }
- (CGRect)bounds { return CGRectMake(0, 0, self.frame.size.width, self.frame.size.height); }
- (void)addSubview:(UIView *)v { v.superview = self; [self.subviews addObject:v]; }
- (BOOL)isDescendantOfView:(UIView *)v { for (UIView *a = self; a; a = a.superview) if (a == v) return YES; return NO; }
- (void)setNeedsLayout {}
- (void)layoutSubviews {}
- (void)invalidateIntrinsicContentSize {}
@end
// The text and the attributed text are one thing, as on iOS.
@implementation UILabel
@synthesize text=_text, font=_font, textColor=_textColor, attributedText=_attributedText;
- (void)setText:(NSString *)t { [_text autorelease]; _text = [t copy]; [_attributedText release]; _attributedText = nil; sWrites++; }
- (void)setAttributedText:(NSAttributedString *)a { [_attributedText autorelease]; _attributedText = [a retain]; [_text autorelease]; _text = [[a string] copy]; sWrites++; }
@end
@implementation UIImageView
@synthesize image=_image;
@end

@interface _UIStatusBarStringView : UILabel
@end
@implementation _UIStatusBarStringView
@end
@interface _UIStatusBarTimeItem : NSObject {
@public
	_UIStatusBarStringView *_timeView;
	_UIStatusBarStringView *_shortTimeView;
}
- (id)applyUpdate:(id)u toDisplayItem:(id)d;
@end
@implementation _UIStatusBarTimeItem
- (id)applyUpdate:(id)u toDisplayItem:(id)d { _timeView.text = u; return nil; }
@end
@interface _UIStatusBar : UIView
@end
@implementation _UIStatusBar
- (UIView *)foregroundView { return [self.subviews objectAtIndex:0]; }
@end

static NSMutableDictionary *sAssoc;
static NSString *assocKey(id o, const void *k) { return [NSString stringWithFormat:@"%p/%p", o, k]; }
void objc_setAssociatedObject(id o, const void *k, id v, int policy) {
	if (!sAssoc) sAssoc = [NSMutableDictionary new];
	if (v) [sAssoc setObject:v forKey:assocKey(o, k)]; else [sAssoc removeObjectForKey:assocKey(o, k)];
}
id objc_getAssociatedObject(id o, const void *k) { return [sAssoc objectForKey:assocKey(o, k)]; }
static BOOL sLocked;
BOOL MPLocked(void) { return sLocked; }
void MPHook(Class cls, SEL sel, IMP replacement, IMP *original) {
	Method m = class_getInstanceMethod(cls, sel);
	if (!m) { printf("FAIL no method %s\n", sel_getName(sel)); sFails++; return; }
	*original = method_getImplementation(m);
	if (!class_addMethod(cls, sel, replacement, method_getTypeEncoding(m))) method_setImplementation(m, replacement);
}
static int sFrame = 1;
double MPPhaseNow(void) { return 0.3; }
UIImage *MPMoonImage(double phase, CGFloat d, BOOL photo, UIColor *color) {
	static NSMutableDictionary *made; if (!made) made = [NSMutableDictionary new];
	NSString *key = [NSString stringWithFormat:@"%d %f %d %p", sFrame, (double)d, photo, color];
	if (![made objectForKey:key]) [made setObject:[UIImage new] forKey:key];
	return [made objectForKey:key];
}

static NSMutableDictionary *sPrefs;
CFTypeRef CFPreferencesCopyAppValue(CFStringRef key, CFStringRef app) { return [[sPrefs objectForKey:(NSString *)key] retain]; }
void CFPreferencesSetAppValue(CFStringRef key, CFTypeRef value, CFStringRef app) { [sPrefs setObject:(id)value forKey:(NSString *)key]; }
static void set(NSString *key, BOOL v) { [sPrefs setObject:[NSNumber numberWithBool:v] forKey:key]; MPLoadSettings(); MPStatusRefresh(); }

int main(int argc, char **argv) {
	[NSAutoreleasePool new];
	sPrefs = [NSMutableDictionary new];
	MPLoadSettings();
	CHECK(MP.enabled && MP.lock && MP.lockPhoto && !MP.barPhoto && MP.left && !MP.hideBars && MP.headsUp && MP.details && MP.opacity == 100, "defaults: status bar minimal, left of clock; Lock Screen photo");
	CHECK(MP.size == 14.5 && MP.vertical == 33 && MP.horizontal == 25, "defaults: size and place");

	// Root.plist must agree with the code.
	NSDictionary *root = [NSDictionary dictionaryWithContentsOfFile:@"../prefs/Resources/Root.plist"];
	for (NSDictionary *item in [root objectForKey:@"items"]) {
		NSString *key = [item objectForKey:@"key"];
		if (key) [sPrefs setObject:[item objectForKey:@"default"] forKey:key];
	}
	MPSettings before = MP;
	MPLoadSettings();
	CHECK(memcmp(&before, &MP, sizeof MP) == 0 && sPrefs.count == 21, "21 settings rows, defaults match the code");
	[sPrefs removeAllObjects];
	MPLoadSettings();

	MPStatusStart();
	_UIStatusBarTimeItem *item = [_UIStatusBarTimeItem new];
	_UIStatusBarStringView *clock = [[_UIStatusBarStringView alloc] init];
	UIFont *font = [UIFont new]; font.pointSize = 12; font.capHeight = 8.5;
	clock.font = font; clock.textColor = [UIColor whiteColor];
	item->_timeView = clock;
	NSString *mark = [NSString stringWithFormat:@"%C", (unichar)NSAttachmentCharacter];
	NSString *left = [mark stringByAppendingString:@" M 12/28 01:48"];
	[item applyUpdate:@"M 12/28 01:48" toDisplayItem:nil];
	CHECK([clock.text isEqualToString:left], "moon joins the clock, on the left");

	sWrites = 0;
	clock.textColor = clock.textColor;
	clock.font = font;
	MPStatusRefresh();
	CHECK(sWrites == 0, "nothing is rewritten when nothing changed (no layout loop)");

	clock.text = left;          // iOS hands our own text back
	CHECK([clock.text isEqualToString:left], "never two moons");
	clock.text = @"01:49";
	CHECK([clock.text isEqualToString:[mark stringByAppendingString:@" 01:49"]], "moon stays when the time changes");

	sWrites = 0; clock.textColor = [UIColor blackColor];
	CHECK(sWrites == 1, "redrawn when the bar changes colour");
	sWrites = 0; sFrame = 3; MPStatusRefresh();
	CHECK(sWrites == 1, "redrawn when the phase moves on");

	set(@"leftOfClock", NO);
	CHECK([clock.text isEqualToString:[@"01:49 " stringByAppendingString:mark]], "can sit on the right");
	set(@"enabled", NO);
	CHECK([clock.text isEqualToString:@"01:49"], "Enable off gives back the plain clock");
	set(@"enabled", YES);
	set(@"hideAllStatusbarMoons", YES);
	CHECK([clock.text isEqualToString:@"01:49"], "Hide status bar moon");
	set(@"hideAllStatusbarMoons", NO);
	CHECK([clock.text hasSuffix:mark], "and back");

	_UIStatusBarStringView *carrier = [[_UIStatusBarStringView alloc] init];
	carrier.text = @"T-Mobile";
	CHECK([carrier.text isEqualToString:@"T-Mobile"], "other status bar text is left alone");

	// The Lock Screen bar: no clock, a padlock in the middle.
	_UIStatusBar *bar = [[_UIStatusBar alloc] initWithFrame:CGRectMake(0, 0, 320, 20)];
	UIView *front = [[UIView alloc] initWithFrame:bar.frame];
	UIView *padlock = [[UIView alloc] initWithFrame:CGRectMake(155, 3, 10, 14)];
	[bar addSubview:front]; [front addSubview:padlock];
	set(@"leftOfClock", YES);
	sLocked = YES; [bar layoutSubviews];
	UIImageView *moon = [bar.subviews lastObject];
	CHECK([moon isKindOfClass:[UIImageView class]] && !moon.hidden && CGRectGetMaxX(moon.frame) <= 155, "Lock Screen bar: moon beside the padlock");
	set(@"showOnLockScreenStatusBar", NO);
	CHECK(moon.hidden, "Lock screen status bar off");
	set(@"showOnLockScreenStatusBar", YES);
	sLocked = NO; [bar layoutSubviews];
	CHECK(moon.hidden, "gone once unlocked");
	sLocked = YES; [front addSubview:clock]; [bar layoutSubviews];
	CHECK(moon.hidden, "no second moon on a bar that has a clock");

	// Old settings.
	NSDictionary *old = [NSDictionary dictionaryWithObjectsAndKeys:[NSNumber numberWithBool:NO], @"leftOfClock",
		[NSNumber numberWithDouble:40], @"lockScreenSize", [NSNumber numberWithDouble:-31], @"lockScreenVerticalOffset", nil];
	NSDictionary *planet = [NSDictionary dictionaryWithObjectsAndKeys:[NSNumber numberWithInt:0], @"SBPosition",
		[NSNumber numberWithInt:1], @"LSMoonStyle", [NSNumber numberWithDouble:0.5], @"LSPositionX", nil];
	NSDictionary *got = MPConvert(old, planet, 320);
	CHECK(![[got objectForKey:@"leftOfClock"] boolValue] && [[got objectForKey:@"lockScreenSize"] doubleValue] == 40, "original's settings carried, and they win");
	CHECK(![[got objectForKey:@"realMoonImage"] boolValue] && [[got objectForKey:@"lockScreenHorizontalOffset"] doubleValue] == 50, "Planet build's settings carried");
	CHECK(![got objectForKey:@"lockScreenVerticalOffset"], "old vertical offset is not reused");
	CHECK(MPConvert(nil, nil, 320).count == 0, "no old settings, nothing written");

	printf("%d failed\n", sFails);
	return sFails != 0;
}
