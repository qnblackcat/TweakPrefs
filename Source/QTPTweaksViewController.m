#import "QTPTweaksViewController.h"
#import "QTPCommon.h"
#import "QTPHunt.h"
#import "QTPListOptions.h"
#import "QTPNoteHeader.h"
#import "QTPText.h"
#import "QTPToolPrompt.h"
#import "QTPViewOptionsCell.h"

#pragma mark - The libraries of one tweak

@interface QTPTweakLibrariesViewController : QTPSwitchListController
@end

@implementation QTPTweakLibrariesViewController {
	QTPTweak *_tweak;
}

- (instancetype)initWithTweak:(QTPTweak *)tweak pending:(QTPPendingChanges *)pending {
	if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) {
		_tweak = tweak;
		self.pending = pending;
		self.title = tweak.package.name;
	}
	return self;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return _tweak.libraries.count;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
	return QTPNoteHeader(tableView, QTPText(@"This tweak has several dylibs. Turning off only some of them helps to find out which one causes a problem, but the rest may not work well without them."), nil, nil);
}

- (QTPTweak *)tweakAtIndexPath:(NSIndexPath *)indexPath {
	return _tweak;
}

- (NSArray<NSString *> *)librariesAtIndexPath:(NSIndexPath *)indexPath {
	return @[_tweak.libraries[indexPath.row]];
}

- (UIListContentConfiguration *)contentAtIndexPath:(NSIndexPath *)indexPath {
	UIListContentConfiguration *content = [UIListContentConfiguration cellConfiguration];
	// Some names start with spaces, to be loaded first.
	content.text = [_tweak.libraries[indexPath.row].lastPathComponent stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
	return content;
}

@end

#pragma mark - All tweaks

@interface QTPTweaksViewController () <UISearchBarDelegate>
@end

static NSString *const kOptionCellIdentifier = @"option";

@implementation QTPTweaksViewController {
	NSArray<QTPTweak *> *_tweaks; // nil until they are known
	BOOL _showsOptions; // whether there is a section with the row of the view options above these
	// The first one has the count above it, and no rows when the others are for letters.
	NSArray<NSArray<QTPTweak *> *> *_sections;
	NSArray<NSString *> *_letters; // of the sections after the first, nil when not split
	UISearchBar *_searchBar;
	UILabel *_status;
	UIButton *_menuButton;
}

- (instancetype)init {
	if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) {
		self.title = QTPText(@"Installed Tweaks");
	}
	return self;
}

- (void)viewDidLoad {
	[super viewDidLoad];
	[self.tableView registerClass:QTPViewOptionsCell.class forCellReuseIdentifier:kOptionCellIdentifier];
	self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
	_searchBar = QTPSearchBar(self);
	self.tableView.tableHeaderView = QTPSearchHeader(_searchBar, 64);

	self.tableView.backgroundView = QTPSpinner();
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		NSArray<QTPTweak *> *tweaks = [QTPTweak installedTweaks];
		dispatch_async(dispatch_get_main_queue(), ^{
			self.tableView.backgroundView = nil;
			self->_tweaks = tweaks;
			NSMutableDictionary<NSString *, NSArray<NSString *> *> *libraries = [NSMutableDictionary dictionary];
			for (QTPTweak *tweak in tweaks) libraries[tweak.package.identifier] = tweak.libraries;
			self.pending.tweaks = libraries;
			[self showList];
		});
	});
}

- (void)splitTweaks {
	NSString *wanted = [_searchBar.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
	_letters = nil;
	_showsOptions = !wanted.length;
	NSArray<QTPTweak *> *tweaks = _tweaks; // by name
	if (QTPViewModeOfList(QTPListInstalled) == QTPViewByDate) {
		tweaks = [_tweaks sortedArrayWithOptions:NSSortStable usingComparator:^NSComparisonResult(QTPTweak *a, QTPTweak *b) {
			return [b.installDate compare:a.installDate];
		}];
	}
	if (wanted.length) {
		_sections = @[[tweaks filteredArrayUsingPredicate:
			[NSPredicate predicateWithFormat:@"package.name CONTAINS[cd] %@ OR package.identifier CONTAINS[cd] %@", wanted, wanted]]];
	} else if (QTPViewModeOfList(QTPListInstalled) == QTPViewByLetter && tweaks.count) {
		NSArray<NSString *> *letters;
		_sections = [@[@[]] arrayByAddingObjectsFromArray:QTPSplitByLetter(tweaks, @"package.name", &letters)];
		_letters = letters;
	} else {
		_sections = @[tweaks];
	}
}

- (void)showList {
	if (!_tweaks) return;
	[self splitTweaks];
	[self.tableView reloadData];
}

- (void)modeChanged {
	NSUInteger before = _sections.count;
	[self splitTweaks];
	// Not the first section, whose menu is just closing.
	[self.tableView performBatchUpdates:^{
		[self.tableView deleteSections:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(1, before)] withRowAnimation:UITableViewRowAnimationFade];
		[self.tableView insertSections:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(1, self->_sections.count)] withRowAnimation:UITableViewRowAnimationFade];
	} completion:nil];
	[self.tableView reloadSectionIndexTitles];
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)text {
	[self showList];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
	[searchBar resignFirstResponder];
}

- (NSUInteger)countOfDisabledIn:(QTPTweak *)tweak {
	NSUInteger count = 0;
	for (NSString *library in tweak.libraries) count += [self.disabled containsObject:library];
	return count;
}

#pragma mark - All at once, and finding a broken one

// The libraries that are on, of the tweaks that can be turned off.
- (NSDictionary<NSString *, NSArray<NSString *> *> *)librariesThatAreOn {
	NSMutableDictionary<NSString *, NSArray<NSString *> *> *tweaks = [NSMutableDictionary dictionary];
	for (QTPTweak *tweak in _tweaks) {
		if (tweak.locked) continue;
		NSMutableArray<NSString *> *libraries = [tweak.libraries mutableCopy];
		[libraries removeObjectsInArray:self.disabled.allObjects];
		if (libraries.count) tweaks[tweak.package.identifier] = libraries;
	}
	return tweaks;
}

- (void)askToRespring {
	QTPAskToRunTool(QTPToolRespring, self, nil, nil);
}

- (void)ask:(NSString *)title message:(NSString *)message yes:(NSString *)yes handler:(void (^)(void))handler {
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
	[alert addAction:[UIAlertAction actionWithTitle:yes style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) { handler(); }]];
	[self presentViewController:alert animated:YES completion:nil];
}

// Both only move the switches. Apply does the rest.
- (void)enableAll {
	[self setPendingOff:[NSSet set]];
}

- (void)disableAll {
	NSMutableSet<NSString *> *off = [self.disabled mutableCopy];
	for (NSArray<NSString *> *libraries in [self librariesThatAreOn].allValues) [off addObjectsFromArray:libraries];
	[self setPendingOff:off];
}

- (void)askToStartHunt {
	NSDictionary<NSString *, NSArray<NSString *> *> *tweaks = [self librariesThatAreOn];
	NSString *message = QTPText(@"Half of the tweaks are turned off. After the respring, try what was broken, then tap Answer. This repeats until the tweak is found.\n\nOpening TweakPrefs takes you straight back here.");
	[self ask:QTPText(@"Find a Broken Tweak") message:message yes:QTPText(@"Start") handler:^{
		[self runBulk:^(void (^done)(NSString *)) { QTPHuntStart(tweaks, done); } then:^(NSString *error) {
			if (!error) [self askToRespring];
		}];
	}];
}

- (void)answerStillBroken:(BOOL)stillBroken {
	__block BOOL isOver = NO;
	__block NSString *culprit = nil;
	[self runBulk:^(void (^done)(NSString *)) {
		QTPHuntAnswer(stillBroken, ^(BOOL over, NSString *found, NSString *error) {
			isOver = over;
			culprit = found;
			done(error);
		});
	} then:^(NSString *error) {
		if (error) return;
		if (isOver) {
			[self showResult:culprit];
		} else {
			[self askToRespring];
		}
	}];
}

- (void)askToPickCulprit:(QTPTweak *)tweak {
	NSString *identifier = tweak.package.identifier;
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:QTPText(@"Turn Off %@?"), tweak.package.name]
	                                                               message:nil
	                                                        preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"No") style:UIAlertActionStyleCancel handler:nil]];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Yes (Respring)") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
		[self runBulk:^(void (^done)(NSString *)) { QTPHuntPick(identifier, done); } then:^(NSString *error) {
			if (error) return;
			QTPRunTool(QTPToolRespring, ^(NSString *failure) {
				if (failure) QTPShowMessage(@"Respring", failure, self);
			});
		}];
	}]];
	[self presentViewController:alert animated:YES completion:nil];
}

// The suspects, by name.
- (UIMenu *)suspectsMenu {
	__weak QTPTweaksViewController *page = self;
	NSSet<NSString *> *suspects = [NSSet setWithArray:QTPHuntSuspects()];
	NSMutableArray<UIMenuElement *> *choices = [NSMutableArray array];
	for (QTPTweak *tweak in _tweaks) {
		NSString *identifier = tweak.package.identifier;
		if (![suspects containsObject:identifier]) continue;
		[choices addObject:[UIAction actionWithTitle:tweak.package.name image:nil identifier:nil handler:^(UIAction *action) {
			[page askToPickCulprit:tweak];
		}]];
	}
	return [UIMenu menuWithTitle:QTPText(@"I Know the Culprit") image:[UIImage systemImageNamed:@"hand.point.up.left"]
	                  identifier:nil options:0 children:choices];
}

- (void)stopHunt {
	[self runBulk:^(void (^done)(NSString *)) { QTPHuntStop(done); } then:^(NSString *error) {
		if (!error) [self askToRespring];
	}];
}

- (void)showResult:(NSString *)identifier {
	QTPTweak *culprit = nil;
	for (QTPTweak *tweak in _tweaks) {
		if ([tweak.package.identifier isEqualToString:identifier]) culprit = tweak;
	}
	if (!culprit) {
		QTPShowMessage(QTPText(@"No Tweak Found"), QTPText(@"It stayed broken with the tweaks off, so none of them seems to be the cause. All are on again."), self);
		return;
	}
	NSDictionary *tweaks = @{identifier: culprit.libraries};
	NSSet *off = [NSSet setWithArray:culprit.libraries];
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:QTPText(@"It is %@"), culprit.package.name]
	                                                               message:QTPText(@"All tweaks are on again. Turn this one off?")
	                                                        preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Keep On") style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) {
		QTPAskToRunTool(QTPToolRespring, self, nil, nil);
	}]];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Turn Off") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
		[self runBulk:^(void (^done)(NSString *)) { QTPSetTweaksEnabled(tweaks, off, done); } then:^(NSString *error) {
			if (!error) [self askToRespring];
		}];
	}]];
	[self presentViewController:alert animated:YES completion:nil];
}

- (UIMenu *)headerMenu {
	__weak QTPTweaksViewController *page = self;
	UIAction *(^item)(NSString *, NSString *, void (^)(void)) = ^(NSString *title, NSString *symbol, void (^handler)(void)) {
		return [UIAction actionWithTitle:title image:[UIImage systemImageNamed:symbol] identifier:nil handler:^(UIAction *action) { handler(); }];
	};
	if (QTPHuntIsOn()) {
		return [UIMenu menuWithTitle:QTPText(@"Is it still broken?") children:@[
			item(QTPText(@"Still Broken"), @"xmark.circle", ^{ [page answerStillBroken:YES]; }),
			item(QTPText(@"Fixed"), @"checkmark.circle", ^{ [page answerStillBroken:NO]; }),
			[self suspectsMenu],
			item(QTPText(@"Stop Searching"), @"stop.circle", ^{ [page stopHunt]; }),
		]];
	}
	BOOL anyOn = [self librariesThatAreOn].count > 0;
	UIAction *off = item(QTPText(@"Turn All Off"), @"poweroff", ^{ [page disableAll]; });
	UIAction *on = item(QTPText(@"Turn All On"), @"power", ^{ [page enableAll]; });
	UIAction *find = item(QTPText(@"Find a Broken Tweak"), @"ladybug", ^{ [page askToStartHunt]; });
	if (!anyOn) off.attributes = find.attributes = UIMenuElementAttributesDisabled;
	// It works with what is on, not with what only looks so.
	if (self.pending.off) find.attributes = UIMenuElementAttributesDisabled;
	// Also there for one whose package is gone, which is not in the list.
	if (!self.disabled.count) on.attributes = UIMenuElementAttributesDisabled;
	return [UIMenu menuWithTitle:@"" children:@[off, on, find]];
}

#pragma mark - Table

- (void)refresh {
	[super refresh];
	[self updateStatus];
}

- (void)updateStatus {
	NSUInteger off = 0;
	for (QTPTweak *tweak in _tweaks) off += [self countOfDisabledIn:tweak] > 0;
	_status.text = [NSString stringWithFormat:QTPText(@"%lu turned off"), (unsigned long)off];
	[_menuButton setTitle:QTPHuntIsOn() ? QTPText(@"Answer") : QTPText(@"Quick Actions") forState:UIControlStateNormal];
	_menuButton.menu = [self headerMenu];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
	return _sections.count + _showsOptions;
}

- (BOOL)isOptionSection:(NSInteger)section {
	return _showsOptions && section == 0;
}

- (QTPTweak *)tweakAtIndexPath:(NSIndexPath *)indexPath {
	return _sections[indexPath.section - _showsOptions][indexPath.row];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	if ([self isOptionSection:section]) return 1;
	return _sections[section - _showsOptions].count;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
	if (section != _showsOptions) return nil;
	_menuButton = QTPNoteButton(@"", nil, NULL);
	_menuButton.showsMenuAsPrimaryAction = YES;
	NSString *note = nil;
	if (QTPHuntIsOn()) {
		note = [NSString stringWithFormat:QTPText(@"🔍 Looking for the broken tweak.\n🎯 Suspects left: %lu, turned off now: %lu.\n👉 Respring, try what was broken, then tap Answer."),
		        (unsigned long)QTPHuntCountOfSuspects(), (unsigned long)QTPHuntCountOfOff()];
	}
	QTPNoteHeaderView *header = QTPNoteHeader(tableView, note, @"", _menuButton);
	_status = header.statusLabel;
	[self updateStatus];
	return header;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
	return [self isOptionSection:section] || _letters || _sections[section - _showsOptions].count ? nil : QTPText(@"No matching tweaks.");
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
	return section > _showsOptions ? _letters[section - _showsOptions - 1] : nil;
}

- (NSArray<NSString *> *)sectionIndexTitlesForTableView:(UITableView *)tableView {
	return QTPShowsLetterIndex(QTPListInstalled) ? _letters : nil;
}

- (NSInteger)tableView:(UITableView *)tableView sectionForSectionIndexTitle:(NSString *)title atIndex:(NSInteger)index {
	return index + 1 + _showsOptions;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	if (![self isOptionSection:indexPath.section]) {
		UITableViewCell *row = [super tableView:tableView cellForRowAtIndexPath:indexPath];
		// Changing one by hand would spoil the search for the broken one.
		if (QTPHuntIsOn()) ((UISwitch *)row.accessoryView).enabled = NO;
		return row;
	}
	QTPViewOptionsCell *cell = [tableView dequeueReusableCellWithIdentifier:kOptionCellIdentifier forIndexPath:indexPath];
	__weak QTPTweaksViewController *page = self;
	[cell showOptionsOfList:QTPListInstalled modeChanged:^{ [page modeChanged]; } indexChanged:^{ [page.tableView reloadSectionIndexTitles]; }];
	return cell;
}

- (NSArray<NSString *> *)librariesAtIndexPath:(NSIndexPath *)indexPath {
	return [self tweakAtIndexPath:indexPath].libraries;
}

- (UIListContentConfiguration *)contentAtIndexPath:(NSIndexPath *)indexPath {
	QTPTweak *tweak = [self tweakAtIndexPath:indexPath];
	unsigned long count = tweak.libraries.count, off = [self countOfDisabledIn:tweak];
	UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
	content.text = tweak.package.name;
	content.secondaryTextProperties.color = UIColor.secondaryLabelColor;
	if (tweak.locked) {
		content.secondaryText = QTPText(@"Needed by other tweaks");
	} else if (off == count) {
		content.secondaryText = QTPText(@"Turned off");
	} else if (off) {
		content.secondaryText = [NSString stringWithFormat:QTPText(@"%lu of %lu dylibs turned off"), off, count];
	} else if (count > 1) {
		content.secondaryText = [NSString stringWithFormat:QTPText(@"%lu dylibs"), count];
	}
	// Not next to the switch, which would then be out of line with the others.
	if ([self opensRowAtIndexPath:indexPath]) content.secondaryText = [content.secondaryText stringByAppendingString:@"  ›"];
	return content;
}

- (BOOL)opensRowAtIndexPath:(NSIndexPath *)indexPath {
	QTPTweak *tweak = [self tweakAtIndexPath:indexPath];
	return tweak.libraries.count > 1 && !tweak.locked && !QTPHuntIsOn();
}

- (NSIndexPath *)tableView:(UITableView *)tableView willSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	return ![self isOptionSection:indexPath.section] && [self opensRowAtIndexPath:indexPath] ? indexPath : nil;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	QTPPushPage([[QTPTweakLibrariesViewController alloc] initWithTweak:[self tweakAtIndexPath:indexPath] pending:self.pending], self);
}

@end
