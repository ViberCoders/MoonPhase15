// The status bar moon.
//
// Beside the clock it is part of the clock's own text, so iOS measures and
// centers the two as one. Anything that moves the clock (StatusMod15's order,
// its date format, its timers) moves the moon with it.
//
// The Lock Screen's bar has no clock, so there the moon gets its own view.

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "MPHooks.h"
#import "MPRender.h"
#import "MPSettings.h"

@interface NSObject (MPStatus)
- (UIView *)foregroundView;
@end

static NSHashTable *sClocks, *sBars;       // weak
static char kPlain, kOurs, kBusy, kShown, kBarMoon;

static BOOL MPIsClock(id label) {
	return objc_getAssociatedObject(label, &kOurs) != nil;
}

static BOOL MPWanted(void) {
	return MP.enabled && !MP.hideBars && !(MPLocked() && !MP.lockBar);
}

static NSAttributedString *MPClockText(NSString *plain, UIFont *font, UIColor *color, UIImage *image) {
	CGFloat d = round(font.pointSize);
	NSTextAttachment *moon = [[NSTextAttachment alloc] init];
	moon.image = image;
	// Centered on the digits.
	moon.bounds = CGRectMake(0, (font.capHeight - d) / 2, d, d);
	NSDictionary *look = @{ NSFontAttributeName: font, NSForegroundColorAttributeName: color };
	NSAttributedString *picture = [NSAttributedString attributedStringWithAttachment:moon];
	NSMutableAttributedString *text = [[NSMutableAttributedString alloc] init];
	if (MP.left) {
		[text appendAttributedString:picture];
		[text appendAttributedString:[[NSAttributedString alloc] initWithString:[@" " stringByAppendingString:plain] attributes:look]];
	} else {
		[text appendAttributedString:[[NSAttributedString alloc] initWithString:[plain stringByAppendingString:@" "] attributes:look]];
		[text appendAttributedString:picture];
	}
	[text addAttributes:look range:NSMakeRange(0, text.length)];
	return text;
}

static void (*orig_setText)(UILabel *, SEL, NSString *);

static void MPDecorate(UILabel *label) {
	if (!MPIsClock(label) || objc_getAssociatedObject(label, &kBusy)) return;
	NSString *plain = objc_getAssociatedObject(label, &kPlain);
	if (!plain.length) return;
	UIFont *font = label.font;
	UIColor *color = label.textColor ?: [UIColor whiteColor];
	BOOL has = [label.text rangeOfString:[NSString stringWithFormat:@"%C", (unichar)NSAttachmentCharacter]].location != NSNotFound;
	BOOL wanted = MPWanted() && font;
	UIImage *image = wanted ? MPMoonImage(MPPhaseNow(), round(font.pointSize), MP.barPhoto, color) : nil;
	// Nothing to do is the common case. Touching the label anyway could start a
	// layout that never settles.
	NSArray *look = wanted ? [NSArray arrayWithObjects:plain, font, color, image, [NSNumber numberWithBool:MP.left], nil] : nil;
	if (wanted ? has && [look isEqual:objc_getAssociatedObject(label, &kShown)] : !has) return;
	objc_setAssociatedObject(label, &kBusy, [NSNumber numberWithBool:YES], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
	if (wanted) label.attributedText = MPClockText(plain, font, color, image);
	else orig_setText(label, @selector(setText:), plain);
	objc_setAssociatedObject(label, &kShown, look, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
	[label invalidateIntrinsicContentSize];
	[label.superview setNeedsLayout];
	objc_setAssociatedObject(label, &kBusy, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

// Our picture and its space, taken back off.
static NSString *MPStrip(NSString *text) {
	NSString *mark = [NSString stringWithFormat:@"%C", (unichar)NSAttachmentCharacter];
	if ([text hasPrefix:[mark stringByAppendingString:@" "]]) return [text substringFromIndex:2];
	if ([text hasSuffix:[@" " stringByAppendingString:mark]]) return [text substringToIndex:text.length - 2];
	return text;
}

static void new_setText(UILabel *self, SEL _cmd, NSString *text) {
	if (objc_getAssociatedObject(self, &kBusy)) {
		orig_setText(self, _cmd, text);
		return;
	}
	if (MPIsClock(self)) {
		text = MPStrip(text);
		objc_setAssociatedObject(self, &kPlain, text, OBJC_ASSOCIATION_COPY_NONATOMIC);
	}
	orig_setText(self, _cmd, text);
	MPDecorate(self);
}

// The bar turns black or white, or changes size, after the text is set.
static void (*orig_setTextColor)(UILabel *, SEL, UIColor *);
static void new_setTextColor(UILabel *self, SEL _cmd, UIColor *color) {
	orig_setTextColor(self, _cmd, color);
	MPDecorate(self);
}

static void (*orig_setFont)(UILabel *, SEL, UIFont *);
static void new_setFont(UILabel *self, SEL _cmd, UIFont *font) {
	orig_setFont(self, _cmd, font);
	MPDecorate(self);
}

static void MPAdopt(UILabel *label) {
	if (![label isKindOfClass:[UILabel class]] || MPIsClock(label)) return;
	objc_setAssociatedObject(label, &kOurs, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
	objc_setAssociatedObject(label, &kPlain, MPStrip(label.text), OBJC_ASSOCIATION_COPY_NONATOMIC);
	[sClocks addObject:label];
	MPDecorate(label);
}

// Passed through as a plain pointer: what it returns is iOS's business.
static void *(*orig_applyUpdate)(id, SEL, id, id);
static void *new_applyUpdate(id self, SEL _cmd, id update, id displayItem) {
	void *result = orig_applyUpdate(self, _cmd, update, displayItem);
	// Read the labels as they are, without making ones iOS hasn't needed.
	for (NSString *name in @[@"timeView", @"shortTimeView"]) {
		Ivar ivar = class_getInstanceVariable(object_getClass(self), [@"_" stringByAppendingString:name].UTF8String);
		SEL getter = NSSelectorFromString(name);
		if (ivar) MPAdopt(object_getIvar(self, ivar));
		else if ([self respondsToSelector:getter]) MPAdopt(((id (*)(id, SEL))[self methodForSelector:getter])(self, getter));
	}
	return result;
}

#pragma mark - Lock Screen bar

static BOOL MPShowsClock(UIView *bar) {
	for (UIView *clock in sClocks) {
		if (![clock isDescendantOfView:bar]) continue;
		BOOL visible = YES;
		for (UIView *v = clock; v && v != bar; v = v.superview) {
			if (v.hidden || v.alpha < 0.05) visible = NO;
		}
		if (visible) return YES;
	}
	return NO;
}

// Something in the middle of the bar, such as the padlock.
static UIView *MPMiddle(UIView *bar, UIView *ours) {
	UIView *front = [bar respondsToSelector:@selector(foregroundView)] ? [(id)bar foregroundView] : nil;
	CGFloat middle = bar.bounds.size.width / 2;
	for (UIView *view in front.subviews) {
		if (view == ours || view.hidden || view.alpha < 0.05 || view.bounds.size.width <= 0 || view.bounds.size.width > middle) continue;
		if (CGRectGetMinX(view.frame) < middle && CGRectGetMaxX(view.frame) > middle) return view;
	}
	return nil;
}

static void MPArrangeBar(UIView *bar) {
	UIImageView *moon = objc_getAssociatedObject(bar, &kBarMoon);
	BOOL wanted = MPWanted() && MP.lockBar && MPLocked() && bar.bounds.size.width > 100 && !MPShowsClock(bar);
	if (!wanted) {
		if (moon && !moon.hidden) moon.hidden = YES;
		return;
	}
	if (!moon) {
		moon = [[UIImageView alloc] initWithFrame:CGRectZero];
		moon.userInteractionEnabled = NO;
		objc_setAssociatedObject(bar, &kBarMoon, moon, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
		[bar addSubview:moon];
	}
	CGFloat d = 12, x = (bar.bounds.size.width - d) / 2, y = (MIN(bar.bounds.size.height, 20) - d) / 2;
	UIView *middle = MPMiddle(bar, moon);
	if (middle) x = MP.left ? CGRectGetMinX(middle.frame) - d - 5 : CGRectGetMaxX(middle.frame) + 5;
	UIImage *image = MPMoonImage(MPPhaseNow(), d, MP.barPhoto, [UIColor whiteColor]);
	if (moon.image != image) moon.image = image;
	CGRect frame = CGRectMake(x, y, d, d);
	if (!CGRectEqualToRect(moon.frame, frame)) moon.frame = frame;
	moon.hidden = NO;
}

static void (*orig_barLayout)(UIView *, SEL);
static void new_barLayout(UIView *self, SEL _cmd) {
	orig_barLayout(self, _cmd);
	[sBars addObject:self];
	MPArrangeBar(self);
}

void MPStatusRefresh(void) {
	for (UILabel *clock in sClocks.allObjects) MPDecorate(clock);
	for (UIView *bar in sBars.allObjects) {
		[bar setNeedsLayout];
		MPArrangeBar(bar);
	}
}

void MPStatusStart(void) {
	sClocks = [NSHashTable weakObjectsHashTable];
	sBars = [NSHashTable weakObjectsHashTable];
	Class label = NSClassFromString(@"_UIStatusBarStringView");
	MPHook(label, @selector(setText:), (IMP)new_setText, (IMP *)&orig_setText);
	if (!orig_setText) return;
	MPHook(label, @selector(setTextColor:), (IMP)new_setTextColor, (IMP *)&orig_setTextColor);
	MPHook(label, @selector(setFont:), (IMP)new_setFont, (IMP *)&orig_setFont);
	MPHook(NSClassFromString(@"_UIStatusBarTimeItem"), NSSelectorFromString(@"applyUpdate:toDisplayItem:"), (IMP)new_applyUpdate, (IMP *)&orig_applyUpdate);
	MPHook(NSClassFromString(@"_UIStatusBar"), @selector(layoutSubviews), (IMP)new_barLayout, (IMP *)&orig_barLayout);
}
