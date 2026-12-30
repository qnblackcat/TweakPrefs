#import <UIKit/UIKit.h>

@class QTPEntry;

// A row of a tweak's settings, as a plist of the tweak describes it.
@interface QTPSetting : NSObject

@property (nonatomic, strong, readonly) QTPEntry *entry;
@property (nonatomic, copy, readonly) NSString *title;
@property (nonatomic, copy, readonly) NSString *page;      // the name of the plist, nil on the tweak's first page
@property (nonatomic, copy, readonly) NSString *pageTitle; // nil when the plist has none
@property (nonatomic, copy, readonly) NSString *key;       // nil when the row saves nothing

// Rows that a page makes in code are not among these.
+ (NSArray<QTPSetting *> *)settingsOfEntries:(NSArray<QTPEntry *> *)entries;

// Scrolls to the row on the tweak's page, which has just been pushed, going one page further when the
// row is there. Does what it can: the page stays as it is when the row cannot be found.
- (void)revealInPage:(UIViewController *)page;

@end
