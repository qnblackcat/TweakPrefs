#import <UIKit/UIKit.h>
#import <dlfcn.h>
#import <roothide.h>
#import "QTPAppDelegate.h"
#import "QTPLog.h"

int main(int argc, char *argv[]) {
	@autoreleasepool {
		QTPLogStart();
		QTPLog(@"---- launch, iOS %@, home %@", NSProcessInfo.processInfo.operatingSystemVersionString, NSHomeDirectory());

		// Before any preference bundle, since those link against it too.
		if (!dlopen(jbroot(@"/usr/lib/libprefs.dylib").fileSystemRepresentation, RTLD_NOW)) {
			QTPLog(@"libprefs did not load: %s", dlerror());
		}
		return UIApplicationMain(argc, argv, nil, NSStringFromClass(QTPAppDelegate.class));
	}
}
