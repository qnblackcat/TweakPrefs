#import <UIKit/UIKit.h>

// The icons the user can choose from, as named in Info.plist, one group per design. The first one is the
// app's own.
NSArray<NSArray<NSString *> *> *QTPAppIconGroups(void);
NSString *QTPAppIconGroupTitle(NSInteger group);
NSString *QTPCurrentAppIcon(void);

// The color's name, which the designs share.
NSString *QTPAppIconTitle(NSString *icon);
UIImage *QTPAppIconImage(NSString *icon);

// The color of the current icon, brighter in dark mode. What it colors has to ask again after a
// change of icon.
UIColor *QTPAppIconColor(void);

// The system tells the user about the change. `completion` runs on the main thread.
void QTPSetAppIcon(NSString *icon, void (^completion)(NSError *error));
