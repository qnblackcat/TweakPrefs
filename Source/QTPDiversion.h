#import <Foundation/Foundation.h>

@class QTPPackage;

// A tweak is turned off by having dpkg keep its library under another name, which the injector passes
// over. dpkg calls that a diversion, and goes on using the other name when the package is updated or
// removed. Used by the app and by its helper.
//
// All paths are as dpkg lists them, see -[QTPPackage files].

// The libraries of the package that are loaded into other processes.
NSArray<NSString *> *QTPTweakLibraries(QTPPackage *package);

// Every library that is turned off, also of packages that are gone. Leaves out diversions made by others.
NSSet<NSString *> *QTPDisabledLibraries(void);

// Where a library is while it is turned off.
NSString *QTPDisabledPath(NSString *library);

// Whether other tweaks cannot do without it, so that it is never turned off.
BOOL QTPTweakIsLocked(NSString *packageIdentifier);
