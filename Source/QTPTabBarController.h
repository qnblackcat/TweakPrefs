#import <UIKit/UIKit.h>

// Before iOS 26 the tab bar floats as a capsule, much like the system's own from then on. It stays the
// usual one on iPad and on iPhones with a Home button, where it has no room below.
@interface QTPTabBarController : UITabBarController

// To be called when QTPShowsTabLabels has changed.
- (void)updateLabels;

// To be called when QTPMinimizesTabBar has changed.
- (void)updateMinimizing;

@end
