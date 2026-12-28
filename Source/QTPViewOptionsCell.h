#import <UIKit/UIKit.h>
#import "QTPListOptions.h"

// The row at the top of a list of tweaks that opens a menu, wherever it is tapped, with the ways to lay
// out the list. What is chosen is on the right.
@interface QTPViewOptionsCell : UITableViewCell

// `modeChanged` is called after another way was chosen, `indexChanged` after the letters down the edge
// were turned on or off.
- (void)showOptionsOfList:(QTPList)list modeChanged:(void (^)(void))modeChanged indexChanged:(void (^)(void))indexChanged;

@end
