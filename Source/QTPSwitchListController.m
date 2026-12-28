#import "QTPSwitchListController.h"
#import "QTPCommon.h"
#import "QTPDiversion.h"
#import "QTPText.h"
#import "QTPToolPrompt.h"

static NSString *const kCellIdentifier = @"switch";

@interface QTPSwitchCell : UITableViewCell
@property (nonatomic, strong) UISwitch *toggle;
@end

@implementation QTPSwitchCell
@end

@implementation QTPSwitchListController {
	BOOL _busy;
}

- (void)viewDidLoad {
	[super viewDidLoad];
	[self.tableView registerClass:QTPSwitchCell.class forCellReuseIdentifier:kCellIdentifier];
	self.navigationItem.backButtonDisplayMode = UINavigationItemBackButtonDisplayModeMinimal;
	self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:QTPText(@"Apply") style:UIBarButtonItemStylePlain
	                                                                         target:self action:@selector(apply)];
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	[self refresh];
}

- (void)apply {
	QTPAskToRunTool(QTPToolRespring, self, nil, nil);
}

- (void)refresh {
	_disabled = QTPDisabledLibraries();
	self.navigationItem.rightBarButtonItem.enabled = QTPTweaksWereChanged();
	for (NSIndexPath *indexPath in self.tableView.indexPathsForVisibleRows) {
		QTPSwitchCell *cell = (QTPSwitchCell *)[self.tableView cellForRowAtIndexPath:indexPath];
		if (![cell isKindOfClass:QTPSwitchCell.class]) continue; // a row of the subclass itself
		cell.contentConfiguration = [self contentAtIndexPath:indexPath];
		[cell.toggle setOn:[self isOnAtIndexPath:indexPath] animated:YES];
	}
	// A row gets higher with a second line of text.
	if (self.tableView.window) [self.tableView performBatchUpdates:nil completion:nil];
}

- (void)runChange:(void (^)(void (^)(NSString *)))change {
	if (_busy) return;
	_busy = YES;
	// Only for a moment. Graying out the switches would be a flash of its own.
	self.tableView.userInteractionEnabled = NO;
	change(^(NSString *error) {
		self->_busy = NO;
		self.tableView.userInteractionEnabled = YES;
		[self refresh];
		if (error) QTPShowMessage(QTPText(@"Tweak Not Changed"), error, self);
	});
}

- (void)setLibraries:(NSArray<NSString *> *)libraries ofTweak:(QTPTweak *)tweak enabled:(BOOL)enabled {
	void (^change)(void) = ^{
		[self runChange:^(void (^ended)(NSString *)) { QTPSetLibrariesEnabled(tweak, libraries, enabled, ended); }];
	};
	if (enabled || !tweak.dependents.count) {
		change();
		return;
	}
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:QTPText(@"Turn Off %@?"), tweak.package.name]
	                                                               message:[NSString stringWithFormat:QTPText(@"These need it and may stop working:\n%@"), [tweak.dependents componentsJoinedByString:@"\n"]]
	                                                        preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Cancel") style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) {
		// Puts the switch back.
		[self refresh];
	}]];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Turn Off") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) { change(); }]];
	[self presentViewController:alert animated:YES completion:nil];
}

#pragma mark - Rows

- (QTPTweak *)tweakAtIndexPath:(NSIndexPath *)indexPath {
	return nil;
}

- (NSArray<NSString *> *)librariesAtIndexPath:(NSIndexPath *)indexPath {
	return @[];
}

- (UIListContentConfiguration *)contentAtIndexPath:(NSIndexPath *)indexPath {
	return [UIListContentConfiguration cellConfiguration];
}

- (BOOL)opensRowAtIndexPath:(NSIndexPath *)indexPath {
	return NO;
}

// Off only once all of them are.
- (BOOL)isOnAtIndexPath:(NSIndexPath *)indexPath {
	return ![[NSSet setWithArray:[self librariesAtIndexPath:indexPath]] isSubsetOfSet:_disabled];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	QTPSwitchCell *cell = [tableView dequeueReusableCellWithIdentifier:kCellIdentifier forIndexPath:indexPath];
	cell.contentConfiguration = [self contentAtIndexPath:indexPath];

	QTPTweak *tweak = [self tweakAtIndexPath:indexPath];
	NSArray<NSString *> *libraries = [self librariesAtIndexPath:indexPath];
	__weak QTPSwitchListController *list = self;
	UISwitch *toggle = [[UISwitch alloc] initWithFrame:CGRectZero primaryAction:[UIAction actionWithHandler:^(UIAction *action) {
		[list setLibraries:libraries ofTweak:tweak enabled:((UISwitch *)action.sender).on];
	}]];
	toggle.on = [self isOnAtIndexPath:indexPath];
	toggle.enabled = !tweak.locked;
	cell.toggle = toggle;
	cell.accessoryView = toggle;

	cell.selectionStyle = [self opensRowAtIndexPath:indexPath] ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
	return cell;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
	return UITableViewAutomaticDimension;
}

- (CGFloat)tableView:(UITableView *)tableView estimatedHeightForHeaderInSection:(NSInteger)section {
	return 80;
}

@end
