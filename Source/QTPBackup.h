#import <Foundation/Foundation.h>

@class QTPEntry;

// The settings of one tweak inside a backup.
@interface QTPBackupItem : NSObject
@property (nonatomic, copy, readonly) NSString *identifier; // QTPEntry's
@property (nonatomic, copy, readonly) NSString *title;
@end

// A file with the settings of one or more tweaks.
@interface QTPBackup : NSObject

@property (nonatomic, copy, readonly) NSString *path;
@property (nonatomic, copy, readonly) NSDate *date;
@property (nonatomic, copy, readonly) NSString *system;      // "iOS 16.3.1"
@property (nonatomic, copy, readonly) NSString *environment; // "rootless" or "roothide"
@property (nonatomic, copy, readonly) NSArray<QTPBackupItem *> *items;
// The one made by -restoreItems:entries:failed:, of what it was about to replace.
@property (nonatomic, readonly) BOOL automatic;
// Whether it comes from the same kind of jailbreak as this one.
@property (nonatomic, readonly) BOOL fitsEnvironment;

// The full path of the directory they are in. Created when it is missing.
+ (NSString *)directory;

// Newest first.
+ (NSArray<QTPBackup *> *)savedBackups;

// Leaves out entries that have nothing saved. nil and an error when none has, or nothing could be written.
+ (instancetype)backUpEntries:(NSArray<QTPEntry *> *)entries error:(NSError **)error;

// Copies a file made on another device to the others. nil when it is not a backup.
+ (instancetype)importFile:(NSURL *)file error:(NSError **)error;

// Puts the items' settings in place of the current ones, which are kept in the automatic backup. NO when
// those could not be kept, and then nothing was changed. `failed` gets the titles of those that were not restored.
- (BOOL)restoreItems:(NSArray<QTPBackupItem *> *)items entries:(NSArray<QTPEntry *> *)entries failed:(NSArray<NSString *> **)failed;

- (BOOL)remove;

@end

// Whether anything the tweak saved can be found. Reads all plists of its bundle.
BOOL QTPHasSettings(QTPEntry *entry);
