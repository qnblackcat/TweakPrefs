#import <UIKit/UIKit.h>

// The app's logo with a line of text and, if given, a search bar under it, for the top of a list.
// Scrolls away with the list.
@interface QTPHeaderView : UIView

- (instancetype)initWithText:(NSString *)text searchBar:(UISearchBar *)searchBar;

// Small text under the line, with an underscore that blinks like a cursor. Set it before the table gets the
// header, and not together with a search bar.
- (void)setNote:(NSString *)note;

// Leaves only the search bar. The table has to be given the header again to notice.
@property (nonatomic) BOOL showsOnlySearchBar;

// NO takes the search bar away. The table has to be given the header again for this too.
@property (nonatomic) BOOL showsSearchBar;

// Shows or hides the logo as the user chose, leaving the line of text. Call it whenever the page appears.
- (void)updateLogoInTable:(UITableView *)tableView;

// Sizes the logo to the room left under the navigation bar. Call it whenever the list scrolls.
- (void)listDidScroll:(UIScrollView *)scrollView;

@end
