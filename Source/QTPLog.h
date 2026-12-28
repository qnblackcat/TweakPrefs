#import <Foundation/Foundation.h>

// Appends a line to /var/mobile/tmp/TweakPrefs.log. That is a path on the real root: a roothide shell
// reads it at /rootfs/private/var/mobile/tmp/TweakPrefs.log.
extern NSString *const QTPLogPath;
void QTPLog(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);

// Trims the log and records uncaught exceptions in it. Call once, before anything else logs.
void QTPLogStart(void);

// Remembers which page is being opened, so that a page that takes the app down can be named on the
// next launch. Pass nil once the page is on screen.
void QTPSetPendingPage(NSString *title);

// The page that was being opened when the app last died, or nil. Clears it.
NSString *QTPTakePendingPage(void);
