#import <UIKit/UIKit.h>

@class QTPPackage;

// Makes a .deb of each package, one after the other, showing on `presenter` how far it is and then
// what came of it.
void QTPExportPackages(NSArray<QTPPackage *> *packages, UIViewController *presenter);

void QTPShareFiles(NSArray<NSURL *> *files, UIViewController *presenter);
