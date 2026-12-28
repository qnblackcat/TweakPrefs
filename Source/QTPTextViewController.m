#import "QTPTextViewController.h"

@implementation QTPTextViewController {
	NSString *_text;
}

- (instancetype)initWithTitle:(NSString *)title text:(NSString *)text {
	if ((self = [super initWithNibName:nil bundle:nil])) {
		self.title = title;
		_text = [text copy];
	}
	return self;
}

- (void)loadView {
	UITextView *view = [[UITextView alloc] init];
	view.text = _text;
	view.editable = NO;
	view.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
	view.textColor = UIColor.labelColor;
	view.backgroundColor = UIColor.systemGroupedBackgroundColor;
	view.textContainerInset = UIEdgeInsetsMake(16, 16, 16, 16);
	view.alwaysBounceVertical = YES;
	self.view = view;
}

@end
