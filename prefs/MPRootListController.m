#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <CoreLocation/CoreLocation.h>
#import <UIKit/UIKit.h>
#import "MPEffects.h"
#import "MPMoon.h"
#import "MPSettings.h"
#import "MPShared.h"
#import "MPPreview.h"
#import <notify.h>

// Lets this bundle's own "why we ask" text be used inside Settings.
@interface CLLocationManager (MoonPhase15)
- (instancetype)initWithEffectiveBundlePath:(NSString *)path;
@end

@interface MPRootListController : PSListController <CLLocationManagerDelegate>
@end

@implementation MPRootListController {
	CLLocationManager *_finder;
}

static void MPSave(NSString *key, NSString *value) {
	CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFStringRef)value, MP_PREFS_ID);
}

static void MPSaved(void) {
	CFPreferencesAppSynchronize(MP_PREFS_ID);
	notify_post(MP_CHANGED);
}

// "Chicago (America)"
static NSString *MPCity(NSString *zone) {
	NSArray *parts = [[zone stringByReplacingOccurrencesOfString:@"_" withString:@" "] componentsSeparatedByString:@"/"];
	return [NSString stringWithFormat:@"%@ (%@)", parts.lastObject, parts.firstObject];
}

// The list of cities, sorted by name, "Automatic" first.
- (NSArray *)zoneValues {
	NSMutableArray *zones = [NSMutableArray array];
	for (int i = 0; i < MPZoneCount(); i++) [zones addObject:[NSString stringWithUTF8String:MPZoneName(i)]];
	[zones sortUsingComparator:^NSComparisonResult(NSString *a, NSString *b) { return [MPCity(a) localizedCompare:MPCity(b)]; }];
	[zones insertObject:@"" atIndex:0];
	return zones;
}

- (NSArray *)zoneTitles {
	NSMutableArray *titles = [NSMutableArray array];
	for (NSString *zone in [self zoneValues]) [titles addObject:zone.length ? MPCity(zone) : @"Automatic"];
	return titles;
}

// Picking a city replaces what Find Me saved.
- (void)setCity:(id)value specifier:(PSSpecifier *)specifier {
	MPSave(@"moonLocation", @"");
	[self setPreferenceValue:value specifier:specifier];
	MPSaved();
	[self reloadSpecifiers];
}

- (NSString *)placeNote {
	MPLoadSettings();
	NSString *zone = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("moonZone"), MP_PREFS_ID));
	NSString *found = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("moonLocation"), MP_PREFS_ID));
	if (found.length) return [@"Using your location: " stringByAppendingString:found];
	if (zone.length) return [@"Using " stringByAppendingString:MPCity(zone)];
	return [@"Using your time zone: " stringByAppendingString:MPCity([NSTimeZone localTimeZone].name)];
}

- (void)findMe {
	if (!_finder) {
		if ([CLLocationManager instancesRespondToSelector:@selector(initWithEffectiveBundlePath:)])
			_finder = [[CLLocationManager alloc] initWithEffectiveBundlePath:[NSBundle bundleForClass:self.class].bundlePath];
		else _finder = [[CLLocationManager alloc] init];
		_finder.delegate = self;
		_finder.desiredAccuracy = kCLLocationAccuracyKilometer;
	}
	[_finder requestWhenInUseAuthorization];
	[_finder startUpdatingLocation];
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(notFound) object:nil];
	[self performSelector:@selector(notFound) withObject:nil afterDelay:20];
}

- (void)stopFinding {
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(notFound) object:nil];
	[_finder stopUpdatingLocation];
}

- (void)notFound {
	[self stopFinding];
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Couldn't find you"
		message:@"Pick a city instead." preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
	[self presentViewController:alert animated:YES completion:nil];
}

- (void)locationManager:(CLLocationManager *)manager didUpdateLocations:(NSArray *)locations {
	CLLocation *here = locations.lastObject;
	if (!here) return;
	[self stopFinding];
	// Two decimals is about a kilometre, which is plenty for moonrise.
	MPSave(@"moonLocation", [NSString stringWithFormat:@"%.2f, %.2f", here.coordinate.latitude, here.coordinate.longitude]);
	MPSave(@"moonZone", @"");
	MPSaved();
	[self reloadSpecifiers];
}

- (void)locationManager:(CLLocationManager *)manager didFailWithError:(NSError *)error {
	if (error.code != kCLErrorLocationUnknown) [self notFound];   // unknown means "still looking"
}

- (void)preview {
	UIAlertController *list = [UIAlertController alertControllerWithTitle:nil message:nil preferredStyle:UIAlertControllerStyleActionSheet];
	NSArray *names = @[ @"Wolf", @"Snow", @"Worm", @"Pink", @"Flower", @"Strawberry", @"Buck", @"Sturgeon", @"Corn", @"Hunter's",
		@"Beaver", @"Cold", @"Harvest", @"Blue", @"Total Lunar Eclipse", @"Partial Lunar Eclipse", @"Penumbral Lunar Eclipse",
		@"Solar Eclipse", @"Super" ];
	for (int kind = 0; kind < MPKinds; kind++) {
		[list addAction:[UIAlertAction actionWithTitle:names[kind] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
			[MPPreview play:kind super:kind == MPPlain in:self.view.window];
		}]];
	}
	[list addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
	list.popoverPresentationController.sourceView = self.view;
	list.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds), CGRectGetMidY(self.view.bounds), 1, 1);
	[self presentViewController:list animated:YES completion:nil];
}

- (NSArray *)specifiers {
	if (!_specifiers) {
		_specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
		[[self specifierForID:@"place"] setProperty:[self placeNote] forKey:@"footerText"];
		NSString *version = [MP_VERSION stringByReplacingOccurrencesOfString:@"~" withString:@" "];
		[[self specifierForID:@"about"] setProperty:[@"Inspired by rainwolf\nMoonPhase15 " stringByAppendingString:version] forKey:@"footerText"];
	}
	return _specifiers;
}

// "Show Moon" is stored the original's way, as "hide".
- (id)readInverted:(PSSpecifier *)specifier {
	return [NSNumber numberWithBool:![[self readPreferenceValue:specifier] boolValue]];
}

- (void)setInverted:(id)value specifier:(PSSpecifier *)specifier {
	[self setPreferenceValue:[NSNumber numberWithBool:![value boolValue]] specifier:specifier];
}

- (void)viewWillDisappear:(BOOL)animated {
	[MPPreview dismiss];
	[self stopFinding];
	[super viewWillDisappear:animated];
}

// Icon and name at the top.
- (void)viewDidLoad {
	[super viewDidLoad];
	UIImage *icon = [UIImage imageNamed:@"icon" inBundle:[NSBundle bundleForClass:self.class] compatibleWithTraitCollection:nil];
	UIImageView *image = [[UIImageView alloc] initWithImage:icon];
	[image.widthAnchor constraintEqualToConstant:26].active = YES;
	[image.heightAnchor constraintEqualToConstant:26].active = YES;
	UILabel *name = [[UILabel alloc] init];
	name.text = @"MoonPhase15";
	name.font = [UIFont boldSystemFontOfSize:17];
	UIStackView *title = [[UIStackView alloc] initWithArrangedSubviews:@[image, name]];
	title.spacing = 7;
	title.alignment = UIStackViewAlignmentCenter;
	self.navigationItem.titleView = title;
}

@end
