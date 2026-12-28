#import "QTPAppearanceViewController.h"
#import "QTPAppIcon.h"
#import "QTPAppIconViewController.h"
#import "QTPCommon.h"
#import "QTPEntry.h"
#import "QTPListOptions.h"
#import "QTPSettingsApp.h"
#import "QTPSpotlight.h"
#import "QTPTabBarController.h"
#import "QTPText.h"

static NSString *const kCellIdentifier = @"switch";
static NSString *const kIconCellIdentifier = @"icon";

typedef NS_ENUM(NSInteger, Section) {
	SectionIcon,
	SectionPages, // the logo, the search bar, the footnote, then the names in the tab bar
	SectionSpotlight,
	SectionCount,
};

@implementation QTPAppearanceViewController

- (instancetype)init {
	if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) {
		self.title = QTPText(@"Appearance");
	}
	return self;
}

- (void)viewDidLoad {
	[super viewDidLoad];
	[self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:kCellIdentifier];
	[self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:kIconCellIdentifier];
	self.navigationItem.backButtonDisplayMode = UINavigationItemBackButtonDisplayModeMinimal;
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	// The icon may have been changed in its page.
	[self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
	return SectionCount;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return section == SectionPages ? 4 : 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
	if (section == SectionIcon) return nil;
	if (section == SectionPages) return QTPText(@"The footnote is the small text at the end of the Home and Tools pages.");
	// Why the switch is dimmed.
	if (QTPShowsInSettings()) return QTPText(@"While tweaks show in Settings, their Spotlight results come from there.");
	return QTPText(@"Shows tweaks in Spotlight and opens them in this app.");
}

- (UITableViewCell *)iconCellAtIndexPath:(NSIndexPath *)indexPath {
	UITableViewCell *cell = [self.tableView dequeueReusableCellWithIdentifier:kIconCellIdentifier forIndexPath:indexPath];
	UIListContentConfiguration *content = [UIListContentConfiguration valueCellConfiguration];
	content.text = QTPText(@"App Icon");
	content.secondaryText = QTPAppIconTitle(QTPCurrentAppIcon());
	QTPSetSymbol(content, @"app.badge.checkmark");
	cell.contentConfiguration = content;
	cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
	return cell;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	if (indexPath.section == SectionIcon) return [self iconCellAtIndexPath:indexPath];
	UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kCellIdentifier forIndexPath:indexPath];
	UIListContentConfiguration *content = [UIListContentConfiguration cellConfiguration];
	UISwitch *toggle = [[UISwitch alloc] init];
	NSString *symbol;
	SEL action;
	if (indexPath.section == SectionSpotlight) {
		content.text = QTPText(@"Show Tweaks in Spotlight");
		symbol = @"sparkle.magnifyingglass";
		toggle.on = QTPIsInSpotlight();
		toggle.enabled = !QTPShowsInSettings();
		action = @selector(inSpotlightChanged:);
	} else if (indexPath.row == 0) {
		content.text = QTPText(@"Show Logo");
		symbol = @"photo";
		toggle.on = QTPShowsLogo();
		action = @selector(showsLogoChanged:);
	} else if (indexPath.row == 1) {
		content.text = QTPText(@"Show Search Bar");
		symbol = @"magnifyingglass";
		toggle.on = QTPShowsSearchBar();
		action = @selector(showsSearchBarChanged:);
	} else if (indexPath.row == 2) {
		content.text = QTPText(@"Show Footnote");
		symbol = @"text.aligncenter";
		toggle.on = QTPShowsFootnote();
		action = @selector(showsFootnoteChanged:);
	} else {
		content.text = QTPText(@"Show Tab Bar Labels");
		symbol = @"dock.rectangle";
		toggle.on = QTPShowsTabLabels();
		action = @selector(showsTabLabelsChanged:);
	}
	QTPSetSymbol(content, symbol);
	[toggle addTarget:self action:action forControlEvents:UIControlEventValueChanged];
	cell.contentConfiguration = content;
	cell.selectionStyle = UITableViewCellSelectionStyleNone;
	cell.accessoryView = toggle;
	return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	if (indexPath.section != SectionIcon) return;
	[tableView deselectRowAtIndexPath:indexPath animated:YES];
	QTPPushPage([[QTPAppIconViewController alloc] init], self);
}

- (void)showsLogoChanged:(UISwitch *)toggle {
	QTPSetShowsLogo(toggle.on);
}

- (void)showsSearchBarChanged:(UISwitch *)toggle {
	QTPSetShowsSearchBar(toggle.on);
}

- (void)showsFootnoteChanged:(UISwitch *)toggle {
	QTPSetShowsFootnote(toggle.on);
}

- (void)showsTabLabelsChanged:(UISwitch *)toggle {
	QTPSetShowsTabLabels(toggle.on);
	[(QTPTabBarController *)self.tabBarController updateLabels];
}

- (void)inSpotlightChanged:(UISwitch *)toggle {
	QTPSetInSpotlight(toggle.on);
	QTPIndexEntries([QTPEntry installedEntries]);
}

@end
