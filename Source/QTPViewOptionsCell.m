#import "QTPViewOptionsCell.h"
#import "QTPText.h"

static NSString *ModeTitle(QTPViewMode mode) {
	switch (mode) {
		case QTPViewByName: return QTPText(@"Sort by Name");
		case QTPViewByLetter: return QTPText(@"Group by Letter");
		case QTPViewByDate: return QTPText(@"Sort by Install Date");
	}
}

static UIImage *ModeImage(QTPViewMode mode) {
	switch (mode) {
		case QTPViewByName: return [UIImage systemImageNamed:@"textformat.abc"];
		case QTPViewByLetter: return [UIImage systemImageNamed:@"list.bullet.indent"];
		case QTPViewByDate: return [UIImage systemImageNamed:@"calendar"];
	}
}

@implementation QTPViewOptionsCell {
	UIButton *_button;
	QTPList _list;
	void (^_modeChanged)(void);
	void (^_indexChanged)(void);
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

- (void)showOptionsOfList:(QTPList)list modeChanged:(void (^)(void))modeChanged indexChanged:(void (^)(void))indexChanged {
	_list = list;
	_modeChanged = [modeChanged copy];
	_indexChanged = [indexChanged copy];
	[self update];
}

- (void)update {
	UIListContentConfiguration *content = [UIListContentConfiguration valueCellConfiguration];
	content.image = [UIImage systemImageNamed:@"slider.horizontal.3"];
	content.text = QTPText(@"View Options");
	content.secondaryText = ModeTitle(QTPViewModeOfList(_list));
	self.contentConfiguration = content;
	_button.menu = [self menu];
	_button.accessibilityLabel = content.text;
	_button.accessibilityValue = content.secondaryText;
}

- (void)chooseMode:(QTPViewMode)mode {
	if (mode == QTPViewModeOfList(_list)) return;
	QTPSetViewModeOfList(_list, mode);
	[self update];
	_modeChanged();
}

- (void)toggleIndex {
	QTPSetShowsLetterIndex(_list, !QTPShowsLetterIndex(_list));
	[self update];
	_indexChanged();
}

- (UIMenu *)menu {
	__weak QTPViewOptionsCell *cell = self;
	QTPViewMode current = QTPViewModeOfList(_list);
	NSMutableArray<UIMenuElement *> *modes = [NSMutableArray array];
	for (NSNumber *mode in @[@(QTPViewByName), @(QTPViewByLetter), @(QTPViewByDate)]) {
		UIAction *choice = [UIAction actionWithTitle:ModeTitle(mode.integerValue) image:ModeImage(mode.integerValue) identifier:nil handler:^(UIAction *action) {
			[cell chooseMode:mode.integerValue];
		}];
		choice.state = mode.integerValue == current ? UIMenuElementStateOn : UIMenuElementStateOff;
		[modes addObject:choice];
	}
	// The index needs the letters.
	if (current != QTPViewByLetter) return [UIMenu menuWithTitle:@"" children:modes];
	UIAction *index = [UIAction actionWithTitle:QTPText(@"Show Letter Index") image:[UIImage systemImageNamed:@"sidebar.right"] identifier:nil handler:^(UIAction *action) {
		[cell toggleIndex];
	}];
	index.state = QTPShowsLetterIndex(_list) ? UIMenuElementStateOn : UIMenuElementStateOff;
	return [UIMenu menuWithTitle:@"" children:@[
		[UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:modes],
		[UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:@[index]],
	]];
}

@end
