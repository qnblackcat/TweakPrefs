#import <UIKit/UIKit.h>
#import "QTPTweakManager.h"

// Changes that are only shown until Apply is tapped. Shared by a list and the pages opened from it.
@interface QTPPendingChanges : NSObject
@property (nonatomic, strong) NSSet<NSString *> *off; // the libraries to be off, nil when nothing waits
@property (nonatomic, copy) NSDictionary<NSString *, NSArray<NSString *> *> *tweaks; // every one there is
@end

// A list of switches for tweaks or their libraries, with a button that saves the changes, for a respring to use.
// After a change the rows on screen are updated as they are, since loading them again makes the list flash.
@interface QTPSwitchListController : UITableViewController

// The libraries shown as off: see QTPDisabledLibraries(), or what waits to be applied.
@property (nonatomic, copy, readonly) NSSet<NSString *> *disabled;
@property (nonatomic, strong) QTPPendingChanges *pending;

// Makes a change unless one is still going on. `change` is given what to call when it is done.
- (void)runChange:(void (^)(void (^ended)(NSString *error)))change;

// For a change to many tweaks, which takes a while: shows how far it is, and keeps the app going. `then`
// comes after the rows and the header show how things are.
- (void)runBulk:(void (^)(void (^done)(NSString *error)))change then:(void (^)(NSString *error))then;

// Has these libraries shown as off, without changing anything yet.
- (void)setPendingOff:(NSSet<NSString *> *)off;

// Shows things as they are now, in the rows there are.
- (void)refresh;

// For subclasses: what a row is about and how it looks.
- (QTPTweak *)tweakAtIndexPath:(NSIndexPath *)indexPath;
- (NSArray<NSString *> *)librariesAtIndexPath:(NSIndexPath *)indexPath;
- (UIListContentConfiguration *)contentAtIndexPath:(NSIndexPath *)indexPath;
- (BOOL)opensRowAtIndexPath:(NSIndexPath *)indexPath; // whether tapping it leads somewhere. NO unless overridden

@end
