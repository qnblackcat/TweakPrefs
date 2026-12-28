#import <UIKit/UIKit.h>

// The versions a problem may depend on, as names and values: this app, PreferenceLoader, ElleKit and iOS.
NSArray<NSArray<NSString *> *> *QTPVersions(void);

// Says what a report has in it, then makes one and lets the user choose where to send it. Nothing is
// sent by the app itself.
void QTPReportProblem(UIViewController *presenter);
