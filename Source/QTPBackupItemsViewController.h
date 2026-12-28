#import <UIKit/UIKit.h>

@class QTPBackup;

// Tweaks to pick from: those in a backup, to restore, or without one those installed, to back up.
@interface QTPBackupItemsViewController : UITableViewController
- (instancetype)initWithBackup:(QTPBackup *)backup title:(NSString *)title;
@end
