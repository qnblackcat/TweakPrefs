#import <UIKit/UIKit.h>

// A row that opens a menu wherever it is tapped, with what is chosen on the right.
@interface QTPMenuCell : UITableViewCell

- (void)showTitle:(NSString *)title value:(NSString *)value image:(UIImage *)image menu:(UIMenu *)menu;

@end
