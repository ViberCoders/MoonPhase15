#import "MPSettings.h"
#import "MPMoon.h"
#import "MPShared.h"

MPSettings MP;

static id MPPref(NSString *key) {
	return CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key, MP_PREFS_ID));
}

static BOOL MPBool(NSString *key, BOOL fallback) {
	id value = MPPref(key);
	return [value respondsToSelector:@selector(boolValue)] ? [value boolValue] : fallback;
}

static double MPNumber(NSString *key, double fallback) {
	id value = MPPref(key);
	return [value respondsToSelector:@selector(doubleValue)] ? [value doubleValue] : fallback;
}

// These defaults must match prefs/Resources/Root.plist.
void MPLoadSettings(void) {
	CFPreferencesAppSynchronize(MP_PREFS_ID);
	MP.enabled = MPBool(@"enabled", YES);
	MP.lock = MPBool(@"showOnLockScreen", YES);
	MP.lockPhoto = MPBool(@"realMoonImage", YES);
	MP.barPhoto = MPBool(@"realMoonImageStatusbar", NO);
	MP.lockBar = MPBool(@"showOnLockScreenStatusBar", YES);
	MP.hideBars = MPBool(@"hideAllStatusbarMoons", NO);
	MP.south = MPBool(@"southernHemisphere", NO);
	MP.left = MPBool(@"leftOfClock", YES);
	MP.headsUp = MPBool(@"fullMoonHeadsUp", YES);
	MP.details = MPBool(@"holdForDetails", YES);
	MP.showName = MPBool(@"detailPhaseName", YES);
	MP.showLit = MPBool(@"detailPercentLit", YES);
	MP.showNext = MPBool(@"detailNextFull", YES);
	MP.showRise = MPBool(@"detailMoonrise", YES);
	MP.showDays = MPBool(@"detailDays", YES);
	// "41.9, -87.7" typed by hand. Anything else means "use the time zone".
	id place = MPPref(@"moonLocation");
	double lat = 0, lon = 0;
	MP.hasPlace = [place isKindOfClass:[NSString class]] && sscanf([place UTF8String], " %lf , %lf", &lat, &lon) == 2
		&& fabs(lat) <= 90 && fabs(lon) <= 180;
	// Or a city picked from the list.
	id zone = MPPref(@"moonZone");
	if (!MP.hasPlace && [zone isKindOfClass:[NSString class]]) MP.hasPlace = MPZonePlace([zone UTF8String], &lat, &lon) != 0;
	MP.animations = MPBool(@"moonAnimations", YES);
	MP.lat = MP.hasPlace ? lat : 0;
	MP.lon = MP.hasPlace ? lon : 0;
	MP.opacity = MPNumber(@"lockScreenOpacity", 100);
	MP.size = MPNumber(@"lockScreenSize", 14.5);
	MP.vertical = MPNumber(@"lockScreenVerticalOffset", 33);
	MP.horizontal = MPNumber(@"lockScreenHorizontalOffset", 25);
}

static void MPCopy(NSDictionary *from, NSString *old, NSMutableDictionary *to, NSString *key) {
	id value = [from objectForKey:old];
	if ([value isKindOfClass:[NSNumber class]]) [to setObject:value forKey:key];
}

static double MPPercent(double fraction) {
	return fraction < 0 ? 0 : fraction > 1 ? 100 : fraction * 100;
}

NSDictionary *MPConvert(NSDictionary *rainwolf, NSDictionary *planet, double screenWidth) {
	NSMutableDictionary *out = [NSMutableDictionary dictionary];
	id v;
	// The Planet build first, so the original's settings win if both exist.
	MPCopy(planet, @"LSEnabled", out, @"showOnLockScreen");
	if ((v = [planet objectForKey:@"LSMoonStyle"])) [out setObject:[NSNumber numberWithBool:[v intValue] == 0] forKey:@"realMoonImage"];
	if ((v = [planet objectForKey:@"SBMoonStyle"])) [out setObject:[NSNumber numberWithBool:[v intValue] == 0] forKey:@"realMoonImageStatusbar"];
	if ((v = [planet objectForKey:@"SBEnabled"])) [out setObject:[NSNumber numberWithBool:![v boolValue]] forKey:@"hideAllStatusbarMoons"];
	if ((v = [planet objectForKey:@"SBPosition"])) [out setObject:[NSNumber numberWithBool:[v intValue] != 2] forKey:@"leftOfClock"];
	if ((v = [planet objectForKey:@"LSSize"])) [out setObject:[NSNumber numberWithDouble:MPSlider([v doubleValue], screenWidth)] forKey:@"lockScreenSize"];
	if ((v = [planet objectForKey:@"LSPositionX"])) [out setObject:[NSNumber numberWithDouble:MPPercent([v doubleValue])] forKey:@"lockScreenHorizontalOffset"];
	if ((v = [planet objectForKey:@"LSPositionY"])) [out setObject:[NSNumber numberWithDouble:MPPercent([v doubleValue])] forKey:@"lockScreenVerticalOffset"];
	for (NSString *key in [NSArray arrayWithObjects:@"enabled", @"showOnLockScreen", @"realMoonImage", @"realMoonImageStatusbar",
		@"showOnLockScreenStatusBar", @"hideAllStatusbarMoons", @"southernHemisphere",
		@"leftOfClock", @"lockScreenSize", @"lockScreenHorizontalOffset", nil]) {
		MPCopy(rainwolf, key, out, key);
	}
	// The original's vertical number was an offset from the clock, not a place on
	// the screen, so it can't be carried over.
	return out;
}

void MPMigrate(double screenWidth) {
	if (MPPref(@"migrated")) return;
	NSDictionary *rainwolf = [NSDictionary dictionaryWithContentsOfFile:@"/var/mobile/Library/Preferences/be.submanifold.phasemoon.plist"];
	NSDictionary *planet = [NSDictionary dictionaryWithContentsOfFile:@"/var/mobile/Library/Preferences/com.planet.moonphase.plist"];
	NSDictionary *found = MPConvert(rainwolf, planet, screenWidth);
	for (NSString *key in found) {
		if (!MPPref(key)) CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)[found objectForKey:key], MP_PREFS_ID);
	}
	CFPreferencesSetAppValue(CFSTR("migrated"), kCFBooleanTrue, MP_PREFS_ID);
	CFPreferencesAppSynchronize(MP_PREFS_ID);
}
