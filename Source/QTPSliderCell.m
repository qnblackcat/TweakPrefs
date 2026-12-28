// PLSliderCell.m from PreferenceLoader (LGPL v3), converted to ARC and renamed.
#import "QTPSliderCell.h"
#import <Preferences/Preferences.h>
#import <QuartzCore/QuartzCore.h>

@interface PSTableCell (QTPSliderCell)
+ (Class)alternativeCellClass;
- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier;
@end

@interface PSControlTableCell (QTPSliderCell)
- (UIControl *)newControl;
@end

// Preferences swaps PSSliderTableCell for its alternativeCellClass even when a specifier asks for
// it by name, so the original is only reachable through a subclass that offers no alternative.
@interface QTPSliderCell : PSSliderTableCell
@end

@implementation QTPSliderCell {
	UILabel *_valueLabel; // nil when the row does not ask for its value
}

+ (Class)alternativeCellClass {
	return Nil;
}

- (UIControl *)newControl {
	UIControl *control = [super newControl];
	[control addTarget:self action:@selector(qtp_updateValueLabel) forControlEvents:UIControlEventValueChanged];
	// A segmented slider settles on its segment after the finger is lifted.
	[control addTarget:self
	            action:@selector(qtp_sliderReleased)
	  forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
	return control;
}

- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier {
	[super refreshCellContentsWithSpecifier:specifier];
	[self qtp_configureValueLabelForSpecifier:specifier];
}

- (void)setValue:(id)value {
	[super setValue:value];
	[self qtp_updateValueLabel];
}

- (void)qtp_sliderReleased {
	dispatch_async(dispatch_get_main_queue(), ^{
		[self qtp_updateValueLabel];
		// Commits now rather than at the next touch.
		[CATransaction flush];
	});
}

// UISlider still accepts setShowValue:, but its iOS 27 appearance no longer draws the number. As an
// accessory view the label makes the content view, and the slider pinned to it, narrower.
- (void)qtp_configureValueLabelForSpecifier:(PSSpecifier *)specifier {
	if (![[specifier propertyForKey:@"showValue"] boolValue]) {
		if (_valueLabel) {
			self.accessoryView = nil;
			_valueLabel = nil;
		}
		return;
	}

	if (!_valueLabel) {
		_valueLabel = [[UILabel alloc] init];
		_valueLabel.font = [UIFont monospacedDigitSystemFontOfSize:17 weight:UIFontWeightRegular];
		_valueLabel.textAlignment = NSTextAlignmentRight;
		_valueLabel.textColor = UIColor.labelColor;
		_valueLabel.adjustsFontSizeToFitWidth = YES;
	}

	// Wide enough for the longest value, so the slider does not change length while dragging.
	BOOL segmented = [[specifier propertyForKey:@"isSegmented"] boolValue];
	CGFloat width = 0;
	for (NSString *key in @[@"min", @"max"]) {
		double limit = [[specifier propertyForKey:key] doubleValue];
		NSString *text = segmented ? [NSString stringWithFormat:@"%.0f", limit]
		                           : [NSString stringWithFormat:@"%.2f", limit];
		width = MAX(width, [text sizeWithAttributes:@{NSFontAttributeName: _valueLabel.font}].width);
	}
	_valueLabel.frame = CGRectMake(0, 0, MAX(ceil(width), 30), 24);
	if (self.accessoryView != _valueLabel) self.accessoryView = _valueLabel;
	[self qtp_updateValueLabel];
}

- (void)qtp_updateValueLabel {
	if (!_valueLabel || ![self.control isKindOfClass:UISlider.class]) return;
	// At most two decimals, and none that are zero: 6, 0.5, 0.25.
	long long hundredths = llround(((UISlider *)self.control).value * 100.0);
	int decimals = hundredths % 100 == 0 ? 0 : (hundredths % 10 == 0 ? 1 : 2);
	_valueLabel.text = [NSString stringWithFormat:@"%.*f", decimals, hundredths / 100.0];
	// On iOS 27 the new text is not drawn until something else on screen changes.
	[_valueLabel setNeedsDisplay];
}

@end

NSUInteger QTPRestoreSliderCells(NSArray *specifiers, NSBundle *bundle) {
	// Asked of the class rather than of the version: no alternative means the original is in use.
	if (![PSSliderTableCell respondsToSelector:@selector(alternativeCellClass)]) return 0;
	if (![PSSliderTableCell alternativeCellClass]) return 0;

	NSString *path = bundle.bundlePath;
	if (!path || bundle == NSBundle.mainBundle || [path hasPrefix:@"/System/"]) return 0;

	NSUInteger restored = 0;
	for (PSSpecifier *specifier in specifiers) {
		if (specifier.cellType != PSSliderCell) continue;
		if ([specifier propertyForKey:PSCellClassKey]) continue;
		[specifier setProperty:QTPSliderCell.class forKey:PSCellClassKey];
		restored++;
	}
	return restored;
}
