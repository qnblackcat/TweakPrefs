#import <UIKit/UIKit.h>
#import "QTPListOptions.h"
#import "QTPMenuCell.h"

// The row at the top of a list of tweaks with the ways to lay out the list.
@interface QTPViewOptionsCell : QTPMenuCell

// `modeChanged` is called after another way was chosen, `indexChanged` after the letters down the edge
// were turned on or off.
- (void)showOptionsOfList:(QTPList)list modeChanged:(void (^)(void))modeChanged indexChanged:(void (^)(void))indexChanged;

@end
