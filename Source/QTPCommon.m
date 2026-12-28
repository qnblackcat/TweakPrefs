#import "QTPCommon.h"
#import "QTPText.h"

void QTPShowMessage(NSString *title, NSString *message, UIViewController *presenter) {
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"OK") style:UIAlertActionStyleDefault handler:nil]];
	[presenter presentViewController:alert animated:YES completion:nil];
}

void QTPPushPage(UIViewController *page, UIViewController *current) {
	UINavigationController *navigation = current.navigationController;
	if (navigation.topViewController == current) [navigation pushViewController:page animated:YES];
}

void QTPSetSymbol(UIListContentConfiguration *content, NSString *symbol) {
	content.image = [UIImage systemImageNamed:symbol];
	content.imageProperties.reservedLayoutSize = CGSizeMake(28, 0);
}

UIActivityIndicatorView *QTPSpinner(void) {
	UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
	[spinner startAnimating];
	return spinner;
}

UISearchBar *QTPSearchBar(id<UISearchBarDelegate> delegate) {
	UISearchBar *searchBar = [[UISearchBar alloc] init];
	searchBar.searchBarStyle = UISearchBarStyleMinimal;
	searchBar.placeholder = QTPText(@"Search");
	searchBar.autocorrectionType = UITextAutocorrectionTypeNo;
	searchBar.delegate = delegate;
	return searchBar;
}

UIView *QTPSearchHeader(UISearchBar *searchBar, CGFloat height) {
	UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, height)];
	header.preservesSuperviewLayoutMargins = YES;
	searchBar.translatesAutoresizingMaskIntoConstraints = NO;
	[header addSubview:searchBar];
	[NSLayoutConstraint activateConstraints:@[
		// The bar keeps 8 points free on either side of its field.
		[searchBar.leadingAnchor constraintEqualToAnchor:header.layoutMarginsGuide.leadingAnchor constant:-8],
		[searchBar.trailingAnchor constraintEqualToAnchor:header.layoutMarginsGuide.trailingAnchor constant:8],
		[searchBar.topAnchor constraintEqualToAnchor:header.topAnchor],
		[searchBar.heightAnchor constraintEqualToConstant:56],
	]];
	return header;
}
