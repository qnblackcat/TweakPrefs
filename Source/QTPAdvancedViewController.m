#import "QTPAdvancedViewController.h"
#import "QTPAboutViewController.h"
#import "QTPAppearanceViewController.h"
#import "QTPBackupViewController.h"
#import "QTPCommon.h"
#import "QTPText.h"
#import "QTPEntry.h"
#import "QTPExportViewController.h"
#import "QTPHeaderView.h"
#import "QTPHiddenViewController.h"
#import "QTPSettingsApp.h"
#import "QTPSpotlight.h"

static NSString *const kSwitchCellIdentifier = @"switch";
static NSString *const kLinkCellIdentifier = @"link";

typedef NS_ENUM(NSInteger, Section) {
	SectionSettings,
	SectionAppearance,
	SectionBackup,
	SectionExport,
	SectionHidden,
	SectionAbout,
	SectionCount,
};

@implementation QTPAdvancedViewController

- (instancetype)init {
	return [super initWithStyle:UITableViewStyleInsetGrouped];
}

- (void)viewDidLoad {
	[super viewDidLoad];
	self.tableView.tableHeaderView = [[QTPHeaderView alloc] initWithText:QTPText(@"Advanced") searchBar:nil];
	[self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:kSwitchCellIdentifier];
	[self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:kLinkCellIdentifier];
	self.navigationItem.backButtonTitle = QTPText(@"Advanced");
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	[(QTPHeaderView *)self.tableView.tableHeaderView updateLogoInTable:self.tableView];
}

- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
	[(QTPHeaderView *)self.tableView.tableHeaderView listDidScroll:scrollView];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
	return SectionCount;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
	if (section == SectionAppearance) return QTPText(@"App icon, logo, search bar, footnote and Spotlight.");
	if (section == SectionHidden) return QTPText(@"Choose which tweaks show in the Home page.");
	if (section == SectionExport) return QTPText(@"Converts installed packages to .deb files.");
	if (section == SectionBackup) return QTPText(@"Back Up & Restore tweak's settings.");
	if (section == SectionAbout) return nil;
	return QTPCanHideFromSettings()
		? QTPText(@"Turn this off to disable PreferenceLoader, so tweaks won't show in the Settings app anymore.")
		: QTPText(@"The installed PreferenceLoader always shows tweaks in the Settings app. "
		           "Update it to be able to turn this off.");
}

- (BOOL)isLink:(NSIndexPath *)indexPath {
	return indexPath.section != SectionSettings;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	if ([self isLink:indexPath]) {
		UITableViewCell *link = [tableView dequeueReusableCellWithIdentifier:kLinkCellIdentifier forIndexPath:indexPath];
		UIListContentConfiguration *text = [UIListContentConfiguration cellConfiguration];
		switch (indexPath.section) {
			case SectionAppearance:
				text.text = QTPText(@"Appearance");
				QTPSetSymbol(text, @"paintbrush");
				break;
			case SectionHidden:
				text.text = QTPText(@"Show Tweaks");
				QTPSetSymbol(text, @"eye");
				break;
			case SectionExport:
				text.text = QTPText(@"Export DEB");
				QTPSetSymbol(text, @"shippingbox");
				break;
			case SectionBackup:
				text.text = QTPText(@"Back Up & Restore");
				QTPSetSymbol(text, @"clock.arrow.circlepath");
				break;
			case SectionAbout:
				text.text = QTPText(@"About");
				QTPSetSymbol(text, @"info.circle");
				break;
		}
		link.contentConfiguration = text;
		link.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
		return link;
	}

	UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kSwitchCellIdentifier forIndexPath:indexPath];
	UIListContentConfiguration *content = [UIListContentConfiguration cellConfiguration];
	UISwitch *toggle = [[UISwitch alloc] init];
	content.text = QTPText(@"Keep PreferenceLoader");
	QTPSetSymbol(content, @"gearshape");
	toggle.on = QTPShowsInSettings();
	toggle.enabled = QTPCanHideFromSettings();
	[toggle addTarget:self action:@selector(showsInSettingsChanged:) forControlEvents:UIControlEventValueChanged];
	cell.contentConfiguration = content;
	cell.selectionStyle = UITableViewCellSelectionStyleNone;
	cell.accessoryView = toggle;
	return cell;
}

- (NSIndexPath *)tableView:(UITableView *)tableView willSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	return [self isLink:indexPath] ? indexPath : nil;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	Class page = QTPHiddenViewController.class;
	if (indexPath.section == SectionAppearance) page = QTPAppearanceViewController.class;
	if (indexPath.section == SectionAbout) page = QTPAboutViewController.class;
	if (indexPath.section == SectionExport) page = QTPExportViewController.class;
	if (indexPath.section == SectionBackup) page = QTPBackupViewController.class;
	QTPPushPage([[page alloc] init], self);
}

- (void)showsInSettingsChanged:(UISwitch *)toggle {
	QTPSetShowsInSettings(toggle.on);
	QTPIndexEntries([QTPEntry installedEntries]);
}

@end
