#import <UIKit/UIKit.h>
#import "QTPTweakManager.h"

// A list of switches for tweaks or their libraries, with a button to apply the changes by a respring.
// After a change the rows on screen are updated as they are, since loading them again makes the list flash.
@interface QTPSwitchListController : UITableViewController

@property (nonatomic, copy, readonly) NSSet<NSString *> *disabled; // see QTPDisabledLibraries()

// Makes a change unless one is still going on. `change` is given what to call when it is done.
- (void)runChange:(void (^)(void (^ended)(NSString *error)))change;

// Shows things as they are now, in the rows there are.
- (void)refresh;

// For subclasses: what a row is about and how it looks.
- (QTPTweak *)tweakAtIndexPath:(NSIndexPath *)indexPath;
- (NSArray<NSString *> *)librariesAtIndexPath:(NSIndexPath *)indexPath;
- (UIListContentConfiguration *)contentAtIndexPath:(NSIndexPath *)indexPath;
- (BOOL)opensRowAtIndexPath:(NSIndexPath *)indexPath; // whether tapping it leads somewhere. NO unless overridden

@end
