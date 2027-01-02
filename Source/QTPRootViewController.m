#import "QTPRootViewController.h"
#import "QTPText.h"
#import "QTPAppIcon.h"
#import "QTPBackup.h"
#import "QTPBackupPrompt.h"
#import "QTPCommon.h"
#import "QTPDiversion.h"
#import "QTPEntry.h"
#import "QTPExport.h"
#import "QTPFilza.h"
#import "QTPHeaderView.h"
#import "QTPListOptions.h"
#import "QTPLog.h"
#import "QTPPackage.h"
#import "QTPPaneBuilder.h"
#import "QTPReset.h"
#import "QTPSettingsSearch.h"
#import "QTPSpotlight.h"
#import "QTPToolPrompt.h"
#import "QTPTweakManager.h"
#import "QTPViewOptionsCell.h"
#import <Preferences/PSViewController.h>

@interface UIMenuElement (Private)
@property (nonatomic, copy) NSAttributedString *attributedTitle;
@end

static NSString *const kCellIdentifier = @"entry";
static NSString *const kPinnedCellIdentifier = @"pinned";
static NSString *const kOptionCellIdentifier = @"option";
static NSString *const kSettingCellIdentifier = @"setting";
static NSString *const kPinnedHeader = @"Pinned";
static NSString *const kSettingsHeader = @"Settings";

// A bar of color on the leading edge of a pinned row. On the cell itself, since setting a content
// configuration replaces the content view. The rounded corners of a section clip it.
static void QTPShowPinnedBar(UITableViewCell *cell, BOOL shown) {
	static const NSInteger tag = 0x70696e; // "pin"
	UIView *bar = [cell viewWithTag:tag];
	if (!bar && shown) {
		bar = [[UIView alloc] init];
		bar.tag = tag;
		bar.translatesAutoresizingMaskIntoConstraints = NO;
		[cell addSubview:bar];
		[NSLayoutConstraint activateConstraints:@[
			[bar.leadingAnchor constraintEqualToAnchor:cell.leadingAnchor],
			[bar.topAnchor constraintEqualToAnchor:cell.topAnchor],
			[bar.bottomAnchor constraintEqualToAnchor:cell.bottomAnchor],
			[bar.widthAnchor constraintEqualToConstant:4],
		]];
	}
	// Every time, since the icon may have been changed.
	bar.backgroundColor = QTPAppIconColor();
	bar.hidden = !shown;
}

// The color of the app's icon, mixed with another one: `amount` of the icon's, the rest of `base`.
static UIColor *QTPMixedIconColor(UIColor *lightBase, CGFloat lightAmount, UIColor *darkBase, CGFloat darkAmount) {
	UIColor *icon = QTPAppIconColor();
	return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *traits) {
		BOOL dark = traits.userInterfaceStyle == UIUserInterfaceStyleDark;
		CGFloat amount = dark ? darkAmount : lightAmount;
		CGFloat r, g, b, baseR, baseG, baseB, alpha;
		[[icon resolvedColorWithTraitCollection:traits] getRed:&r green:&g blue:&b alpha:&alpha];
		[(dark ? darkBase : lightBase) getRed:&baseR green:&baseG blue:&baseB alpha:&alpha];
		return [UIColor colorWithRed:baseR + (r - baseR) * amount green:baseG + (g - baseG) * amount blue:baseB + (b - baseB) * amount alpha:1];
	}];
}

// Of the header of the pinned rows, darker than their bar. In dark mode a darker color would be hard to read.
static UIColor *QTPPinColor(void) {
	return QTPMixedIconColor(UIColor.blackColor, 0.8, UIColor.blackColor, 1);
}

// Barely colored, so that pinned rows stay close to the others.
static UIColor *QTPPinnedRowColor(void) {
	// The dark one is the color of the other rows.
	return QTPMixedIconColor(UIColor.whiteColor, 0.09, [UIColor colorWithRed:0.11 green:0.11 blue:0.118 alpha:1], 0.2);
}

// The line between two pinned rows. The usual one is hard to see on their color.
static UIColor *QTPPinnedSeparatorColor(void) {
	return [QTPAppIconColor() colorWithAlphaComponent:0.30];
}

// Private: the color of one cell's line. The table view has only one for all of them.
@interface UITableViewCell (QTPSeparator)
- (void)setSeparatorColor:(UIColor *)color;
@end

// Private: how far UIKit rounds the corners of a section.
@interface UITableViewCell (QTPCorners)
- (CGFloat)_roundedGroupCornerRadius;
@end

// A pinned row, which draws its part of the line around the pinned section.
@interface QTPPinnedCell : UITableViewCell
- (void)setFirst:(BOOL)first last:(BOOL)last;
@end

@implementation QTPPinnedCell {
	UIView *_outline; // cuts off the sides of _border that other rows draw
	UIView *_border;
	BOOL _first, _last;
}

- (void)setFirst:(BOOL)first last:(BOOL)last {
	_first = first;
	_last = last;
	[self setNeedsLayout];
}

- (void)layoutSubviews {
	[super layoutSubviews];
	if (!_outline) {
		_outline = [[UIView alloc] init];
		_outline.userInteractionEnabled = NO;
		_outline.clipsToBounds = YES;
		_border = [[UIView alloc] init];
		_border.layer.borderWidth = 1;
		_border.layer.cornerCurve = kCACornerCurveContinuous;
		[_outline addSubview:_border];
		[self addSubview:_outline];
	}
	[self bringSubviewToFront:_outline];
	CGFloat radius = [self respondsToSelector:@selector(_roundedGroupCornerRadius)] ? [self _roundedGroupCornerRadius] : 10;
	_outline.frame = self.bounds;
	// Reaching past an edge that is shared with another row, where it is cut off.
	CGFloat past = radius + 1, above = _first ? 0 : past, below = _last ? 0 : past;
	_border.frame = CGRectMake(0, -above, self.bounds.size.width, self.bounds.size.height + above + below);
	_border.layer.cornerRadius = radius;
	// A layer's color does not follow light and dark mode by itself.
	_border.layer.borderColor = [QTPPinnedSeparatorColor() resolvedColorWithTraitCollection:self.traitCollection].CGColor;
}

- (void)traitCollectionDidChange:(UITraitCollection *)previous {
	[super traitCollectionDidChange:previous];
	[self setNeedsLayout];
}

@end

@implementation QTPRootViewController {
	NSArray<QTPEntry *> *_entries;
	NSString *_icon; // the app's, as last shown
	NSDictionary<NSString *, NSDate *> *_dates; // when they were installed, nil until needed
	BOOL _showsOptions; // whether there is a section with the row of the view options above these
	// What is on screen. Never without a section, since the footer of an empty one says why.
	// While searching, one of them can hold QTPSetting instead of entries.
	NSArray<NSArray *> *_sections;
	NSArray<QTPSetting *> *_settings; // what a search looks through, nil until needed
	NSArray<NSString *> *_headers; // one per section, nil for none
	NSSet<NSString *> *_hidden;
	NSSet<NSString *> *_disabledLibraries;
	NSDictionary<NSString *, NSNumber *> *_disabledEntries; // see QTPDisabledEntries()
	UISearchBar *_search;
	QTPHeaderView *_header;
	BOOL _checkedPendingPage;
}

- (instancetype)init {
	return [super initWithStyle:UITableViewStyleInsetGrouped];
}

- (void)viewDidLoad {
	[super viewDidLoad];
	// The name is under the logo, so the navigation bar only has it for the menu of the back button.
	NSString *name = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleDisplayName"];
	self.navigationItem.backButtonTitle = name;
	[self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:kCellIdentifier];
	[self.tableView registerClass:QTPPinnedCell.class forCellReuseIdentifier:kPinnedCellIdentifier];
	[self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:kSettingCellIdentifier];
	[self.tableView registerClass:QTPViewOptionsCell.class forCellReuseIdentifier:kOptionCellIdentifier];

	// In the list rather than in the navigation bar, where it would cover the logo.
	_search = QTPSearchBar(self);
	_header = [[QTPHeaderView alloc] initWithText:name searchBar:_search];
	_header.showsSearchBar = QTPShowsSearchBar();
	self.tableView.tableHeaderView = _header;
	self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;

	[self reloadEntries];
	// A tweak may have been installed or removed in the meantime.
	[NSNotificationCenter.defaultCenter addObserver:self
	                                       selector:@selector(reloadEntries)
	                                           name:UIApplicationWillEnterForegroundNotification
	                                         object:nil];
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	[_header updateLogoInTable:self.tableView];
	[self updateDisabledEntries];
	// Changed in the Advanced tab. Pinned rows take its color.
	NSString *icon = QTPCurrentAppIcon();
	if (_icon && ![_icon isEqualToString:icon]) [self.tableView reloadData];
	_icon = icon;
	// Changed in the Advanced tab.
	if (_header.showsSearchBar != QTPShowsSearchBar()) {
		[self endSearch];
		_header.showsSearchBar = QTPShowsSearchBar();
		self.tableView.tableHeaderView = _header;
	}
	// While searching, what is looked through may have been changed in Appearance.
	if ([self searchText].length || ![_hidden isEqualToSet:QTPHiddenEntries()]) [self applySearch];
}

// Marks the tweaks that are turned off, which is done in the Tools tab.
- (void)updateDisabledEntries {
	NSSet<NSString *> *disabled = QTPDisabledLibraries();
	if ([disabled isEqualToSet:_disabledLibraries ?: [NSSet set]]) return;
	_disabledLibraries = disabled;
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		NSDictionary<NSString *, NSNumber *> *entries = QTPDisabledEntries();
		dispatch_async(dispatch_get_main_queue(), ^{
			self->_disabledEntries = entries;
			[self.tableView reloadData];
		});
	});
}

- (void)viewDidAppear:(BOOL)animated {
	[super viewDidAppear:animated];
	if (_checkedPendingPage) return;
	_checkedPendingPage = YES;

	NSString *title = QTPTakePendingPage();
	if (!title) return;
	QTPLog(@"[crash] the app died last time while opening %@", title);
	[self showMessage:QTPText(@"The app closed unexpectedly the last time this page was opened. It may only work in Settings.")
	            title:title];
}

- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
	[_header listDidScroll:scrollView];
}

- (void)reloadEntries {
	_entries = [QTPEntry installedEntries];
	_dates = nil;
	_settings = nil;
	QTPLog(@"[list] %lu entries", (unsigned long)_entries.count);
	QTPIndexEntries(_entries);
	[self applySearch];
}

- (NSString *)searchText {
	return [_search.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
}

// Nothing while searching or when there is nothing to count.
- (void)updateFooter {
	NSUInteger total = _entries.count, hidden = 0;
	for (QTPEntry *entry in _entries) {
		if ([_hidden containsObject:entry.identifier]) hidden++;
	}
	NSString *text = nil;
	if (total && ![self searchText].length) {
		text = [NSString stringWithFormat:total == 1 ? QTPText(@"🧩 %lu tweak") : QTPText(@"🧩 %lu tweaks"), (unsigned long)total];
		if (hidden) text = [text stringByAppendingFormat:QTPText(@"  🙈 %lu hidden"), (unsigned long)hidden];
	}
	[self setFooterText:text];
}

- (NSArray<QTPEntry *> *)entriesByDate {
	if (!_dates) _dates = [QTPPackage installDatesOfEntries];
	return [_entries sortedArrayWithOptions:NSSortStable usingComparator:^NSComparisonResult(QTPEntry *a, QTPEntry *b) {
		// One that belongs to no package goes last.
		return [self->_dates[b.identifier] ?: NSDate.distantPast compare:self->_dates[a.identifier] ?: NSDate.distantPast];
	}];
}

- (void)splitEntries {
	NSString *text = [self searchText];
	QTPViewMode mode = QTPViewModeOfList(QTPListHome);
	NSArray<QTPEntry *> *all = mode == QTPViewByDate ? [self entriesByDate] : _entries;
	_showsOptions = !text.length && _entries.count;
	_hidden = QTPHiddenEntries();
	_headers = nil;
	if (text.length) {
		NSPredicate *matches = [NSPredicate predicateWithBlock:^BOOL(QTPEntry *entry, NSDictionary *bindings) {
			return [entry.title localizedStandardContainsString:text];
		}];
		NSArray<QTPEntry *> *tweaks = [all filteredArrayUsingPredicate:matches];
		NSArray<QTPSetting *> *settings = [self settingsMatching:text];
		_sections = @[tweaks];
		if (settings.count) {
			_sections = tweaks.count ? @[tweaks, settings] : @[settings];
			_headers = tweaks.count ? @[QTPText(@"Tweaks"), kSettingsHeader] : @[kSettingsHeader];
		}
	} else {
		NSPredicate *shown = [NSPredicate predicateWithBlock:^BOOL(QTPEntry *entry, NSDictionary *bindings) {
			return ![self->_hidden containsObject:entry.identifier];
		}];
		NSArray<QTPEntry *> *entries = [all filteredArrayUsingPredicate:shown];
		NSSet<NSString *> *pinnedNames = QTPPinnedEntries();
		NSPredicate *isPinned = [NSPredicate predicateWithBlock:^BOOL(QTPEntry *entry, NSDictionary *bindings) {
			return [pinnedNames containsObject:entry.identifier];
		}];
		NSArray<QTPEntry *> *pinned = [entries filteredArrayUsingPredicate:isPinned];
		NSArray<QTPEntry *> *others = entries;
		if (pinned.count) others = [entries filteredArrayUsingPredicate:[NSCompoundPredicate notPredicateWithSubpredicate:isPinned]];

		if (mode == QTPViewByLetter && others.count) {
			NSArray<NSString *> *letters;
			_sections = QTPSplitByLetter(others, @"title", &letters);
			_headers = letters;
		} else {
			_sections = @[others];
			if (pinned.count) _headers = @[QTPText(@"Tweaks")];
		}
		if (pinned.count) {
			// Nothing below them when all are pinned.
			_sections = [@[pinned] arrayByAddingObjectsFromArray:others.count ? _sections : @[]];
			_headers = [@[kPinnedHeader] arrayByAddingObjectsFromArray:others.count ? _headers : @[]];
		}
	}
}

// A single letter would find nearly every row.
- (NSArray<QTPSetting *> *)settingsMatching:(NSString *)text {
	if (!QTPSearchesSettings() || text.length < 2) return @[];
	if (!_settings) _settings = [QTPSetting settingsOfEntries:_entries];
	NSPredicate *matches = [NSPredicate predicateWithBlock:^BOOL(QTPSetting *setting, NSDictionary *bindings) {
		return [setting.title localizedStandardContainsString:text];
	}];
	return [_settings filteredArrayUsingPredicate:matches];
}

- (void)applySearch {
	[self splitEntries];
	[self updateFooter];
	[self.tableView reloadData];
}

- (void)modeChanged {
	NSUInteger before = _sections.count;
	[self splitEntries];
	// Not the first section, whose menu is just closing.
	[self.tableView performBatchUpdates:^{
		[self.tableView deleteSections:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(1, before)] withRowAnimation:UITableViewRowAnimationFade];
		[self.tableView insertSections:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(1, self->_sections.count)] withRowAnimation:UITableViewRowAnimationFade];
	} completion:nil];
	[self.tableView reloadSectionIndexTitles];
}

- (void)showOnlySearchBar:(BOOL)only {
	if (_header.showsOnlySearchBar == only) return;
	_header.showsOnlySearchBar = only;
	self.tableView.tableHeaderView = _header;
}

- (void)endSearch {
	_search.text = nil;
	[_search resignFirstResponder];
	[_search setShowsCancelButton:NO animated:NO];
	[self showOnlySearchBar:NO];
	[self applySearch];
}

// The logo makes room for the results, which the keyboard would cover otherwise. This happens
// before the keyboard appears, since moving the search bar later could take the focus from it.
- (BOOL)searchBarShouldBeginEditing:(UISearchBar *)searchBar {
	[self showOnlySearchBar:YES];
	return YES;
}

- (void)searchBarTextDidBeginEditing:(UISearchBar *)searchBar {
	[searchBar setShowsCancelButton:YES animated:YES];
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)text {
	[self applySearch];
}

- (void)searchBarTextDidEndEditing:(UISearchBar *)searchBar {
	[searchBar setShowsCancelButton:NO animated:YES];
	// The results stay when only the keyboard was put away.
	if (![self searchText].length) [self showOnlySearchBar:NO];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
	[searchBar resignFirstResponder];
}

- (void)searchBarCancelButtonClicked:(UISearchBar *)searchBar {
	[self endSearch];
}

- (void)showMessage:(NSString *)message title:(NSString *)title {
	QTPShowMessage(title, message, self);
}

#pragma mark - Table

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
	return _sections.count + _showsOptions;
}

- (BOOL)isOptionSection:(NSInteger)section {
	return _showsOptions && section == 0;
}

- (QTPEntry *)entryAtIndexPath:(NSIndexPath *)indexPath {
	return _sections[indexPath.section - _showsOptions][indexPath.row];
}

// nil for a row of a tweak.
- (QTPSetting *)settingAtIndexPath:(NSIndexPath *)indexPath {
	id item = _sections[indexPath.section - _showsOptions][indexPath.row];
	return [item isKindOfClass:QTPSetting.class] ? item : nil;
}

- (UITableViewCell *)cellForSetting:(QTPSetting *)setting atIndexPath:(NSIndexPath *)indexPath {
	UITableViewCell *cell = [self.tableView dequeueReusableCellWithIdentifier:kSettingCellIdentifier forIndexPath:indexPath];
	UIListContentConfiguration *content = setting.entry.listContent;
	content.text = setting.title;
	NSString *page = setting.pageTitle ?: setting.page;
	content.secondaryText = page ? [NSString stringWithFormat:@"%@ › %@", setting.entry.title, page] : setting.entry.title;
	content.secondaryTextProperties.font = [UIFont preferredFontForTextStyle:UIFontTextStyleCaption1];
	content.secondaryTextProperties.color = UIColor.secondaryLabelColor;
	cell.contentConfiguration = content;
	cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
	return cell;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return [self isOptionSection:section] ? 1 : _sections[section - _showsOptions].count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
	if ([self isOptionSection:section]) return nil;
	NSString *header = _headers[section - _showsOptions];
	if ([header isEqualToString:kSettingsHeader]) return QTPText(@"Settings");
	return [header isEqualToString:kPinnedHeader] ? QTPText(@"Pinned") : header;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
	return [self isOptionSection:section] ? 14 : UITableViewAutomaticDimension;
}

// Space between the search bar and the options. The table leaves out the height of a header with nothing in it.
- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
	if ([self isOptionSection:section]) return [[UIView alloc] init];
	if (![_headers[section - _showsOptions] isEqual:kPinnedHeader]) return nil;
	// A view of its own, since a title can't have a symbol.
	UITableViewHeaderFooterView *header = [[UITableViewHeaderFooterView alloc] initWithReuseIdentifier:nil];
	UIListContentConfiguration *content = [UIListContentConfiguration groupedHeaderConfiguration];
	content.text = QTPText(@"Pinned");
	content.textProperties.color = QTPPinColor();
	UIFontDescriptor *bold = [content.textProperties.font.fontDescriptor fontDescriptorWithSymbolicTraits:UIFontDescriptorTraitBold];
	content.textProperties.font = [UIFont fontWithDescriptor:bold size:0];
	content.image = [UIImage systemImageNamed:@"pin.fill"];
	content.imageProperties.tintColor = QTPPinColor();
	content.imageProperties.preferredSymbolConfiguration = [UIImageSymbolConfiguration configurationWithTextStyle:UIFontTextStyleFootnote];
	content.imageToTextPadding = 6;
	header.contentConfiguration = content;
	return header;
}

- (NSArray<NSString *> *)sectionIndexTitlesForTableView:(UITableView *)tableView {
	if (!_headers || [self searchText].length || QTPViewModeOfList(QTPListHome) != QTPViewByLetter || !QTPShowsLetterIndex(QTPListHome)) return nil;
	NSMutableArray<NSString *> *titles = [_headers mutableCopy];
	if ([titles.firstObject isEqualToString:kPinnedHeader]) titles[0] = @"★";
	return titles;
}

- (NSInteger)tableView:(UITableView *)tableView sectionForSectionIndexTitle:(NSString *)title atIndex:(NSInteger)index {
	return index + _showsOptions;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
	if ([self isOptionSection:section] || _sections[section - _showsOptions].count) return nil;
	if (!_entries.count) return QTPText(@"No installed tweak has a settings page.");
	return [self searchText].length ? QTPText(@"No matching tweaks.") : QTPText(@"All tweaks are hidden. Show them again in the Advanced tab.");
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	if ([self isOptionSection:indexPath.section]) {
		QTPViewOptionsCell *options = [tableView dequeueReusableCellWithIdentifier:kOptionCellIdentifier forIndexPath:indexPath];
		__weak QTPRootViewController *page = self;
		[options showOptionsOfList:QTPListHome modeChanged:^{ [page modeChanged]; } indexChanged:^{ [page.tableView reloadSectionIndexTitles]; }];
		return options;
	}
	QTPSetting *setting = [self settingAtIndexPath:indexPath];
	if (setting) return [self cellForSetting:setting atIndexPath:indexPath];
	BOOL pinned = [_headers[indexPath.section - _showsOptions] isEqual:kPinnedHeader];
	// Cells of their own, since an inset set on a cell cannot be taken back to the automatic one.
	UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:pinned ? kPinnedCellIdentifier : kCellIdentifier forIndexPath:indexPath];
	// The line between pinned rows stops short of both edges.
	if (pinned) {
		cell.separatorInset = UIEdgeInsetsMake(0, 16, 0, 16);
		[(QTPPinnedCell *)cell setFirst:indexPath.row == 0 last:indexPath.row == [tableView numberOfRowsInSection:indexPath.section] - 1];
	}
	QTPEntry *entry = [self entryAtIndexPath:indexPath];
	UIListContentConfiguration *content = entry.listContent;
	NSNumber *disabled = _disabledEntries[entry.identifier];
	if (disabled) {
		content.secondaryText = disabled.boolValue ? QTPText(@"Turned off") : QTPText(@"Partly turned off");
		content.secondaryTextProperties.font = [UIFont preferredFontForTextStyle:UIFontTextStyleCaption1];
		content.secondaryTextProperties.color = UIColor.secondaryLabelColor;
	}
	cell.contentConfiguration = content;
	cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
	// Set for every row, since cells are reused.
	QTPShowPinnedBar(cell, pinned);
	cell.backgroundColor = pinned ? QTPPinnedRowColor() : UIColor.secondarySystemGroupedBackgroundColor;
	return cell;
}

// Here rather than with the rest of the cell, since the table view sets its own color after that.
- (void)tableView:(UITableView *)tableView willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)indexPath {
	if (![cell respondsToSelector:@selector(setSeparatorColor:)]) return;
	BOOL pinned = ![self isOptionSection:indexPath.section] && [_headers[indexPath.section - _showsOptions] isEqual:kPinnedHeader];
	[cell setSeparatorColor:pinned ? QTPPinnedSeparatorColor() : tableView.separatorColor];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	if ([self isOptionSection:indexPath.section]) return;
	// A second tap during the transition would push the same page twice, which UIKit does not allow.
	if (self.navigationController.topViewController != self) return;

	QTPSetting *setting = [self settingAtIndexPath:indexPath];
	QTPEntry *entry = setting ? setting.entry : [self entryAtIndexPath:indexPath];
	if (![self openEntry:entry animated:YES]) {
		[tableView deselectRowAtIndexPath:indexPath animated:YES];
		return;
	}
	[setting revealInPage:self.navigationController.topViewController];
}

#pragma mark - Menu of a row

- (UIContextMenuConfiguration *)tableView:(UITableView *)tableView
	contextMenuConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath
	                                    point:(CGPoint)point {
	if ([self isOptionSection:indexPath.section] || [self settingAtIndexPath:indexPath]) return nil;
	QTPEntry *entry = [self entryAtIndexPath:indexPath];
	return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray<UIMenuElement *> *suggested) {
		return [self menuForEntry:entry];
	}];
}

- (UIMenu *)menuForEntry:(QTPEntry *)entry {
	BOOL pinned = [QTPPinnedEntries() containsObject:entry.identifier];
	BOOL hidden = [_hidden containsObject:entry.identifier];
	NSArray<NSString *> *domains = QTPSavedDomains(entry);

	UIAction *pin = [UIAction actionWithTitle:pinned ? QTPText(@"Unpin") : QTPText(@"Pin")
	                                    image:[UIImage systemImageNamed:pinned ? @"pin.slash" : @"pin"]
	                               identifier:nil
	                                  handler:^(UIAction *action) {
		QTPSetEntryPinned(entry.identifier, !pinned);
		[self applySearch];
	}];
	// A search also finds hidden ones.
	UIAction *hide = [UIAction actionWithTitle:hidden ? QTPText(@"Unhide") : QTPText(@"Hide")
	                                     image:[UIImage systemImageNamed:hidden ? @"eye" : @"eye.slash"]
	                                identifier:nil
	                                   handler:^(UIAction *action) {
		QTPSetEntryHidden(entry.identifier, !hidden);
		[self applySearch];
	}];
	UIAction *info = [UIAction actionWithTitle:QTPText(@"Info")
	                                     image:[UIImage systemImageNamed:@"info.circle"]
	                                identifier:nil
	                                   handler:^(UIAction *action) {
		[self showInfoOfEntry:entry];
	}];
	UIAction *export = [UIAction actionWithTitle:QTPText(@"Export DEB")
	                                       image:[UIImage systemImageNamed:@"shippingbox"]
	                                  identifier:nil
	                                     handler:^(UIAction *action) {
		[self exportEntry:entry];
	}];
	UIAction *reset = [UIAction actionWithTitle:QTPText(@"Reset Settings")
	                                      image:[UIImage systemImageNamed:@"arrow.counterclockwise"]
	                                 identifier:nil
	                                    handler:^(UIAction *action) {
		[self askToResetEntry:entry domains:domains];
	}];
	reset.attributes = UIMenuElementAttributesDestructive;
	if (!domains.count) reset = [self grayActionLike:reset forEntry:entry];
	UIAction *backUp = [UIAction actionWithTitle:QTPText(@"Back Up Settings")
	                                       image:[UIImage systemImageNamed:@"clock.arrow.circlepath"]
	                                  identifier:nil
	                                     handler:^(UIAction *action) {
		QTPBackUpEntries(@[entry], self, nil);
	}];
	if (!QTPHasSettings(entry)) backUp = [self grayActionLike:backUp forEntry:entry];
	UIMenu *(^group)(NSArray<UIMenuElement *> *) = ^(NSArray<UIMenuElement *> *actions) {
		return [UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:actions];
	};
	return [UIMenu menuWithTitle:@"" children:@[group(@[pin, hide, info]), group(@[export]), group(@[backUp, reset])]];
}

// Looks disabled but tells why when tapped, which a disabled one cannot.
- (UIAction *)grayActionLike:(UIAction *)original forEntry:(QTPEntry *)entry {
	UIColor *gray = UIColor.tertiaryLabelColor;
	UIAction *action = [UIAction actionWithTitle:original.title
	                                       image:[original.image imageWithTintColor:gray renderingMode:UIImageRenderingModeAlwaysOriginal]
	                                  identifier:nil
	                                     handler:^(UIAction *tapped) {
		[self showMessage:QTPWhyNoSettings(entry) title:entry.title];
	}];
	// Private, and not known to be there on iOS 15.
	if ([action respondsToSelector:@selector(setAttributedTitle:)]) {
		action.attributedTitle = [[NSAttributedString alloc] initWithString:original.title attributes:@{NSForegroundColorAttributeName: gray}];
	}
	return action;
}

- (void)showInfoOfEntry:(QTPEntry *)entry {
	QTPPackage *package = [QTPPackage packageOfEntry:entry.identifier];
	if (!package) {
		[self showMessage:QTPText(@"No installed package has this settings page.") title:entry.title];
		return;
	}
	NSMutableArray<NSString *> *lines = [NSMutableArray arrayWithObject:package.identifier];
	void (^add)(NSString *, NSString *) = ^(NSString *label, NSString *value) {
		if (value.length) [lines addObject:[NSString stringWithFormat:@"%@: %@", label, value]];
	};
	add(QTPText(@"Version"), package.version);
	add(QTPText(@"Author"), package.author);
	add(QTPText(@"Section"), package.section);
	add(QTPText(@"Architecture"), package.architecture);
	if (package.installedSize) {
		add(QTPText(@"Size"), [NSByteCountFormatter stringFromByteCount:package.installedSize countStyle:NSByteCountFormatterCountStyleFile]);
	}
	NSDate *date = package.installDate;
	if (![date isEqualToDate:NSDate.distantPast]) {
		add(QTPText(@"Installed"), [NSDateFormatter localizedStringFromDate:date dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterShortStyle]);
	}
	add(QTPText(@"Depends on"), [package.dependencies componentsJoinedByString:@", "]);
	if (package.summary) [lines addObject:[@"\n" stringByAppendingString:package.summary]];

	UIAlertController *alert = [UIAlertController alertControllerWithTitle:entry.title
	                                                               message:[lines componentsJoinedByString:@"\n"]
	                                                        preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Copy Bundle ID") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
		UIPasteboard.generalPasteboard.string = package.identifier;
	}]];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"OK") style:UIAlertActionStyleCancel handler:nil]];
	[self presentViewController:alert animated:YES completion:nil];
}

- (void)exportEntry:(QTPEntry *)entry {
	QTPPackage *package = [QTPPackage packageOfEntry:entry.identifier];
	if (package) {
		QTPExportPackages(@[package], self);
	} else {
		[self showMessage:QTPText(@"No installed package has this settings page.") title:entry.title];
	}
}

- (void)askToResetEntry:(QTPEntry *)entry domains:(NSArray<NSString *> *)domains {
	NSArray<NSString *> *files = QTPSavedFiles(domains);
	NSString *message = QTPText(@"Everything you changed in it goes back to its default. This cannot be undone.");
	// Just saved settings can take a moment to reach their file.
	if (files.count) {
		NSMutableArray<NSString *> *names = [NSMutableArray array];
		for (NSString *file in files) [names addObject:QTPShortPath(file)];
		message = [message stringByAppendingFormat:@"\n\n%@\n%@", files.count == 1 ? QTPText(@"Tweak's settings file:") : QTPText(@"Tweak's settings files:"),
		           [names componentsJoinedByString:@"\n\n"]];
	}
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:QTPText(@"Reset %@?"), entry.title]
	                                                               message:message
	                                                        preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
	[files enumerateObjectsUsingBlock:^(NSString *file, NSUInteger i, BOOL *stop) {
		// Numbered in the order of the paths above when there is more than one.
		NSString *title = files.count == 1 ? QTPText(@"Open in Filza") : [NSString stringWithFormat:QTPText(@"Open in Filza (%lu)"), (unsigned long)i + 1];
		[alert addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
			QTPOpenInFilza(file, self);
		}]];
	}];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Reset") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
		BOOL done = QTPResetEntry(entry, domains);
		[self showMessage:done ? QTPText(@"The settings were reset. A respring may be needed.") : QTPText(@"Some settings could not be removed.")
		            title:entry.title];
	}]];
	[self presentViewController:alert animated:YES completion:nil];
}

#pragma mark - Opening pages

- (BOOL)openEntry:(QTPEntry *)entry animated:(BOOL)animated {
	QTPLog(@"[open] %@ (%@)", entry.title, entry.bundlePath ?: entry.plistName);
	QTPSetPendingPage(entry.title);

	NSError *error = nil;
	UIViewController *pane = QTPBuildPane(entry, &error);
	if (!pane) {
		QTPSetPendingPage(nil);
		[self showMessage:error.localizedDescription title:entry.title];
		return NO;
	}
	// Settings has no tab bar, so pages are not made to leave room for one.
	pane.hidesBottomBarWhenPushed = YES;
	// Pages opened from this one take it over.
	if ([pane respondsToSelector:@selector(setRootController:)]) {
		[(PSViewController *)pane setRootController:(id)self.navigationController];
	}
	[self.navigationController pushViewController:pane animated:animated];
	return YES;
}

- (QTPEntry *)entryNamed:(NSString *)name {
	for (QTPEntry *entry in _entries) {
		if ([entry.identifier isEqualToString:name]) return entry;
	}
	for (QTPEntry *entry in _entries) {
		if ([entry.title localizedCaseInsensitiveCompare:name] == NSOrderedSame) return entry;
		if ([entry.plistName caseInsensitiveCompare:name] == NSOrderedSame) return entry;
	}
	return nil;
}

- (void)openEntryNamed:(NSString *)name {
	// The list is only read once the view is loaded, which it is not yet when a link starts the app.
	[self loadViewIfNeeded];
	QTPEntry *entry = [self entryNamed:name];
	if (!entry) {
		[self reloadEntries];
		entry = [self entryNamed:name];
	}
	QTPLog(@"[link] %@: %@", name, entry ? @"found" : @"not installed");

	// Whatever is open goes first: an alert, a share sheet, the search field, another page.
	UINavigationController *navigation = self.navigationController;
	if (navigation.presentedViewController) [navigation dismissViewControllerAnimated:NO completion:nil];
	navigation.tabBarController.selectedViewController = navigation;
	[self endSearch];
	[navigation popToRootViewControllerAnimated:NO];

	if (entry) {
		[self openEntry:entry animated:NO];
	} else {
		// Presented once the window is up, which it is not yet when a link starts the app.
		dispatch_async(dispatch_get_main_queue(), ^{
			[self showMessage:QTPText(@"This tweak is not installed, or it has no settings page.") title:name];
		});
	}
}

#pragma mark - Navigation

// On every page of a tweak, the one chosen in Appearance. A page that has a button of its own there keeps it.
- (void)addPageButtonTo:(UIViewController *)page {
	if (page == self) return;
	UIBarButtonItem *shown = page.navigationItem.rightBarButtonItem;
	BOOL ours = shown && shown.target == self;
	if (!ours && page.navigationItem.rightBarButtonItems.count) return;
	QTPPageButton chosen = QTPChosenPageButton();
	if (chosen == QTPPageButtonNone) {
		if (ours) page.navigationItem.rightBarButtonItem = nil;
		return;
	}
	BOOL home = chosen == QTPPageButtonHome;
	SEL action = home ? @selector(homeTapped) : @selector(respringTapped);
	if (ours && shown.action == action) return;
	// A button of its own, since a bar button item cannot tell a tap from a hold.
	UIButton *view = [UIButton buttonWithType:UIButtonTypeSystem];
	[view setImage:[UIImage systemImageNamed:home ? @"house" : QTPToolSymbol(QTPToolRespring)] forState:UIControlStateNormal];
	[view addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
	[view addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(pageButtonHeld:)]];
	view.accessibilityLabel = home ? QTPText(@"Home") : QTPToolTitle(QTPToolRespring);
	[view.widthAnchor constraintGreaterThanOrEqualToConstant:36].active = YES;
	UIBarButtonItem *button = [[UIBarButtonItem alloc] initWithCustomView:view];
	// Not used by a custom view, but tells above whether the button is ours and which it is.
	button.target = self;
	button.action = action;
	page.navigationItem.rightBarButtonItem = button;
}

- (void)updatePageButtons {
	for (UIViewController *page in self.navigationController.viewControllers) [self addPageButtonTo:page];
}

// Holding the button does what the other choice of it would. A respring still asks first.
- (void)pageButtonHeld:(UILongPressGestureRecognizer *)hold {
	if (hold.state != UIGestureRecognizerStateBegan) return;
	[[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
	if (QTPChosenPageButton() == QTPPageButtonHome) [self respringTapped];
	else [self homeTapped];
}

- (void)homeTapped {
	// A text field only saves what was typed once it is left.
	[self.navigationController.topViewController.view endEditing:YES];
	[self.navigationController popToRootViewControllerAnimated:YES];
}

- (void)respringTapped {
	UIViewController *page = self.navigationController.topViewController;
	// A text field only saves what was typed once it is left.
	[page.view endEditing:YES];
	QTPAskToRunTool(QTPToolRespring, page, nil, nil);
}

- (void)navigationController:(UINavigationController *)navigationController
      willShowViewController:(UIViewController *)viewController
                    animated:(BOOL)animated {
	// Only the arrow leads back to it, since a name beside that would push the title aside.
	viewController.navigationItem.backButtonDisplayMode = UINavigationItemBackButtonDisplayModeMinimal;
	[self addPageButtonTo:viewController];
}

- (void)navigationController:(UINavigationController *)navigationController
       didShowViewController:(UIViewController *)viewController
                    animated:(BOOL)animated {
	if (viewController == self) {
		// Some pages color the whole window and leave it so.
		self.view.window.tintColor = nil;
		return;
	}
	// The page may have cleared its buttons as it appeared.
	[self addPageButtonTo:viewController];
	QTPLog(@"[open] on screen: %@", NSStringFromClass(viewController.class));
	QTPSetPendingPage(nil);
}

@end
