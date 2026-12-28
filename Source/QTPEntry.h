#import <UIKit/UIKit.h>

// One PreferenceLoader entry: a plist in /Library/PreferenceLoader/Preferences.
@interface QTPEntry : NSObject

// The plist's path inside that directory, without the extension. The same from launch to launch.
@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *title;
@property (nonatomic, strong, readonly) UIImage *icon; // nil when the tweak ships none
@property (nonatomic, copy, readonly) NSDictionary *properties;
@property (nonatomic, copy, readonly) NSString *plistName;       // without the extension
@property (nonatomic, copy, readonly) NSString *sourceDirectory; // where the plist is

// nil when the entry names no bundle, or when the bundle it names is not installed.
@property (nonatomic, copy, readonly) NSString *bundleName;
@property (nonatomic, copy, readonly) NSString *bundlePath;

// The icon and title, for a cell.
- (UIListContentConfiguration *)listContent;

// Every entry meant for this iOS version, sorted by title.
+ (NSArray<QTPEntry *> *)installedEntries;

@end
