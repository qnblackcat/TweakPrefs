#import <UIKit/UIKit.h>

// Small centered text below a list.
@interface QTPFooterView : UIView

// Up to two lines. nil leaves the space empty.
@property (nonatomic, copy) NSString *text;

// Makes the first underscore of the text blink like a cursor.
@property (nonatomic) BOOL blinksUnderscore;

// What the text needs, with some space around it.
- (CGFloat)heightForWidth:(CGFloat)width;

@end
