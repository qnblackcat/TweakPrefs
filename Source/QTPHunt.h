#import <Foundation/Foundation.h>

// Finding the tweak that breaks something. Half of the suspects are turned off at a time, the user says
// whether it is still broken after a respring, and so on until one is left. Only a tweak that was off
// when the problem went away is named. What is under way survives the app, which a respring can end.
//
// `tweaks` everywhere is the libraries to work with, by package identifier.
// Completions come back on the main queue, with nil or what went wrong.

BOOL QTPHuntIsOn(void);
NSUInteger QTPHuntCountOfSuspects(void);
NSUInteger QTPHuntCountOfOff(void); // of the suspects, in this round
NSArray<NSString *> *QTPHuntSuspects(void); // their package identifiers

// The libraries given are those that are on now, and all of them are on again at the end.
void QTPHuntStart(NSDictionary<NSString *, NSArray<NSString *> *> *tweaks, void (^completion)(NSString *error));

// The answer for this round. `over` means that everything is on again, and `found` then names the package
// that did it, or is nil when turning tweaks off did not help.
void QTPHuntAnswer(BOOL stillBroken, void (^completion)(BOOL over, NSString *found, NSString *error));

// For a user who knows which one it is: turns that one off and the others on, and forgets about it.
void QTPHuntPick(NSString *identifier, void (^completion)(NSString *error));

// Turns everything on again and forgets about it.
void QTPHuntStop(void (^completion)(NSString *error));

// Forgets without changing anything, for when all tweaks are turned on some other way.
void QTPHuntForget(void);
