#import <UIKit/UIKit.h>

@class QTPBackup, QTPEntry;

// Backs the entries up and shows on `presenter` what came of it. `ended` may be nil; it comes once the
// user has closed that, with whether there is a new backup.
void QTPBackUpEntries(NSArray<QTPEntry *> *entries, UIViewController *presenter, void (^ended)(BOOL saved));

// Asks first, since the file tells a lot about its owner.
void QTPShareBackup(QTPBackup *backup, UIViewController *presenter);
