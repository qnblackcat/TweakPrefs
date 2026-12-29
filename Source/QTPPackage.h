#import <Foundation/Foundation.h>

// An installed package, as dpkg's database has it. Used by the app and by its helper.
@interface QTPPackage : NSObject

@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *name; // the identifier when it has no name
@property (nonatomic, copy, readonly) NSString *version;
@property (nonatomic, copy, readonly) NSString *architecture;
@property (nonatomic, copy, readonly) NSString *author; // without the mail address, nil when left out
@property (nonatomic, copy, readonly) NSString *section; // nil when left out
@property (nonatomic, copy, readonly) NSString *summary; // the first line of its description, nil when left out
@property (nonatomic, readonly) long long installedSize; // in bytes, 0 when not known
// Names of packages, without versions. Of several that would each do, all are in dependencies.
@property (nonatomic, copy, readonly) NSArray<NSString *> *dependencies;
@property (nonatomic, copy, readonly) NSArray<NSString *> *provides;
@property (nonatomic, copy, readonly) NSString *paragraph; // its part of dpkg's status file

// All of them, sorted by name.
+ (NSArray<QTPPackage *> *)installedPackages;

// nil when it is not installed.
+ (instancetype)packageWithIdentifier:(NSString *)identifier;

// The one with this entry's plist, given QTPEntry's identifier, or nil. Reads through all lists of files.
+ (instancetype)packageOfEntry:(NSString *)entryIdentifier;

// By QTPEntry's identifier, installDate of the package with the plist. Reads through all lists of files.
+ (NSDictionary<NSString *, NSDate *> *)installDatesOfEntries;

// The paths it installed, as dpkg writes them: with /var/jb in front on rootless, without anything on
// roothide. nil when dpkg has no list.
- (NSArray<NSString *> *)files;

// When it was last installed or updated. dpkg keeps no other date. Long ago when it has no list.
- (NSDate *)installDate;

// Whether it has a tweak, a settings page or an app, unlike libraries and command line tools.
- (BOOL)isTweakOrApp;

// The name of the .deb made from it.
- (NSString *)debName;

@end

// Where dpkg keeps the files called <package>.list, <package>.postinst and so on.
NSString *QTPPackageInfoDirectory(void);

// Where exported packages go, as the jailbreak's own tools see it. jbroot() gives the real path.
extern NSString *const QTPExportDirectory;

// The helper's exit code when files of the package were missing and the rest was exported.
enum { QTPExportIncomplete = 3 };
