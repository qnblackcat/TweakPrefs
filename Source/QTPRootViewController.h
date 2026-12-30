#import "QTPTabViewController.h"

// The list of installed tweaks.
@interface QTPRootViewController : QTPTabViewController <UISearchBarDelegate, UINavigationControllerDelegate>

// Shows a tweak's page from wherever the app is. `name` is an entry's identifier, plist name or
// title. Needs the controller to be in its navigation controller.
- (void)openEntryNamed:(NSString *)name;

// To be called when QTPShowsRespringButton has changed.
- (void)updateRespringButtons;

@end
