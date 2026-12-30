#import "QTPSwitchListController.h"
#import "QTPCommon.h"
#import "QTPDiversion.h"
#import "QTPText.h"
#import "QTPToolPrompt.h"

static NSString *const kCellIdentifier = @"switch";

@implementation QTPPendingChanges
@end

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
	if (!_pending) _pending = [[QTPPendingChanges alloc] init];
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
	NSSet<NSString *> *off = self.pending.off;
	if (!off) {
		QTPAskToRunTool(QTPToolRespring, self, nil, nil);
		return;
	}
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Respring?" message:nil preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
	[alert addAction:[UIAlertAction actionWithTitle:@"Respring" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
		NSDictionary<NSString *, NSArray<NSString *> *> *tweaks = self.pending.tweaks;
		[self runBulk:^(void (^done)(NSString *)) {
			QTPSetTweaksEnabled(tweaks, off, ^(NSString *error) {
				self.pending.off = nil;
				// With nothing to be off, those of packages that are gone go on too.
				if (!error && !off.count) {
					QTPEnableAllTweaks(done);
				} else {
					done(error);
				}
			});
		} then:^(NSString *error) {
			if (error) return;
			QTPRunTool(QTPToolRespring, ^(NSString *failure) {
				if (failure) QTPShowMessage(@"Respring", failure, self);
			});
		}];
	}]];
	[self presentViewController:alert animated:YES completion:nil];
}

- (void)setPendingOff:(NSSet<NSString *> *)off {
	self.pending.off = off;
	[self refresh];
}

- (void)refresh {
	NSSet<NSString *> *now = QTPDisabledLibraries();
	// Nothing waits once everything is switched back.
	if ([self.pending.off isEqualToSet:now]) self.pending.off = nil;
	_disabled = self.pending.off ?: now;
	self.navigationItem.rightBarButtonItem.enabled = self.pending.off || QTPTweaksWereChanged();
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

- (void)runBulk:(void (^)(void (^)(NSString *)))change then:(void (^)(NSString *))then {
	UIAlertController *wait = [UIAlertController alertControllerWithTitle:QTPText(@"Please Wait") message:@" " preferredStyle:UIAlertControllerStyleAlert];
	[self presentViewController:wait animated:YES completion:^{
		[self runChange:^(void (^ended)(NSString *)) {
			UIApplication *app = UIApplication.sharedApplication;
			UIBackgroundTaskIdentifier task = [app beginBackgroundTaskWithExpirationHandler:nil];
			app.idleTimerDisabled = YES;
			QTPTweaksProgress = ^(NSUInteger done, NSUInteger total) {
				wait.message = [NSString stringWithFormat:@"%lu / %lu", (unsigned long)done, (unsigned long)total];
			};
			change(^(NSString *error) {
				QTPTweaksProgress = nil;
				app.idleTimerDisabled = NO;
				[app endBackgroundTask:task];
				[wait dismissViewControllerAnimated:YES completion:^{
					ended(error);
					[self.tableView reloadData];
					if (then) then(error);
				}];
			});
		}];
	}];
}

- (void)setLibraries:(NSArray<NSString *> *)libraries ofTweak:(QTPTweak *)tweak enabled:(BOOL)enabled {
	// Only the switches move until Apply.
	void (^change)(void) = ^{
		NSMutableSet<NSString *> *off = [self.disabled mutableCopy];
		for (NSString *library in libraries) {
			if (enabled) {
				[off removeObject:library];
			} else {
				[off addObject:library];
			}
		}
		[self setPendingOff:off];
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
