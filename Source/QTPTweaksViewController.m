#import "QTPTweaksViewController.h"
#import "QTPCommon.h"
#import "QTPListOptions.h"
#import "QTPNoteHeader.h"
#import "QTPText.h"
#import "QTPViewOptionsCell.h"

#pragma mark - The libraries of one tweak

@interface QTPTweakLibrariesViewController : QTPSwitchListController
@end

@implementation QTPTweakLibrariesViewController {
	QTPTweak *_tweak;
}

- (instancetype)initWithTweak:(QTPTweak *)tweak {
	if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) {
		_tweak = tweak;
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
	UIButton *_enableAllButton;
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

- (void)enableAll {
	[self runChange:^(void (^ended)(NSString *)) { QTPEnableAllTweaks(ended); }];
}

- (void)refresh {
	[super refresh];
	[self updateStatus];
}

- (void)updateStatus {
	NSUInteger off = 0;
	for (QTPTweak *tweak in _tweaks) off += [self countOfDisabledIn:tweak] > 0;
	_status.text = [NSString stringWithFormat:QTPText(@"%lu turned off"), (unsigned long)off];
	// Also there for one whose package is gone, which is not in the list.
	_enableAllButton.hidden = !self.disabled.count;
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
	_enableAllButton = QTPNoteButton(QTPText(@"Turn All On"), self, @selector(enableAll));
	QTPNoteHeaderView *header = QTPNoteHeader(tableView, nil, @"", _enableAllButton);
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
	if (![self isOptionSection:indexPath.section]) return [super tableView:tableView cellForRowAtIndexPath:indexPath];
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
	return tweak.libraries.count > 1 && !tweak.locked;
}

- (NSIndexPath *)tableView:(UITableView *)tableView willSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	return ![self isOptionSection:indexPath.section] && [self opensRowAtIndexPath:indexPath] ? indexPath : nil;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	QTPPushPage([[QTPTweakLibrariesViewController alloc] initWithTweak:[self tweakAtIndexPath:indexPath]], self);
}

@end
