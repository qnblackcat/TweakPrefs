#import "QTPTabBarController.h"
#import "QTPListOptions.h"

static const CGFloat kItemWidth = 88;
static const CGFloat kItemSpacing = 14; // 0 would mean the default, which is wider
static const CGFloat kPadding = 5; // between the capsule and the marker of the selected tab

@implementation QTPTabBarController {
	UIView *_capsule; // nil while the bar is the usual one
	UIVisualEffectView *_blur;
	UIView *_marker;
	NSArray<NSString *> *_titles;
	BOOL _iconsCentered;
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	if (!_titles) [self updateLabels];
}

- (void)updateLabels {
	NSArray<UITabBarItem *> *items = [self.viewControllers valueForKey:@"tabBarItem"];
	if (!_titles) _titles = [items valueForKey:@"title"];
	[items enumerateObjectsUsingBlock:^(UITabBarItem *item, NSUInteger index, BOOL *stop) {
		item.title = QTPShowsTabLabels() ? self->_titles[index] : nil;
		// Still read by VoiceOver.
		item.accessibilityLabel = self->_titles[index];
		item.imageInsets = UIEdgeInsetsZero;
	}];
	_iconsCentered = NO;
	[self.view setNeedsLayout];
}

static UIImageView *ImageViewIn(UIView *view) {
	for (UIView *child in view.subviews) {
		UIImageView *found = [child isKindOfClass:UIImageView.class] ? (UIImageView *)child : ImageViewIn(child);
		if (found.image) return found;
	}
	return nil;
}

// Before iOS 26 an icon may stay where it was above its name. Measured, since that differs.
- (void)centerIcons {
	NSArray<UIView *> *buttons = [self buttons];
	if (QTPShowsTabLabels() || _iconsCentered || buttons.count != self.viewControllers.count) return;
	[buttons enumerateObjectsUsingBlock:^(UIView *button, NSUInteger index, BOOL *stop) {
		UIImageView *icon = ImageViewIn(button);
		if (!icon) return;
		CGRect frame = [button convertRect:icon.bounds fromView:icon];
		CGFloat down = CGRectGetMidY(button.bounds) - CGRectGetMidY(frame);
		self.viewControllers[index].tabBarItem.imageInsets = UIEdgeInsetsMake(down, 0, -down, 0);
	}];
	_iconsCentered = YES;
}

- (void)viewDidLayoutSubviews {
	[super viewDidLayoutSubviews];
	if (@available(iOS 26, *)) return;
	// The bottom inset is not known before the window is up.
	if (!_capsule && UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPhone && self.view.window.safeAreaInsets.bottom) {
		[self addCapsule];
	}
	[self.tabBar layoutIfNeeded];
	if (self.view.window) [self centerIcons];
	[self layOutCapsule];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previous {
	[super traitCollectionDidChange:previous];
	// A layer's color does not follow dark mode by itself.
	[self layOutCapsule];
}

- (void)addCapsule {
	UITabBarAppearance *appearance = [[UITabBarAppearance alloc] init];
	[appearance configureWithTransparentBackground];
	appearance.stackedItemPositioning = UITabBarItemPositioningCentered;
	appearance.stackedItemWidth = kItemWidth;
	appearance.stackedItemSpacing = kItemSpacing;
	for (UITabBarItemAppearance *item in @[appearance.stackedLayoutAppearance, appearance.inlineLayoutAppearance, appearance.compactInlineLayoutAppearance]) {
		item.normal.iconColor = UIColor.labelColor;
		item.normal.titleTextAttributes = @{NSForegroundColorAttributeName: UIColor.labelColor};
	}
	self.tabBar.standardAppearance = appearance;
	self.tabBar.scrollEdgeAppearance = appearance;

	_capsule = [[UIView alloc] init];
	_capsule.userInteractionEnabled = NO;
	_capsule.layer.shadowOpacity = 0.22;
	_capsule.layer.shadowRadius = 12;
	_capsule.layer.shadowOffset = CGSizeMake(0, 4);

	_blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]];
	_blur.clipsToBounds = YES;
	_blur.layer.borderWidth = 1 / UIScreen.mainScreen.scale;
	// The material alone is as gray as the page behind it in light mode.
	_blur.contentView.backgroundColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *traits) {
		return traits.userInterfaceStyle == UIUserInterfaceStyleDark ? UIColor.clearColor : [UIColor colorWithWhite:1 alpha:0.7];
	}];
	[_capsule addSubview:_blur];

	_marker = [[UIView alloc] init];
	_marker.backgroundColor = UIColor.tertiarySystemFillColor;
	[_blur.contentView addSubview:_marker];

	[self.tabBar insertSubview:_capsule atIndex:0];
}

// The buttons of the bar, from left to right.
- (NSArray<UIView *> *)buttons {
	NSMutableArray<UIView *> *buttons = [NSMutableArray array];
	for (UIView *view in self.tabBar.subviews) {
		if ([view isKindOfClass:UIControl.class] && !view.hidden) [buttons addObject:view];
	}
	[buttons sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
		return [@(a.frame.origin.x) compare:@(b.frame.origin.x)];
	}];
	return buttons;
}

- (void)layOutCapsule {
	NSArray<UIView *> *buttons = [self buttons];
	if (!_capsule || !buttons.count) return;
	CGRect around = CGRectNull;
	for (UIView *button in buttons) around = CGRectUnion(around, button.frame);
	around = CGRectInset(around, -kPadding, -kPadding);

	_capsule.frame = around;
	_blur.frame = _capsule.bounds;
	_blur.layer.cornerRadius = around.size.height / 2;
	_blur.layer.borderColor = [UIColor.separatorColor resolvedColorWithTraitCollection:self.traitCollection].CGColor;
	_capsule.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:_capsule.bounds cornerRadius:around.size.height / 2].CGPath;
	[self.tabBar sendSubviewToBack:_capsule];

	NSUInteger selected = self.selectedIndex;
	_marker.hidden = selected >= buttons.count;
	if (_marker.hidden) return;
	_marker.frame = CGRectOffset(buttons[selected].frame, -around.origin.x, -around.origin.y);
	_marker.layer.cornerRadius = _marker.frame.size.height / 2;
}

#pragma mark - Moving the marker

- (void)tabBar:(UITabBar *)tabBar didSelectItem:(UITabBarItem *)item {
	// UITabBarController has this method, but does not declare it.
	if ([UITabBarController instancesRespondToSelector:_cmd]) [super tabBar:tabBar didSelectItem:item];
	// The new tab is selected only after this.
	dispatch_async(dispatch_get_main_queue(), ^{
		[UIView animateWithDuration:0.25 animations:^{ [self layOutCapsule]; }];
	});
}

- (void)setSelectedViewController:(UIViewController *)controller {
	[super setSelectedViewController:controller];
	[self layOutCapsule];
}

@end
