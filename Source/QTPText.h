#import <Foundation/Foundation.h>

// The text in the language of the app. The English one is the key: a text without a translation in
// Resources/<language>.lproj/Localizable.strings stays English.
#define QTPText(text) NSLocalizedString(text, nil)
