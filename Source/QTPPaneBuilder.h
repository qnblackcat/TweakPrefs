#import <UIKit/UIKit.h>

@class QTPEntry;

// The settings page of an entry, built once and then reused, or nil and an error whose localizedDescription can be shown as is.
UIViewController *QTPBuildPane(QTPEntry *entry, NSError **error);

// Has the entry's page built anew the next time.
void QTPForgetPane(QTPEntry *entry);
