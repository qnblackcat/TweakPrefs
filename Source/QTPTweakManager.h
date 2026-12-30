#import <Foundation/Foundation.h>
#import "QTPPackage.h"

// Turning tweaks off and on, for the whole device.

// Whether the Tools tab lets the user do that. Off unless turned on.
BOOL QTPManagesTweaks(void);
void QTPSetManagesTweaks(BOOL manages);

// Whether what it relies on is installed.
BOOL QTPCanManageTweaks(void);

// A package with libraries that are loaded into other processes.
@interface QTPTweak : NSObject

@property (nonatomic, strong, readonly) QTPPackage *package;
@property (nonatomic, copy, readonly) NSArray<NSString *> *libraries; // see QTPDiversion.h
@property (nonatomic, readonly) BOOL locked;
@property (nonatomic, copy, readonly) NSDate *installDate; // see QTPPackage
// The names of installed packages that depend on it.
@property (nonatomic, copy, readonly) NSArray<NSString *> *dependents;

// Sorted by name. Goes through the list of files of every package, so not on the main queue.
+ (NSArray<QTPTweak *> *)installedTweaks;

@end

// Both come back on the main queue with nil or what went wrong.
void QTPEnableAllTweaks(void (^completion)(NSString *error));
// Of the libraries in `tweaks`, by package identifier, turns those in `off` off and the rest on. One
// package that fails does not stop the others.
// What this is up to is told to QTPTweaksProgress, on the main queue.
extern void (^QTPTweaksProgress)(NSUInteger done, NSUInteger total);
void QTPSetTweaksEnabled(NSDictionary<NSString *, NSArray<NSString *> *> *tweaks, NSSet<NSString *> *off,
                         void (^completion)(NSString *error));

// Whether anything was changed since the app started, which a respring puts into effect.
BOOL QTPTweaksWereChanged(void);

// For the entries of tweaks that are turned off, by QTPEntry's identifier: YES when all of the tweak is
// off, NO when only part of it is. Not on the main queue either.
NSDictionary<NSString *, NSNumber *> *QTPDisabledEntries(void);
