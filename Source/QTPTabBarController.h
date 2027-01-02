#import <UIKit/UIKit.h>

// Before iOS 26 the tab bar floats as a capsule, much like the system's own from then on. It stays the
// usual one on iPad and on iPhones with a Home button, where it has no room below.
@interface QTPTabBarController : UITabBarController

// To be called when QTPShowsTabLabels has changed.
- (void)updateLabels;

// To be called when QTPMinimizesTabBar has changed.
- (void)updateMinimizing;

// Whether the bar here can shrink: an iPhone from iOS 26 on, or one with the capsule.
- (BOOL)canMinimize;

// Brings a shrunk capsule back, as when another page comes up. Does nothing from iOS 26 on.
- (void)expandCapsule;

@end
