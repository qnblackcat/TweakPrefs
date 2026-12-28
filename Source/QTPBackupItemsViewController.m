#import "QTPBackupItemsViewController.h"
#import "QTPBackup.h"
#import "QTPBackupPrompt.h"
#import "QTPCommon.h"
#import "QTPEntry.h"
#import "QTPNoteHeader.h"
#import "QTPReset.h"
#import "QTPText.h"
#import "QTPTools.h"

static NSString *const kCellIdentifier = @"tweak";

// A tweak in the list. Either has an item, or an entry, or both when a tweak in the backup is installed.
@interface QTPBackupRow : NSObject
@property (nonatomic, strong) QTPBackupItem *item;
@property (nonatomic, strong) QTPEntry *entry;
@property (nonatomic) BOOL available;
@property (nonatomic) BOOL picked;
@property (nonatomic, readonly) NSString *title;
@end

@implementation QTPBackupRow
- (NSString *)title {
	return self.entry.title ?: self.item.title;
}
@end

@interface QTPBackupItemsViewController () <UISearchBarDelegate>
@end

@implementation QTPBackupItemsViewController {
	QTPBackup *_backup;
	NSArray<QTPEntry *> *_entries;
	NSArray<QTPBackupRow *> *_rows; // nil until they are known
	NSArray<QTPBackupRow *> *_shown;
	UISearchBar *_searchBar;
	UIBarButtonItem *_doneButton;
}

- (instancetype)initWithBackup:(QTPBackup *)backup title:(NSString *)title {
	if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) {
		_backup = backup;
		self.title = title;
	}
	return self;
}

- (void)viewDidLoad {
	[super viewDidLoad];
	[self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:kCellIdentifier];
	self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;

	_searchBar = QTPSearchBar(self);
	self.tableView.tableHeaderView = QTPSearchHeader(_searchBar, 64);

	_doneButton = [[UIBarButtonItem alloc] initWithTitle:_backup ? QTPText(@"Restore") : QTPText(@"Back Up")
	                                               style:UIBarButtonItemStylePlain target:self action:@selector(finish)];
	_doneButton.enabled = NO;
	self.navigationItem.rightBarButtonItem = _doneButton;

	_entries = [QTPEntry installedEntries];
	if (_backup) {
		[self setRows:[self rowsOfBackup]];
		return;
	}
	self.tableView.backgroundView = QTPSpinner();
	NSArray<QTPEntry *> *entries = _entries;
	// Goes through all plists of every tweak.
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		NSMutableArray<QTPBackupRow *> *rows = [NSMutableArray array];
		for (QTPEntry *entry in entries) {
			QTPBackupRow *row = [[QTPBackupRow alloc] init];
			row.entry = entry;
			row.available = row.picked = QTPHasSettings(entry);
			[rows addObject:row];
		}
		dispatch_async(dispatch_get_main_queue(), ^{
			self.tableView.backgroundView = nil;
			[self setRows:rows];
		});
	});
}

- (NSArray<QTPBackupRow *> *)rowsOfBackup {
	NSMutableArray<QTPBackupRow *> *rows = [NSMutableArray array];
	for (QTPBackupItem *item in _backup.items) {
		QTPBackupRow *row = [[QTPBackupRow alloc] init];
		row.item = item;
		for (QTPEntry *entry in _entries) {
			if ([entry.identifier isEqualToString:item.identifier]) row.entry = entry;
		}
		// Settings can be there before their tweak, but only when asked for.
		row.available = YES;
		row.picked = row.entry != nil;
		[rows addObject:row];
	}
	return rows;
}

- (void)setRows:(NSArray<QTPBackupRow *> *)rows {
	_rows = rows;
	[self showList];
}

- (NSArray<QTPBackupRow *> *)pickedRows {
	return [_rows filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"picked == YES"]];
}

- (void)showList {
	NSString *wanted = [_searchBar.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
	_shown = _rows;
	if (wanted.length) _shown = [_rows filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"title CONTAINS[cd] %@", wanted]];
	_doneButton.enabled = [self pickedRows].count > 0;
	[self.tableView reloadData];
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)text {
	[self showList];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
	[searchBar resignFirstResponder];
}

- (BOOL)allShownArePicked {
	for (QTPBackupRow *row in _shown) {
		if (row.available && !row.picked) return NO;
	}
	return YES;
}

- (void)pickAll {
	BOOL pick = ![self allShownArePicked];
	for (QTPBackupRow *row in _shown) row.picked = pick && row.available;
	[self showList];
}

#pragma mark - Table

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
	return _shown ? 1 : 0;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return _shown.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
	return UITableViewAutomaticDimension;
}

- (CGFloat)tableView:(UITableView *)tableView estimatedHeightForHeaderInSection:(NSInteger)section {
	return 80;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
	NSString *note = _backup
		? QTPText(@"Restoring replaces the current settings of the selected tweaks.")
		: QTPText(@"Gray tweaks cannot be backed up. Tap one to see why.");
	UIButton *button = nil;
	if ([[_shown valueForKey:@"available"] containsObject:@YES]) {
		button = QTPNoteButton([self allShownArePicked] ? QTPText(@"Deselect All") : QTPText(@"Select All"), self, @selector(pickAll));
	}
	return QTPNoteHeader(tableView, note, [NSString stringWithFormat:QTPText(@"%lu selected"), (unsigned long)[self pickedRows].count], button);
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
	return _shown.count ? nil : QTPText(@"No matching tweaks.");
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kCellIdentifier forIndexPath:indexPath];
	QTPBackupRow *row = _shown[indexPath.row];
	UIListContentConfiguration *content = [row.entry listContent];
	if (!content) {
		content = [UIListContentConfiguration subtitleCellConfiguration];
		content.text = row.title;
		content.secondaryText = QTPText(@"Not installed");
		content.secondaryTextProperties.color = UIColor.secondaryLabelColor;
		content.image = [UIImage systemImageNamed:@"puzzlepiece.extension"];
		content.imageProperties.reservedLayoutSize = CGSizeMake(29, 29);
	}
	if (!row.available) content.textProperties.color = UIColor.tertiaryLabelColor;
	cell.contentConfiguration = content;
	cell.accessoryType = row.picked ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
	return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	QTPBackupRow *row = _shown[indexPath.row];
	if (!row.available) {
		[tableView deselectRowAtIndexPath:indexPath animated:YES];
		QTPShowMessage(row.title, QTPWhyNoSettings(row.entry), self);
		return;
	}
	row.picked = !row.picked;
	// All of it, for the count above the list.
	[self showList];
}

#pragma mark - Doing it

- (void)finish {
	[_searchBar resignFirstResponder];
	if (_backup) {
		[self askToRestore];
		return;
	}
	QTPBackUpEntries([[self pickedRows] valueForKey:@"entry"], self, ^(BOOL saved) {
		if (saved) [self.navigationController popViewControllerAnimated:YES];
	});
}

- (void)askToRestore {
	NSArray<QTPBackupRow *> *rows = [self pickedRows];
	NSString *title = rows.count == 1 ? [NSString stringWithFormat:QTPText(@"Restore %@?"), rows.firstObject.title]
	                                  : [NSString stringWithFormat:QTPText(@"Restore %lu Tweaks?"), (unsigned long)rows.count];
	NSString *message = QTPText(@"Their current settings are replaced. A copy of those is kept as “Before Restore”, so you can go back.");
	if (!_backup.fitsEnvironment) {
		message = [message stringByAppendingFormat:QTPText(@"\n\nThis backup was made on a %@ jailbreak. Some tweaks may not pick up their settings here."), _backup.environment];
	}
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Restore") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
		[self restore:[rows valueForKey:@"item"]];
	}]];
	[self presentViewController:alert animated:YES completion:nil];
}

- (void)restore:(NSArray<QTPBackupItem *> *)items {
	NSArray<NSString *> *failed = nil;
	if (![_backup restoreItems:items entries:_entries failed:&failed]) {
		QTPShowMessage(QTPText(@"Restore Failed"), QTPText(@"The current settings could not be kept, so nothing was changed."), self);
		return;
	}
	NSString *message = QTPText(@"Respring for all tweaks to use their restored settings.");
	if (failed.count) {
		message = [QTPText(@"Not restored:\n") stringByAppendingFormat:@"%@\n\n%@", [failed componentsJoinedByString:@"\n"], message];
	}
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:QTPText(@"Restore Finished") message:message preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Later") style:UIAlertActionStyleCancel handler:nil]];
	[alert addAction:[UIAlertAction actionWithTitle:@"Respring" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
		QTPRunTool(QTPToolRespring, ^(NSString *error) {
			if (error) QTPShowMessage(@"Respring", error, self);
		});
	}]];
	[self presentViewController:alert animated:YES completion:nil];
}

@end
