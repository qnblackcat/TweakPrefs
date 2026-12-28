#import <UIKit/UIKit.h>

// Shows a file or folder there, or says on `presenter` that Filza is not installed.
void QTPOpenInFilza(NSString *path, UIViewController *presenter);

// For reading only: on roothide the jailbreak's directory has a long path with a random name.
NSString *QTPShortPath(NSString *path);
