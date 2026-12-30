#import "QTPMenuCell.h"

@implementation QTPMenuCell {
	UIButton *_button;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier {
	if (!(self = [super initWithStyle:style reuseIdentifier:identifier])) return nil;
	self.selectionStyle = UITableViewCellSelectionStyleNone;
	UIImageView *arrows = [[UIImageView alloc] initWithImage:
		[UIImage systemImageNamed:@"chevron.up.chevron.down" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightMedium]]];
	arrows.tintColor = UIColor.secondaryLabelColor;
	self.accessoryView = arrows;

	_button = [UIButton buttonWithType:UIButtonTypeCustom];
	_button.showsMenuAsPrimaryAction = YES;
	_button.translatesAutoresizingMaskIntoConstraints = NO;
	// On the cell itself, to be above the content and the arrows.
	[self addSubview:_button];
	[NSLayoutConstraint activateConstraints:@[
		[_button.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
		[_button.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
		[_button.topAnchor constraintEqualToAnchor:self.topAnchor],
		[_button.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
	]];
	return self;
}

- (void)layoutSubviews {
	[super layoutSubviews];
	[self bringSubviewToFront:_button];
}

- (void)showTitle:(NSString *)title value:(NSString *)value image:(UIImage *)image menu:(UIMenu *)menu {
	UIListContentConfiguration *content = [UIListContentConfiguration valueCellConfiguration];
	content.image = image;
	content.text = title;
	content.secondaryText = value;
	self.contentConfiguration = content;
	_button.menu = menu;
	_button.accessibilityLabel = title;
	_button.accessibilityValue = value;
}

@end
