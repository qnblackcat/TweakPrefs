#import <Foundation/Foundation.h>

// Gives slider rows Apple's original cell back on iOS 27, whose replacement ignores showValue.
// Rows with a cellClass of their own and system pages are left alone, and nothing happens on a
// release that still uses the original cell. Returns the number of rows changed.
NSUInteger QTPRestoreSliderCells(NSArray *specifiers, NSBundle *bundle);
