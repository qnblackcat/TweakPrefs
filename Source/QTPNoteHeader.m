#import "QTPNoteHeader.h"

@interface QTPNoteHeaderView ()
@property (nonatomic, strong) UILabel *statusLabel;
@end

@implementation QTPNoteHeaderView
@end

static UILabel *Label(NSString *text, UIFontTextStyle style) {
	UILabel *label = [[UILabel alloc] init];
	label.text = text;
	label.font = [UIFont preferredFontForTextStyle:style];
	label.textColor = UIColor.secondaryLabelColor;
	return label;
}

QTPNoteHeaderView *QTPNoteHeader(UITableView *table, NSString *text, NSString *status, UIButton *button) {
	QTPNoteHeaderView *header = [[QTPNoteHeaderView alloc] init];
	UILabel *note = nil;
	if (text) {
		note = Label(text, UIFontTextStyleFootnote);
		note.numberOfLines = 0;
		// iOS 17 makes the header a line too short without this. It is the width of the rows, less the space at the sides.
		CGFloat margin = MAX(16, table.layoutMargins.left);
		note.preferredMaxLayoutWidth = table.bounds.size.width - 2 * margin - 32;
		note.translatesAutoresizingMaskIntoConstraints = NO;
		[header addSubview:note];
	}
	UIView *last = note;
	if (status || button) {
		header.statusLabel = Label(status, UIFontTextStyleSubheadline);
		last = header.statusLabel;
		last.translatesAutoresizingMaskIntoConstraints = NO;
		[header addSubview:last];
	}

	UIView *first = note ?: last;
	NSLayoutConstraint *right = [first.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-16];
	NSLayoutConstraint *bottom = [last.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-12];
	// The table measures the header at no size first, where these cannot hold.
	right.priority = bottom.priority = UILayoutPriorityRequired - 1;
	[NSLayoutConstraint activateConstraints:@[
		right, bottom,
		[first.topAnchor constraintEqualToAnchor:header.topAnchor constant:4],
		[first.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:16],
	]];
	if (last != first) {
		[last.topAnchor constraintEqualToAnchor:note.bottomAnchor constant:14].active = YES;
		[last.leadingAnchor constraintEqualToAnchor:note.leadingAnchor].active = YES;
	}
	if (button) {
		button.translatesAutoresizingMaskIntoConstraints = NO;
		[header addSubview:button];
		[button.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-16].active = YES;
		[button.centerYAnchor constraintEqualToAnchor:last.centerYAnchor].active = YES;
	}
	return header;
}

UIButton *QTPNoteButton(NSString *title, id target, SEL action) {
	UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
	[button setTitle:title forState:UIControlStateNormal];
	button.titleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
	[button addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
	return button;
}
