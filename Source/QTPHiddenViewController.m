#import "QTPHiddenViewController.h"
#import "QTPText.h"
#import "QTPEntry.h"
#import "QTPListOptions.h"
#import "QTPNoteHeader.h"

static NSString *const kCellIdentifier = @"entry";

@implementation QTPHiddenViewController {
	NSArray<QTPEntry *> *_entries;
}

- (instancetype)init {
	if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) {
		self.title = QTPText(@"Show Tweaks");
	}
	return self;
}

- (void)viewDidLoad {
	[super viewDidLoad];
	_entries = [QTPEntry installedEntries];
	[self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:kCellIdentifier];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return _entries.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
	return _entries.count ? nil : QTPText(@"No installed tweak has a settings page.");
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
	return UITableViewAutomaticDimension;
}

- (CGFloat)tableView:(UITableView *)tableView estimatedHeightForHeaderInSection:(NSInteger)section {
	return 80;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
	if (!_entries.count) return nil;
	NSString *note = [NSString stringWithFormat:QTPText(@"Hide the tweaks you rarely open to keep the Home list short. They keep working%@.\n\n"
	                                        "Tip: you can also touch and hold a tweak in the Home tab to hide it."),
	                                       QTPShowsSearchBar() ? QTPText(@", and you can still find them with search") : @""];
	return QTPNoteHeader(tableView, note, nil, nil);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kCellIdentifier forIndexPath:indexPath];
	QTPEntry *entry = _entries[indexPath.row];
	cell.contentConfiguration = entry.listContent;
	cell.selectionStyle = UITableViewCellSelectionStyleNone;

	UISwitch *toggle = [[UISwitch alloc] init];
	toggle.on = ![QTPHiddenEntries() containsObject:entry.identifier];
	toggle.tag = indexPath.row;
	[toggle addTarget:self action:@selector(shownChanged:) forControlEvents:UIControlEventValueChanged];
	cell.accessoryView = toggle;
	return cell;
}

- (void)shownChanged:(UISwitch *)toggle {
	QTPSetEntryHidden(_entries[toggle.tag].identifier, !toggle.on);
}

@end
