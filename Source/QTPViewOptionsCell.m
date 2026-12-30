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
	QTPList _list;
	void (^_modeChanged)(void);
	void (^_indexChanged)(void);
}

- (void)showOptionsOfList:(QTPList)list modeChanged:(void (^)(void))modeChanged indexChanged:(void (^)(void))indexChanged {
	_list = list;
	_modeChanged = [modeChanged copy];
	_indexChanged = [indexChanged copy];
	[self update];
}

- (void)update {
	[self showTitle:QTPText(@"View Options")
	          value:ModeTitle(QTPViewModeOfList(_list))
	          image:[UIImage systemImageNamed:@"slider.horizontal.3"]
	           menu:[self menu]];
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
