#import "QTPExportViewController.h"
#import "QTPCommon.h"
#import "QTPExport.h"
#import "QTPNoteHeader.h"
#import "QTPPackage.h"
#import "QTPText.h"

static NSString *const kCellIdentifier = @"package";

@interface QTPExportViewController () <UISearchBarDelegate>
@end

@implementation QTPExportViewController {
	NSArray<QTPPackage *> *_all;    // nil until they are read
	NSArray<QTPPackage *> *_tweaks; // those with a tweak or an app
	NSArray<QTPPackage *> *_shown;
	// Identifiers. Kept while the other list is shown.
	NSMutableSet<NSString *> *_picked;
	UISegmentedControl *_filter;
	UISearchBar *_searchBar;
	UIBarButtonItem *_exportButton;
}

- (instancetype)init {
	if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) {
		self.title = QTPText(@"Export DEB");
		_picked = [NSMutableSet set];
	}
	return self;
}

- (void)viewDidLoad {
	[super viewDidLoad];
	[self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:kCellIdentifier];

	_filter = [[UISegmentedControl alloc] initWithItems:@[QTPText(@"Tweaks and Apps"), QTPText(@"All Packages")]];
	_filter.selectedSegmentIndex = 0;
	_filter.translatesAutoresizingMaskIntoConstraints = NO;
	[_filter addTarget:self action:@selector(showList) forControlEvents:UIControlEventValueChanged];
	_searchBar = QTPSearchBar(self);
	_searchBar.autocapitalizationType = UITextAutocapitalizationTypeNone;
	self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;

	UIView *header = QTPSearchHeader(_searchBar, 108);
	[header addSubview:_filter];
	[NSLayoutConstraint activateConstraints:@[
		[_filter.leadingAnchor constraintEqualToAnchor:header.layoutMarginsGuide.leadingAnchor],
		[_filter.trailingAnchor constraintEqualToAnchor:header.layoutMarginsGuide.trailingAnchor],
		[_filter.topAnchor constraintEqualToAnchor:_searchBar.bottomAnchor constant:4],
	]];
	self.tableView.tableHeaderView = header;

	// The only button up there: with a second one the title no longer fits in the middle.
	_exportButton = [[UIBarButtonItem alloc] initWithTitle:QTPText(@"Export") style:UIBarButtonItemStylePlain target:self action:@selector(exportPicked)];
	_exportButton.enabled = NO;
	self.navigationItem.rightBarButtonItem = _exportButton;

	self.tableView.backgroundView = QTPSpinner();

	// Goes through the list of files of every package.
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		NSMutableArray<QTPPackage *> *all = [NSMutableArray array], *tweaks = [NSMutableArray array];
		for (QTPPackage *package in [QTPPackage installedPackages]) {
			// Some only stand for a feature of the device and have nothing to export.
			if (![package files].count) continue;
			[all addObject:package];
			if ([package isTweakOrApp]) [tweaks addObject:package];
		}
		dispatch_async(dispatch_get_main_queue(), ^{
			self->_all = all;
			self->_tweaks = tweaks;
			self.tableView.backgroundView = nil;
			[self showList];
		});
	});
}

- (void)showList {
	_shown = _filter.selectedSegmentIndex == 0 ? _tweaks : _all;
	NSString *wanted = [_searchBar.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
	if (wanted.length) {
		_shown = [_shown filteredArrayUsingPredicate:
			[NSPredicate predicateWithFormat:@"name CONTAINS[cd] %@ OR identifier CONTAINS[cd] %@", wanted, wanted]];
	}
	[self.tableView reloadData];
	_exportButton.enabled = _picked.count > 0;
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)text {
	[self showList];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
	[searchBar resignFirstResponder];
}

- (BOOL)allShownArePicked {
	for (QTPPackage *package in _shown) {
		if (![_picked containsObject:package.identifier]) return NO;
	}
	return YES;
}

- (void)pickAll {
	NSArray<NSString *> *identifiers = [_shown valueForKey:@"identifier"];
	if ([self allShownArePicked]) {
		[_picked minusSet:[NSSet setWithArray:identifiers]];
	} else {
		[_picked addObjectsFromArray:identifiers];
	}
	[self showList];
}

- (void)exportPicked {
	NSPredicate *picked = [NSPredicate predicateWithBlock:^BOOL(QTPPackage *package, NSDictionary *bindings) {
		return [self->_picked containsObject:package.identifier];
	}];
	QTPExportPackages([_all filteredArrayUsingPredicate:picked], self);
}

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
	UIButton *pickAll = nil;
	if (_shown.count) pickAll = QTPNoteButton([self allShownArePicked] ? QTPText(@"Deselect All") : QTPText(@"Select All"), self, @selector(pickAll));
	return QTPNoteHeader(tableView, QTPText(@"Turn installed tweaks back into .deb files.\n\n"
	             "Tip: you can also touch and hold a tweak in the Home tab to export it."),
	                     [NSString stringWithFormat:QTPText(@"%lu selected"), (unsigned long)_picked.count], pickAll);
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
	return _shown.count ? nil : QTPText(@"No packages found.");
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kCellIdentifier forIndexPath:indexPath];
	QTPPackage *package = _shown[indexPath.row];
	UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
	content.text = package.name;
	content.secondaryText = [NSString stringWithFormat:@"%@  %@", package.identifier, package.version];
	content.secondaryTextProperties.color = UIColor.secondaryLabelColor;
	cell.contentConfiguration = content;
	cell.accessoryType = [_picked containsObject:package.identifier] ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
	return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	NSString *identifier = _shown[indexPath.row].identifier;
	if ([_picked containsObject:identifier]) {
		[_picked removeObject:identifier];
	} else {
		[_picked addObject:identifier];
	}
	// All of it, for the count above the list.
	[self showList];
}

@end
