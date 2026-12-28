#import <UIKit/UIKit.h>

@interface QTPNoteHeaderView : UIView
@property (nonatomic, strong, readonly) UILabel *statusLabel; // nil without that line
@end

// A header for the only section of a list, with a note on what the list is for. Below the note, unless
// both are nil, a line with `status` on the left and `button` on the right.
// The list, `table`, has to use UITableViewAutomaticDimension for its height.
// `note` may be nil when there is a status.
QTPNoteHeaderView *QTPNoteHeader(UITableView *table, NSString *note, NSString *status, UIButton *button);

// A button for that line.
UIButton *QTPNoteButton(NSString *title, id target, SEL action);
