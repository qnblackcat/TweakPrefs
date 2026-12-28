#import <Preferences/Preferences.h>

// What libprefs, the library inside PreferenceLoader, adds to Preferences.framework.
// It is loaded with dlopen in main.m, so the app still launches and can say so when it is missing.

@interface PSListController (QTPLibPrefs)
- (NSArray *)specifiersFromEntry:(NSDictionary *)entry
    sourcePreferenceLoaderBundlePath:(NSString *)sourceBundlePath
                               title:(NSString *)title;
- (PSViewController *)controllerForSpecifier:(PSSpecifier *)specifier;
@end

@interface PSSpecifier (QTPLibPrefs)
+ (BOOL)environmentPassesPreferenceLoaderFilter:(NSDictionary *)filter;
@end
