#import "QTPAppearanceViewController.h"
#import "QTPAppIcon.h"
#import "QTPAppIconViewController.h"
#import "QTPCommon.h"
#import "QTPEntry.h"
#import "QTPListOptions.h"
#import "QTPMenuCell.h"
#import "QTPRootViewController.h"
#import "QTPSettingsApp.h"
#import "QTPSpotlight.h"
#import "QTPTabBarController.h"
#import "QTPText.h"

static NSString *const kCellIdentifier = @"switch";
static NSString *const kIconCellIdentifier = @"icon";
static NSString *const kMenuCellIdentifier = @"menu";

typedef NS_ENUM(NSInteger, Section) {
	SectionIcon,
	SectionTheme,
	SectionPageButton,
	SectionPages, // see PageRow
	SectionSpotlight,
	SectionCount,
};

// The switches of SectionPages. The one below the search bar is only there while there is a search bar.
typedef NS_ENUM(NSInteger, PageRow) { PageRowLogo, PageRowSearchBar, PageRowSearchSettings, PageRowFootnote, PageRowTabLabels, PageRowMinimizeTabBar };

static PageRow PageRowAt(NSInteger row) {
	return !QTPShowsSearchBar() && row >= PageRowSearchSettings ? row + 1 : row;
}

// Only iPhones from iOS 26 on can shrink the tab bar.
static BOOL CanMinimizeTabBar(void) {
	if (@available(iOS 26, *)) return UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPhone;
	return NO;
}

static NSString *ThemeTitle(UIUserInterfaceStyle style) {
	switch (style) {
		case UIUserInterfaceStyleUnspecified: return QTPText(@"System");
		case UIUserInterfaceStyleLight: return QTPText(@"Light");
		case UIUserInterfaceStyleDark: return QTPText(@"Dark");
	}
	return nil;
}

static NSString *PageButtonTitle(QTPPageButton button) {
	switch (button) {
		case QTPPageButtonRespring: return @"Respring";
		case QTPPageButtonHome: return QTPText(@"Home");
		case QTPPageButtonNone: return QTPText(@"Hidden");
	}
	return nil;
}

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
	[self.tableView registerClass:QTPMenuCell.class forCellReuseIdentifier:kMenuCellIdentifier];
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
	if (section != SectionPages) return 1;
	return (QTPShowsSearchBar() ? 5 : 4) + CanMinimizeTabBar();
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
	if (section == SectionIcon || section == SectionTheme) return nil;
	if (section == SectionPageButton) {
		// Nothing else shows that the button can be held.
		if (QTPChosenPageButton() == QTPPageButtonNone) return nil;
		return QTPChosenPageButton() == QTPPageButtonHome ? QTPText(@"Touch and hold the button to respring.")
		                                                  : QTPText(@"Touch and hold the button to go Home.");
	}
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

- (UITableViewCell *)themeCellAtIndexPath:(NSIndexPath *)indexPath {
	QTPMenuCell *cell = [self.tableView dequeueReusableCellWithIdentifier:kMenuCellIdentifier forIndexPath:indexPath];
	__weak QTPAppearanceViewController *page = self;
	NSMutableArray<UIMenuElement *> *choices = [NSMutableArray array];
	for (NSNumber *style in @[@(UIUserInterfaceStyleUnspecified), @(UIUserInterfaceStyleLight), @(UIUserInterfaceStyleDark)]) {
		UIAction *choice = [UIAction actionWithTitle:ThemeTitle(style.integerValue) image:nil identifier:nil handler:^(UIAction *action) {
			[page chooseTheme:style.integerValue];
		}];
		choice.state = style.integerValue == QTPTheme() ? UIMenuElementStateOn : UIMenuElementStateOff;
		[choices addObject:choice];
	}
	[cell showTitle:QTPText(@"Theme")
	          value:ThemeTitle(QTPTheme())
	          image:[UIImage systemImageNamed:@"circle.lefthalf.filled"]
	           menu:[UIMenu menuWithTitle:@"" children:choices]];
	return cell;
}

- (void)chooseTheme:(UIUserInterfaceStyle)style {
	QTPSetTheme(style);
	self.view.window.overrideUserInterfaceStyle = style;
	[self.tableView reloadData];
}

- (UITableViewCell *)pageButtonCellAtIndexPath:(NSIndexPath *)indexPath {
	QTPMenuCell *cell = [self.tableView dequeueReusableCellWithIdentifier:kMenuCellIdentifier forIndexPath:indexPath];
	__weak QTPAppearanceViewController *page = self;
	NSMutableArray<UIMenuElement *> *choices = [NSMutableArray array];
	for (NSNumber *button in @[@(QTPPageButtonRespring), @(QTPPageButtonHome), @(QTPPageButtonNone)]) {
		UIAction *choice = [UIAction actionWithTitle:PageButtonTitle(button.integerValue) image:nil identifier:nil handler:^(UIAction *action) {
			[page choosePageButton:button.integerValue];
		}];
		choice.state = button.integerValue == QTPChosenPageButton() ? UIMenuElementStateOn : UIMenuElementStateOff;
		[choices addObject:choice];
	}
	[cell showTitle:QTPText(@"Top Right Button")
	          value:PageButtonTitle(QTPChosenPageButton())
	          image:[UIImage systemImageNamed:@"arrow.up.right.square"]
	           menu:[UIMenu menuWithTitle:@"" children:choices]];
	return cell;
}

- (void)choosePageButton:(QTPPageButton)button {
	QTPSetPageButton(button);
	// The Home tab may have a page of a tweak open.
	UINavigationController *home = self.tabBarController.viewControllers.firstObject;
	[(QTPRootViewController *)home.delegate updatePageButtons];
	[self.tableView reloadData];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	if (indexPath.section == SectionIcon) return [self iconCellAtIndexPath:indexPath];
	if (indexPath.section == SectionTheme) return [self themeCellAtIndexPath:indexPath];
	if (indexPath.section == SectionPageButton) return [self pageButtonCellAtIndexPath:indexPath];
	UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kCellIdentifier forIndexPath:indexPath];
	UIListContentConfiguration *content = [UIListContentConfiguration cellConfiguration];
	UISwitch *toggle = [[UISwitch alloc] init];
	NSString *symbol;
	SEL action;
	PageRow row = PageRowAt(indexPath.row);
	if (indexPath.section == SectionSpotlight) {
		content.text = QTPText(@"Show Tweaks in Spotlight");
		symbol = @"sparkle.magnifyingglass";
		toggle.on = QTPIsInSpotlight();
		toggle.enabled = !QTPShowsInSettings();
		action = @selector(inSpotlightChanged:);
	} else if (row == PageRowLogo) {
		content.text = QTPText(@"Show Logo");
		symbol = @"photo";
		toggle.on = QTPShowsLogo();
		action = @selector(showsLogoChanged:);
	} else if (row == PageRowSearchBar) {
		content.text = QTPText(@"Show Search Bar");
		symbol = @"magnifyingglass";
		toggle.on = QTPShowsSearchBar();
		action = @selector(showsSearchBarChanged:);
	} else if (row == PageRowSearchSettings) {
		content.text = QTPText(@"Search Tweak's Settings");
		symbol = @"text.magnifyingglass";
		toggle.on = QTPSearchesSettings();
		action = @selector(searchesSettingsChanged:);
	} else if (row == PageRowFootnote) {
		content.text = QTPText(@"Show Footnote");
		symbol = @"text.aligncenter";
		toggle.on = QTPShowsFootnote();
		action = @selector(showsFootnoteChanged:);
	} else if (row == PageRowTabLabels) {
		content.text = QTPText(@"Show Tab Bar Labels");
		symbol = @"dock.rectangle";
		toggle.on = QTPShowsTabLabels();
		action = @selector(showsTabLabelsChanged:);
	} else {
		content.text = QTPText(@"Minimize Tab Bar on Scroll");
		symbol = @"arrow.down.right.and.arrow.up.left";
		toggle.on = QTPMinimizesTabBar();
		action = @selector(minimizesTabBarChanged:);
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
	NSArray<NSIndexPath *> *below = @[[NSIndexPath indexPathForRow:PageRowSearchSettings inSection:SectionPages]];
	if (toggle.on) {
		[self.tableView insertRowsAtIndexPaths:below withRowAnimation:UITableViewRowAnimationFade];
	} else {
		[self.tableView deleteRowsAtIndexPaths:below withRowAnimation:UITableViewRowAnimationFade];
	}
}

- (void)searchesSettingsChanged:(UISwitch *)toggle {
	QTPSetSearchesSettings(toggle.on);
}

- (void)showsFootnoteChanged:(UISwitch *)toggle {
	QTPSetShowsFootnote(toggle.on);
}

- (void)showsTabLabelsChanged:(UISwitch *)toggle {
	QTPSetShowsTabLabels(toggle.on);
	[(QTPTabBarController *)self.tabBarController updateLabels];
}

- (void)minimizesTabBarChanged:(UISwitch *)toggle {
	QTPSetMinimizesTabBar(toggle.on);
	[(QTPTabBarController *)self.tabBarController updateMinimizing];
}

- (void)inSpotlightChanged:(UISwitch *)toggle {
	QTPSetInSpotlight(toggle.on);
	QTPIndexEntries([QTPEntry installedEntries]);
}

@end
