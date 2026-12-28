#import "QTPFooterView.h"

static const NSTimeInterval kBlinkInterval = 0.5;
static const CGFloat kMargin = 8;
static const CGFloat kSideMargins = 40;

@implementation QTPFooterView {
	UILabel *_label;
	NSTimer *_timer;
	BOOL _underscoreHidden;
}

- (instancetype)init {
	if ((self = [super initWithFrame:CGRectZero])) {
		UILabel *label = [[UILabel alloc] init];
		// Digits of one width, so that numbers that change do not move the text.
		label.font = [UIFont monospacedDigitSystemFontOfSize:[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote].pointSize weight:UIFontWeightRegular];
		label.textColor = UIColor.secondaryLabelColor;
		label.textAlignment = NSTextAlignmentCenter;
		label.numberOfLines = 2;
		label.adjustsFontSizeToFitWidth = YES;
		label.translatesAutoresizingMaskIntoConstraints = NO;
		[self addSubview:label];
		[NSLayoutConstraint activateConstraints:@[
			[label.topAnchor constraintEqualToAnchor:self.topAnchor constant:kMargin],
			[label.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
			[label.widthAnchor constraintLessThanOrEqualToAnchor:self.widthAnchor constant:-kSideMargins],
		]];
		_label = label;
	}
	return self;
}

- (void)setText:(NSString *)text {
	_text = [text copy];
	[self updateLabel];
}

- (CGFloat)heightForWidth:(CGFloat)width {
	return ceil([_label sizeThatFits:CGSizeMake(width - kSideMargins, CGFLOAT_MAX)].height) + 2 * kMargin;
}

- (void)setBlinksUnderscore:(BOOL)blinks {
	_blinksUnderscore = blinks;
	[self updateTimer];
}

// Only blinks while it can be seen: another tab or page takes the view out of its window.
- (void)didMoveToWindow {
	[super didMoveToWindow];
	[self updateTimer];
}

- (void)updateTimer {
	[_timer invalidate];
	_timer = nil;
	_underscoreHidden = NO;
	[self updateLabel];
	if (!_blinksUnderscore || !self.window) return;

	__weak QTPFooterView *weakSelf = self;
	_timer = [NSTimer timerWithTimeInterval:kBlinkInterval repeats:YES block:^(NSTimer *timer) {
		[weakSelf blink];
	}];
	// The common modes include scrolling.
	[NSRunLoop.mainRunLoop addTimer:_timer forMode:NSRunLoopCommonModes];
}

- (void)blink {
	_underscoreHidden = !_underscoreHidden;
	[self updateLabel];
}

- (void)updateLabel {
	NSRange underscore = [_text rangeOfString:@"_"];
	if (!_text || !_underscoreHidden || underscore.location == NSNotFound) {
		_label.text = _text;
		return;
	}
	// Transparent and not removed, so that the text around it stays in place.
	NSMutableAttributedString *text = [[NSMutableAttributedString alloc] initWithString:_text
	                                                                         attributes:@{NSForegroundColorAttributeName: UIColor.secondaryLabelColor}];
	[text addAttribute:NSForegroundColorAttributeName value:UIColor.clearColor range:underscore];
	_label.attributedText = text;
}

@end
