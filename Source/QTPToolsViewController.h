#import "QTPTabViewController.h"
#import "QTPTools.h"

// The Tools tab: respring, reboot and the like. Everything asks before it runs.
@interface QTPToolsViewController : QTPTabViewController

// The same as tapping its row.
- (void)askToRunTool:(QTPTool)tool;

@end
