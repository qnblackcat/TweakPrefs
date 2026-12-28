#import <Foundation/Foundation.h>

@class QTPEntry;

// Keeps each entry in Spotlight once, for the app that is meant to open it: Settings while tweaks
// show there, this app otherwise, unless that is turned off. To be called when the list or one of the
// switches may have changed; does nothing when none has.
void QTPIndexEntries(NSArray<QTPEntry *> *entries);

// Whether this app puts its entries in Spotlight. On unless turned off. Has no say in what Settings
// puts there.
BOOL QTPIsInSpotlight(void);
void QTPSetInSpotlight(BOOL inSpotlight);

// The identifier of the entry a Spotlight result stands for, or nil for any other activity.
NSString *QTPEntryIdentifierForActivity(NSUserActivity *activity);
