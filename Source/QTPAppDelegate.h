#import <UIKit/UIKit.h>

@interface QTPAppDelegate : UIResponder <UIApplicationDelegate>
// Set by the scene delegate. Preference bundles written before scenes ask the app delegate for it.
@property (nonatomic, strong) UIWindow *window;
@end

@interface QTPSceneDelegate : UIResponder <UIWindowSceneDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
