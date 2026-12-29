// Two one-line rows: a name with a two-way choice, and a name with a slider.

#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <Preferences/PSTableCell.h>
#import <UIKit/UIKit.h>
#import "MPPreview.h"

static PSListController *MPPage(PSSpecifier *specifier) {
	return (PSListController *)specifier.target;
}

@interface MPSegmentCell : PSTableCell
@end

@implementation MPSegmentCell {
	UISegmentedControl *_choice;
}

- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier {
	[super refreshCellContentsWithSpecifier:specifier];
	self.selectionStyle = UITableViewCellSelectionStyleNone;
	NSArray *titles = [specifier propertyForKey:@"titles"];
	if (!_choice) {
		_choice = [[UISegmentedControl alloc] initWithItems:titles];
		[_choice addTarget:self action:@selector(picked) forControlEvents:UIControlEventValueChanged];
		CGRect frame = _choice.frame;
		frame.size.width = 170;
		_choice.frame = frame;
		self.accessoryView = _choice;
	}
	for (NSUInteger i = 0; i < titles.count; i++) [_choice setTitle:titles[i] forSegmentAtIndex:i];
	BOOL value = [[MPPage(specifier) readPreferenceValue:specifier] boolValue];
	NSArray *values = [specifier propertyForKey:@"values"];
	_choice.selectedSegmentIndex = [values[0] boolValue] == value ? 0 : 1;
}

- (void)picked {
	NSArray *values = [self.specifier propertyForKey:@"values"];
	[MPPage(self.specifier) setPreferenceValue:values[_choice.selectedSegmentIndex] specifier:self.specifier];
}

@end

@interface MPSliderCell : PSTableCell
@end

@implementation MPSliderCell {
	UISlider *_slider;
}

- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier {
	[super refreshCellContentsWithSpecifier:specifier];
	self.selectionStyle = UITableViewCellSelectionStyleNone;
	if (!_slider) {
		_slider = [[UISlider alloc] initWithFrame:CGRectZero];
		_slider.maximumValue = 100;
		[_slider addTarget:self action:@selector(moved) forControlEvents:UIControlEventTouchDown | UIControlEventValueChanged];
		[_slider addTarget:self action:@selector(letGo) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
		[self.contentView addSubview:_slider];
	}
	_slider.minimumValue = [[specifier propertyForKey:@"min"] floatValue];
	_slider.value = [[MPPage(specifier) readPreferenceValue:specifier] floatValue];
	_slider.accessibilityLabel = specifier.name;
}

- (void)layoutSubviews {
	[super layoutSubviews];
	CGSize size = self.contentView.bounds.size;
	_slider.frame = CGRectMake(120, 0, size.width - 136, size.height);
}

// The other two values, so the preview shows all three together.
- (double)valueFor:(NSString *)key {
	if ([[self.specifier propertyForKey:@"key"] isEqual:key]) return _slider.value;
	PSListController *page = MPPage(self.specifier);
	for (PSSpecifier *other in page.specifiers) {
		if ([[other propertyForKey:@"key"] isEqual:key]) return [[page readPreferenceValue:other] doubleValue];
	}
	return 0;
}

- (void)moved {
	[MPPreview showIn:self.window size:[self valueFor:@"lockScreenSize"]
		down:[self valueFor:@"lockScreenVerticalOffset"] across:[self valueFor:@"lockScreenHorizontalOffset"]
		opacity:[self valueFor:@"lockScreenOpacity"]];
	// VoiceOver adjusts without touching, so save and time out here too.
	if (!_slider.tracking) [self letGo];
}

- (void)letGo {
	[MPPage(self.specifier) setPreferenceValue:[NSNumber numberWithFloat:_slider.value] specifier:self.specifier];
	[MPPreview releaseSoon];
}

@end
