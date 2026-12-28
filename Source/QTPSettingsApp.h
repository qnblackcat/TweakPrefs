#import <Foundation/Foundation.h>

// Whether the installed PreferenceLoader can keep its entries out of the Settings app. Only a
// build that knows about this app can; the original one ignores the switch.
BOOL QTPCanHideFromSettings(void);

// What the switch says. Always YES when PreferenceLoader would ignore it.
BOOL QTPShowsInSettings(void);

// Saves the choice and closes Settings, which only reads it when it starts.
void QTPSetShowsInSettings(BOOL shows);
