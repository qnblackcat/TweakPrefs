#import <UIKit/UIKit.h>

// Small parts that several pages share.

// An alert with only an OK button.
void QTPShowMessage(NSString *title, NSString *message, UIViewController *presenter);

// Opens a page from `current`, unless another one is already opening: a second tap during the
// transition would push the page twice.
void QTPPushPage(UIViewController *page, UIViewController *current);

// Gives a row an SF Symbol. Titles stay in line whatever the width of the symbols.
void QTPSetSymbol(UIListContentConfiguration *content, NSString *symbol);

UIActivityIndicatorView *QTPSpinner(void);

UISearchBar *QTPSearchBar(id<UISearchBarDelegate> delegate);

// A table header with the search bar at its top, as wide as the rows.
UIView *QTPSearchHeader(UISearchBar *searchBar, CGFloat height);
