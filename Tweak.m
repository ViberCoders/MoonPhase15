// MoonPhase15: the phase of the moon in the status bar and on the Lock Screen.
// Runs in SpringBoard only, which also draws the status bar inside apps.

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <notify.h>
#import <substrate.h>
#import "MPHooks.h"
#import "MPMoon.h"
#import "MPSettings.h"
#import "MPShared.h"

@interface NSObject (MoonPhase15)
+ (id)sharedInstance;
- (BOOL)isUILocked;
@end

// Only methods that exist are hooked, so a missing one switches a feature off
// instead of crashing.
void MPHook(Class cls, SEL sel, IMP replacement, IMP *original) {
	if (cls && class_getInstanceMethod(cls, sel)) MSHookMessageEx(cls, sel, replacement, original);
	else NSLog(@"[MoonPhase15] not found: %@ %@", NSStringFromClass(cls), NSStringFromSelector(sel));
}

static BOOL sStarted;

BOOL MPLocked(void) {
	// Asking before SpringBoard has finished starting would be too early.
	if (!sStarted) return NO;
	id manager = [NSClassFromString(@"SBLockScreenManager") sharedInstance];
	return [manager respondsToSelector:@selector(isUILocked)] && [manager isUILocked];
}

static void MPRefresh(void) {
	sStarted = YES;
	MPLoadSettings();
	MPStatusRefresh();
	MPLockRefresh();
}

static void MPSoon(NSTimeInterval delay) {
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ MPRefresh(); });
}

__attribute__((constructor)) static void MPInit(void) {
	@autoreleasepool {
		MPLoadSettings();
		MPStatusStart();
		MPLockStart();
		int token;
		notify_register_dispatch(MP_CHANGED, &token, dispatch_get_main_queue(), ^(int t) { MPRefresh(); });
		// Locking and unlocking change which bars show the moon.
		notify_register_dispatch("com.apple.springboard.lockstate", &token, dispatch_get_main_queue(), ^(int t) {
			MPRefresh();
			MPSoon(0.5);
		});
		notify_register_dispatch("com.apple.springboard.hasBlankedScreen", &token, dispatch_get_main_queue(), ^(int t) { MPRefresh(); });
		dispatch_async(dispatch_get_main_queue(), ^{
			MPMigrate(MIN([UIScreen mainScreen].bounds.size.width, [UIScreen mainScreen].bounds.size.height));
			MPSoon(3);
		});
	}
}
