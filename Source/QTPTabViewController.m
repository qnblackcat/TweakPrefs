#import "QTPTabViewController.h"
#import "QTPFooterView.h"
#import "QTPListOptions.h"

@implementation QTPTabViewController {
	QTPFooterView *_footer;
}

- (void)viewDidLoad {
	[super viewDidLoad];
	// Pages opened from here only get the arrow, since a name beside it would push their title aside.
	self.navigationItem.backButtonDisplayMode = UINavigationItemBackButtonDisplayModeMinimal;
	_footer = [[QTPFooterView alloc] init];
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	// May have been changed in the Advanced tab.
	[self showFooter];
}

- (void)setFooterText:(NSString *)text {
	_footer.text = text;
	[self showFooter];
}

- (void)showFooter {
	BOOL shows = _footer.text.length && QTPShowsFootnote();
	if (!shows) {
		if (self.tableView.tableFooterView) self.tableView.tableFooterView = nil;
		return;
	}
	// A table gives its footer the right width but keeps the height.
	CGFloat width = self.view.bounds.size.width, height = [_footer heightForWidth:width];
	if (self.tableView.tableFooterView == _footer && _footer.frame.size.height == height) return;
	_footer.frame = CGRectMake(0, 0, width, height);
	self.tableView.tableFooterView = _footer;
}

@end
