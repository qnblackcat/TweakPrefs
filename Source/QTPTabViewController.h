#import <UIKit/UIKit.h>

// The list of a tab, with small text at its end unless that is turned off in the Advanced tab.
@interface QTPTabViewController : UITableViewController

// nil for none.
- (void)setFooterText:(NSString *)text;

@end
