#import "QTPTabBarController.h"
#import "QTPListOptions.h"

static const CGFloat kItemWidth = 88;
static const CGFloat kItemSpacing = 14; // 0 would mean the default, which is wider
static const CGFloat kPadding = 5; // between the capsule and the marker of the selected tab
static const CGFloat kBubbleLeading = 20; // of the shrunk capsule

static void *kScrollContext = &kScrollContext;

@interface QTPTabBarController () <UIGestureRecognizerDelegate>
@end

@implementation QTPTabBarController {
	UIView *_capsule; // nil while the bar is the usual one
	UIVisualEffectView *_blur;
	UIView *_marker;
	NSArray<NSString *> *_titles;
	// Shrinking the capsule, before iOS 26.
	UIButton *_bubble; // what it shrinks to, nil until the first time
	UIVisualEffectView *_bubbleBlur;
	BOOL _shrunk;
	UIPanGestureRecognizer *_drag; // finds the page that is being scrolled
	UIScrollView *_scroll; // that page, observed
	CGFloat _offset; // where it was last
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	if (!_titles) [self updateLabels];
}

- (void)viewDidLoad {
	[super viewDidLoad];
	if (@available(iOS 26, *)) {
	} else {
		_drag = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dragged:)];
		_drag.cancelsTouchesInView = NO;
		_drag.delegate = self;
		[self.view addGestureRecognizer:_drag];
	}
	[self updateMinimizing];
}

// The bar shrinks to the selected tab while a page is scrolled down.
- (void)updateMinimizing {
	if (@available(iOS 26, *)) {
		self.tabBarMinimizeBehavior = QTPMinimizesTabBar() ? UITabBarMinimizeBehaviorOnScrollDown : UITabBarMinimizeBehaviorNever;
	} else {
		_drag.enabled = QTPMinimizesTabBar();
		if (!QTPMinimizesTabBar()) [self expandCapsule];
	}
}

- (BOOL)canMinimize {
	if (@available(iOS 26, *)) return UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPhone;
	return _capsule != nil;
}

- (void)updateLabels {
	NSArray<UITabBarItem *> *items = [self.viewControllers valueForKey:@"tabBarItem"];
	if (!_titles) _titles = [items valueForKey:@"title"];
	[items enumerateObjectsUsingBlock:^(UITabBarItem *item, NSUInteger index, BOOL *stop) {
		item.title = QTPShowsTabLabels() ? self->_titles[index] : nil;
		// Still read by VoiceOver.
		item.accessibilityLabel = self->_titles[index];
	}];
	[self.view setNeedsLayout];
}

static UIImageView *ImageViewIn(UIView *view) {
	for (UIView *child in view.subviews) {
		UIImageView *found = [child isKindOfClass:UIImageView.class] ? (UIImageView *)child : ImageViewIn(child);
		if (found.image) return found;
	}
	return nil;
}

// Before iOS 26 the icons stay as high as they were above their names. This moves what is in the buttons,
// all by the same distance, since an image inset of the items does nothing there.
- (void)centerIcons {
	NSArray<UIView *> *buttons = [self buttons];
	CGFloat above = 0;
	NSUInteger count = 0;
	for (UIView *button in buttons) {
		[button layoutIfNeeded];
		UIImageView *icon = ImageViewIn(button);
		if (!icon) continue;
		above += button.bounds.size.height / 2 - CGRectGetMidY([button convertRect:icon.bounds fromView:icon]);
		count++;
	}
	CGFloat down = QTPShowsTabLabels() || !count ? 0 : above / count;
	for (UIView *button in buttons) {
		CGRect bounds = button.bounds;
		bounds.origin.y = -down;
		button.bounds = bounds;
	}
}

- (void)viewDidLayoutSubviews {
	[super viewDidLayoutSubviews];
	if (@available(iOS 26, *)) return;
	// The bottom inset is not known before the window is up.
	if (!_capsule && UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPhone && self.view.window.safeAreaInsets.bottom) {
		[self addCapsule];
	}
	[self.tabBar layoutIfNeeded];
	[self centerIcons];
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
		if ([view isKindOfClass:UIControl.class] && view != _bubble && !view.hidden) [buttons addObject:view];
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
	if (!_marker.hidden) {
		_marker.frame = CGRectOffset(buttons[selected].frame, -around.origin.x, -around.origin.y);
		_marker.layer.cornerRadius = _marker.frame.size.height / 2;
	}
	// The bar puts its buttons back as they were when it lays them out.
	[self applyShrunk];
}

#pragma mark - Shrinking the capsule

- (void)addBubble {
	_bubble = [UIButton buttonWithType:UIButtonTypeCustom];
	_bubble.alpha = 0;
	_bubble.layer.shadowOpacity = 0.22;
	_bubble.layer.shadowRadius = 12;
	_bubble.layer.shadowOffset = CGSizeMake(0, 4);
	[_bubble addTarget:self action:@selector(expandCapsule) forControlEvents:UIControlEventTouchUpInside];

	_bubbleBlur = [[UIVisualEffectView alloc] initWithEffect:_blur.effect];
	_bubbleBlur.userInteractionEnabled = NO;
	_bubbleBlur.clipsToBounds = YES;
	_bubbleBlur.layer.borderWidth = _blur.layer.borderWidth;
	_bubbleBlur.contentView.backgroundColor = _blur.contentView.backgroundColor;
	[_bubble insertSubview:_bubbleBlur atIndex:0];

	// In the bar, so that it leaves with it when a page hides the bar.
	[self.tabBar addSubview:_bubble];
}

// The capsule while the bar is whole, the circle while it is shrunk.
- (void)placeBubble {
	CGRect frame = _capsule.frame;
	if (_shrunk) {
		frame.origin.x = self.tabBar.safeAreaInsets.left + kBubbleLeading;
		frame.size.width = frame.size.height;
	}
	_bubble.frame = frame;
	_bubbleBlur.frame = _bubble.bounds;
	_bubbleBlur.layer.cornerRadius = frame.size.height / 2;
	_bubbleBlur.layer.borderColor = _blur.layer.borderColor;
	_bubble.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:_bubble.bounds cornerRadius:frame.size.height / 2].CGPath;
	[_bubble layoutIfNeeded];
}

- (void)applyShrunk {
	if (!_bubble) return;
	[self placeBubble];
	_bubble.alpha = _shrunk;
	_bubble.userInteractionEnabled = _shrunk;
	_capsule.alpha = !_shrunk;
	for (UIView *button in [self buttons]) button.alpha = !_shrunk;
	[self.tabBar bringSubviewToFront:_bubble];
}

- (void)setShrunk:(BOOL)shrunk {
	if (!_capsule || shrunk == _shrunk) return;
	if (!_bubble) [self addBubble];
	if (shrunk) {
		UIImage *icon = self.selectedViewController.tabBarItem.image;
		icon = [icon imageByApplyingSymbolConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:20]];
		[_bubble setImage:[icon imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate] forState:UIControlStateNormal];
		_bubble.tintColor = self.tabBar.tintColor;
		// Where the animation starts from.
		[self placeBubble];
		[_bubble bringSubviewToFront:_bubble.imageView];
	}
	_shrunk = shrunk;
	[UIView animateWithDuration:0.35 delay:0 usingSpringWithDamping:0.85 initialSpringVelocity:0
	                    options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
	                 animations:^{ [self applyShrunk]; } completion:nil];
}

- (void)expandCapsule {
	[self watch:nil];
	[self setShrunk:NO];
}

- (void)watch:(UIScrollView *)scroll {
	if (scroll == _scroll) return;
	[_scroll removeObserver:self forKeyPath:@"contentOffset" context:kScrollContext];
	_scroll = scroll;
	_offset = scroll.contentOffset.y;
	[scroll addObserver:self forKeyPath:@"contentOffset" options:0 context:kScrollContext];
}

// The page under the finger, if it is long enough to scroll.
- (void)dragged:(UIPanGestureRecognizer *)drag {
	if (drag.state != UIGestureRecognizerStateBegan) return;
	for (UIView *view = [self.view hitTest:[drag locationInView:self.view] withEvent:nil]; view; view = view.superview) {
		if (![view isKindOfClass:UIScrollView.class]) continue;
		UIScrollView *scroll = (UIScrollView *)view;
		UIEdgeInsets insets = scroll.adjustedContentInset;
		if (scroll.contentSize.height + insets.top + insets.bottom <= scroll.bounds.size.height + 40) continue;
		[self watch:scroll];
		return;
	}
}

// As the system does from iOS 26 on: shrunk by scrolling down, whole again at the top or when tapped.
- (void)observeValueForKeyPath:(NSString *)path ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
	if (context != kScrollContext) {
		[super observeValueForKeyPath:path ofObject:object change:change context:context];
		return;
	}
	CGFloat offset = _scroll.contentOffset.y, top = -_scroll.adjustedContentInset.top;
	if (offset <= top + 1) {
		[self setShrunk:NO];
	} else if (offset > _offset && offset > top + 20 && (_scroll.dragging || _scroll.decelerating)) {
		[self setShrunk:YES];
	}
	_offset = offset;
}

// Alongside the scrolling it watches.
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)recognizer shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {
	return recognizer == _drag;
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
	[self expandCapsule];
	[self layOutCapsule];
}

@end
