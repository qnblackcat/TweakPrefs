#import <UIKit/UIKit.h>

// The rootController of every tweak page. In Settings that is a PSRootController, a navigation
// controller, and Preferences.framework sends it messages without checking who it is.
@interface QTPNavigationController : UINavigationController
@end
