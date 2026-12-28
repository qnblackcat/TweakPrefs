#import "QTPHeaderView.h"
#import "QTPAppIcon.h"
#import "QTPFooterView.h"
#import "QTPListOptions.h"

static const CGFloat kLogoSize = 80;
static const CGFloat kLogoSpace = 12;
static const CGFloat kTextHeight = 42;
static const CGFloat kSearchBarHeight = 56;
static const CGFloat kNoteHeight = 24;

@implementation QTPHeaderView {
	UIImageView *_logo;
	UILabel *_label;
	UISearchBar *_searchBar;
	NSLayoutConstraint *_labelTop;
	BOOL _hidesLogo;
}

- (instancetype)initWithText:(NSString *)text searchBar:(UISearchBar *)searchBar {
	// A table gives its header the right width but keeps the height.
	if ((self = [super initWithFrame:CGRectMake(0, 0, 320, kLogoSize + kLogoSpace + kTextHeight + (searchBar ? kSearchBarHeight : 0))])) {
		UIImageView *logo = [[UIImageView alloc] initWithImage:QTPAppIconImage(QTPCurrentAppIcon())];
		logo.layer.cornerRadius = 18;
		logo.layer.cornerCurve = kCACornerCurveContinuous;
		logo.clipsToBounds = YES;
		logo.translatesAutoresizingMaskIntoConstraints = NO;
		[self addSubview:logo];

		UILabel *label = [[UILabel alloc] init];
		label.text = text;
		label.font = [UIFont systemFontOfSize:22 weight:UIFontWeightSemibold];
		label.textAlignment = NSTextAlignmentCenter;
		label.adjustsFontSizeToFitWidth = YES;
		label.translatesAutoresizingMaskIntoConstraints = NO;
		[self addSubview:label];

		_labelTop = [label.topAnchor constraintEqualToAnchor:self.topAnchor constant:kLogoSize + kLogoSpace];
		[NSLayoutConstraint activateConstraints:@[
			[logo.topAnchor constraintEqualToAnchor:self.topAnchor],
			[logo.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
			[logo.widthAnchor constraintEqualToConstant:kLogoSize],
			[logo.heightAnchor constraintEqualToConstant:kLogoSize],
			_labelTop,
			[label.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
			[label.widthAnchor constraintLessThanOrEqualToAnchor:self.widthAnchor constant:-40],
		]];
		_logo = logo;
		_label = label;

		if (searchBar) {
			_searchBar = searchBar;
			_showsSearchBar = YES;
			searchBar.translatesAutoresizingMaskIntoConstraints = NO;
			[self addSubview:searchBar];
			[NSLayoutConstraint activateConstraints:@[
				[searchBar.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:8],
				[searchBar.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-8],
				[searchBar.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
				[searchBar.heightAnchor constraintEqualToConstant:kSearchBarHeight],
			]];
		}
	}
	return self;
}

- (void)didMoveToWindow {
	[super didMoveToWindow];
	// Another icon may have been chosen while a different page was on screen.
	if (self.window) _logo.image = QTPAppIconImage(QTPCurrentAppIcon());
}

- (void)setNote:(NSString *)note {
	QTPFooterView *view = [[QTPFooterView alloc] init];
	view.text = note;
	view.blinksUnderscore = YES;
	view.translatesAutoresizingMaskIntoConstraints = NO;
	[self addSubview:view];
	[NSLayoutConstraint activateConstraints:@[
		[view.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
		[view.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
		// It has a margin of its own.
		[view.topAnchor constraintEqualToAnchor:_label.bottomAnchor constant:-2],
		[view.heightAnchor constraintEqualToConstant:32],
	]];
	CGRect frame = self.frame;
	frame.size.height += kNoteHeight;
	self.frame = frame;
}

- (void)updateLogoInTable:(UITableView *)tableView {
	if (_hidesLogo == !QTPShowsLogo()) return;
	_hidesLogo = !QTPShowsLogo();
	_logo.hidden = _hidesLogo || _showsOnlySearchBar;
	_labelTop.constant = _hidesLogo ? 0 : kLogoSize + kLogoSpace;
	[self updateHeight];
	// Only then does the table notice the height.
	tableView.tableHeaderView = self;
}

- (void)listDidScroll:(UIScrollView *)scrollView {
	CGFloat hidden = scrollView.contentOffset.y + scrollView.adjustedContentInset.top;
	CGFloat room = kLogoSize - hidden;
	CGFloat scale = MIN(1, MAX(0.01, room / kLogoSize));
	// Shrinks towards its bottom edge, so that it stays next to the text.
	CGAffineTransform down = CGAffineTransformMakeTranslation(0, kLogoSize * (1 - scale) / 2);
	_logo.transform = CGAffineTransformScale(down, scale, scale);
	_logo.alpha = MIN(1, scale / 0.4);
}

- (void)setShowsOnlySearchBar:(BOOL)only {
	_showsOnlySearchBar = only;
	_logo.hidden = only || _hidesLogo;
	_label.hidden = only;
	[self updateHeight];
}

- (void)setShowsSearchBar:(BOOL)shows {
	_showsSearchBar = shows;
	_searchBar.hidden = !shows;
	[self updateHeight];
}

- (void)updateHeight {
	CGFloat text = (_hidesLogo ? 0 : kLogoSize + kLogoSpace) + kTextHeight;
	CGRect frame = self.frame;
	frame.size.height = (_showsOnlySearchBar ? 0 : text) + (_searchBar && _showsSearchBar ? kSearchBarHeight : 0);
	self.frame = frame;
}

@end
