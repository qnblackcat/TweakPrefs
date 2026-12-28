#import <Foundation/Foundation.h>

@class QTPEntry;

// The preference domains the entry's pages save to and that have something saved, sorted. Only those
// of QTPNamedDomains: empty for a tweak that keeps its settings some other way, and never one of Apple's.
NSArray<NSString *> *QTPSavedDomains(QTPEntry *entry);

// Full paths of the files the domains are saved in.
NSArray<NSString *> *QTPSavedFiles(NSArray<NSString *> *domains);

// Removes everything saved in the domains and tells the tweak. NO when something is still there.
BOOL QTPResetEntry(QTPEntry *entry, NSArray<NSString *> *domains);

// Every domain the entry's plists name, with or without something saved. When they name none, as for a page
// made in code, the one called like the entry's package, which is what most of those use.
NSArray<NSString *> *QTPNamedDomains(QTPEntry *entry);

// Why nothing of the entry can be backed up or reset, in words for the user.
NSString *QTPWhyNoSettings(QTPEntry *entry);

// The file the system saves a domain in, and the one inside the jailbreak's own directory that some
// tweaks write themselves. The system does not look for preferences there.
NSString *QTPSystemFile(NSString *domain);
NSString *QTPOwnFile(NSString *domain);

// NO for Apple's, for this app's own, and for anything that is not a plain name.
BOOL QTPMayChangeDomain(NSString *domain);

// Tells the tweak that its settings were changed from outside its page.
void QTPSettingsChanged(QTPEntry *entry);
