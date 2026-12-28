#import "QTPBackupViewController.h"
#import "QTPBackup.h"
#import "QTPBackupItemsViewController.h"
#import "QTPBackupPrompt.h"
#import "QTPCommon.h"
#import "QTPFilza.h"
#import "QTPNoteHeader.h"
#import "QTPText.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

static NSString *const kActionCellIdentifier = @"action";
static NSString *const kBackupCellIdentifier = @"backup";

typedef NS_ENUM(NSInteger, Section) {
	SectionActions,
	SectionBackups,
	SectionCount,
};

typedef NS_ENUM(NSInteger, Action) {
	ActionCreate,
	ActionImport,
	ActionOpenFolder,
	ActionCount,
};

@interface QTPBackupViewController () <UIDocumentPickerDelegate>
@end

@implementation QTPBackupViewController {
	NSArray<QTPBackup *> *_backups;
	NSDateFormatter *_formatter;
}

- (instancetype)init {
	if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) {
		self.title = QTPText(@"Back Up & Restore");
		_formatter = [[NSDateFormatter alloc] init];
		_formatter.dateStyle = NSDateFormatterMediumStyle;
		_formatter.timeStyle = NSDateFormatterShortStyle;
	}
	return self;
}

- (void)viewDidLoad {
	[super viewDidLoad];
	self.navigationItem.backButtonDisplayMode = UINavigationItemBackButtonDisplayModeMinimal;
	[self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:kActionCellIdentifier];
	[self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:kBackupCellIdentifier];
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	[self reload];
}

- (void)reload {
	_backups = [QTPBackup savedBackups];
	[self.tableView reloadData];
}

#pragma mark - Table

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
	return SectionCount;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return section == SectionActions ? ActionCount : _backups.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
	return UITableViewAutomaticDimension;
}

- (CGFloat)tableView:(UITableView *)tableView estimatedHeightForHeaderInSection:(NSInteger)section {
	return section == SectionActions ? 80 : 40;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
	if (section != SectionActions) return nil;
	return QTPNoteHeader(tableView, QTPText(@"Keep the settings of your tweaks in a file, and put them back after a new jailbreak or on another device.\n\n"
	                             "Tip: you can also touch and hold a tweak in the Home tab to back up only that one."), nil, nil);
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
	return section == SectionBackups ? QTPText(@"Backups") : nil;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
	if (section != SectionBackups) return nil;
	return _backups.count ? QTPText(@"Swipe a backup to the left to share or delete it.") : QTPText(@"There are no backups yet.");
}

- (NSString *)titleOfBackup:(QTPBackup *)backup {
	if (backup.automatic) return QTPText(@"Before Restore");
	return backup.items.count == 1 ? backup.items.firstObject.title : [_formatter stringFromDate:backup.date];
}

- (NSString *)detailsOfBackup:(QTPBackup *)backup {
	NSUInteger count = backup.items.count;
	NSString *tweaks = [NSString stringWithFormat:count == 1 ? QTPText(@"%lu tweak") : QTPText(@"%lu tweaks"), (unsigned long)count];
	// Whichever of the two is not the title.
	NSString *first = count == 1 || backup.automatic ? [_formatter stringFromDate:backup.date] : tweaks;
	return [@[first, backup.system, backup.environment] componentsJoinedByString:@" · "];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	if (indexPath.section == SectionActions) {
		UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kActionCellIdentifier forIndexPath:indexPath];
		UIListContentConfiguration *content = [UIListContentConfiguration cellConfiguration];
		NSString *symbol = nil;
		switch ((Action)indexPath.row) {
			case ActionCreate: content.text = QTPText(@"Create Backup"); symbol = @"plus.circle"; break;
			case ActionImport: content.text = QTPText(@"Import from File…"); symbol = @"square.and.arrow.down"; break;
			default: content.text = QTPText(@"Open Folder in Filza"); symbol = @"folder"; break;
		}
		QTPSetSymbol(content, symbol);
		cell.contentConfiguration = content;
		cell.accessoryType = indexPath.row == ActionCreate ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
		return cell;
	}
	UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kBackupCellIdentifier forIndexPath:indexPath];
	QTPBackup *backup = _backups[indexPath.row];
	UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
	content.text = [self titleOfBackup:backup];
	content.secondaryText = [self detailsOfBackup:backup];
	content.secondaryTextProperties.color = UIColor.secondaryLabelColor;
	cell.contentConfiguration = content;
	cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
	return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	[tableView deselectRowAtIndexPath:indexPath animated:YES];
	// A second tap during the transition would push another page.
	if (self.navigationController.topViewController != self) return;
	if (indexPath.section == SectionBackups) {
		QTPBackup *backup = _backups[indexPath.row];
		[self openPage:[[QTPBackupItemsViewController alloc] initWithBackup:backup title:[self titleOfBackup:backup]]];
	} else if (indexPath.row == ActionCreate) {
		[self openPage:[[QTPBackupItemsViewController alloc] initWithBackup:nil title:QTPText(@"Create Backup")]];
	} else if (indexPath.row == ActionImport) {
		UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypePropertyList] asCopy:YES];
		picker.delegate = self;
		[self presentViewController:picker animated:YES completion:nil];
	} else {
		QTPOpenInFilza([QTPBackup directory], self);
	}
}

- (void)openPage:(UIViewController *)page {
	[self.navigationController pushViewController:page animated:YES];
}

- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
	if (!urls.count) return;
	NSError *error = nil;
	if ([QTPBackup importFile:urls.firstObject error:&error]) {
		[self reload];
	} else {
		QTPShowMessage(QTPText(@"Import Failed"), error.localizedDescription, self);
	}
}

#pragma mark - Swiping

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
	if (indexPath.section != SectionBackups) return nil;
	QTPBackup *backup = _backups[indexPath.row];
	UIContextualAction *remove = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive
	                                                                     title:QTPText(@"Delete")
	                                                                   handler:^(UIContextualAction *action, UIView *view, void (^done)(BOOL)) {
		// The row stays until it is confirmed.
		done(NO);
		[self askToRemove:backup];
	}];
	UIContextualAction *share = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal
	                                                                    title:QTPText(@"Share")
	                                                                  handler:^(UIContextualAction *action, UIView *view, void (^done)(BOOL)) {
		done(YES);
		QTPShareBackup(backup, self);
	}];
	share.backgroundColor = UIColor.systemBlueColor;
	UISwipeActionsConfiguration *actions = [UISwipeActionsConfiguration configurationWithActions:@[remove, share]];
	actions.performsFirstActionWithFullSwipe = NO;
	return actions;
}

- (void)askToRemove:(QTPBackup *)backup {
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:QTPText(@"Delete Backup?")
	                                                               message:[NSString stringWithFormat:QTPText(@"%@\nThis cannot be undone."), [self titleOfBackup:backup]]
	                                                        preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Delete") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
		BOOL removed = [backup remove];
		[self reload];
		if (!removed) QTPShowMessage([self titleOfBackup:backup], QTPText(@"The backup could not be deleted."), self);
	}]];
	[self presentViewController:alert animated:YES completion:nil];
}

@end
