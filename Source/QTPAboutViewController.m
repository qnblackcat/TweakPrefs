#import "QTPAboutViewController.h"
#import "QTPCommon.h"
#import "QTPFooterView.h"
#import "QTPHeaderView.h"
#import "QTPReport.h"
#import "QTPText.h"
#import "QTPTextViewController.h"

static NSString *const kCellIdentifier = @"row";
static NSString *const kSourceURL = @"https://github.com/qnblackcat/TweakPrefs";
static NSString *const kTwitterURL = @"https://x.com/t70438299";

@interface QTPAboutRow : NSObject
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *value;
@property (nonatomic, copy) NSString *symbol;
@property (nonatomic, copy) NSString *link;         // opened outside of the app
@property (nonatomic, copy) void (^action)(void);   // when there is no link
@property (nonatomic) BOOL opensPage;
@end

@implementation QTPAboutRow
@end

static QTPAboutRow *Row(NSString *symbol, NSString *title, NSString *value) {
	QTPAboutRow *row = [[QTPAboutRow alloc] init];
	row.symbol = symbol;
	row.title = title;
	row.value = value;
	return row;
}

// The file breaks its lines for a terminal. Only empty lines are kept, to fit any width.
static NSString *LicenseText(void) {
	NSString *file = [NSString stringWithContentsOfFile:[NSBundle.mainBundle pathForResource:@"LICENSE" ofType:nil]
	                                           encoding:NSUTF8StringEncoding error:nil];
	NSMutableArray<NSString *> *paragraphs = [NSMutableArray array];
	NSMutableArray<NSString *> *lines = [NSMutableArray array];
	for (NSString *line in [[file ?: @"" stringByAppendingString:@"\n\n"] componentsSeparatedByString:@"\n"]) {
		NSString *text = [line stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
		if (text.length) {
			[lines addObject:text];
		} else if (lines.count) {
			[paragraphs addObject:[lines componentsJoinedByString:@" "]];
			[lines removeAllObjects];
		}
	}
	return [paragraphs componentsJoinedByString:@"\n\n"];
}

@implementation QTPAboutViewController {
	NSArray<NSArray<QTPAboutRow *> *> *_sections;
}

- (instancetype)init {
	if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) {
		self.title = QTPText(@"About");
		_sections = [self makeSections];
	}
	return self;
}

- (NSArray<NSArray<QTPAboutRow *> *> *)makeSections {
	NSArray<NSString *> *symbols = @[@"slider.horizontal.3", @"gearshape", @"bolt", @"iphone"];
	NSMutableArray<QTPAboutRow *> *versions = [NSMutableArray array];
	[QTPVersions() enumerateObjectsUsingBlock:^(NSArray<NSString *> *item, NSUInteger i, BOOL *stop) {
		[versions addObject:Row(symbols[i], item[0], item[1])];
	}];

	__weak QTPAboutViewController *page = self;
	QTPAboutRow *source = Row(@"chevron.left.forwardslash.chevron.right", QTPText(@"Source Code"), @"GitHub");
	source.link = kSourceURL;
	QTPAboutRow *twitter = Row(@"at", @"Twitter", @"@t70438299");
	twitter.link = kTwitterURL;
	QTPAboutRow *report = Row(@"exclamationmark.bubble", QTPText(@"Report a Problem"), nil);
	report.action = ^{ QTPReportProblem(page); };

	QTPAboutRow *license = Row(@"doc.text", QTPText(@"License"), @"LGPL v3");
	license.opensPage = YES;
	license.action = ^{ [page showText:LicenseText() title:QTPText(@"License")]; };
	QTPAboutRow *credits = Row(@"heart", QTPText(@"Credits"), nil);
	credits.opensPage = YES;
	credits.action = ^{
		[page showText:QTPText(@"TweakPrefs is made possible by:\n\n"
		                        "PreferenceLoader\nDustin Howett, Dhinak G\n\n"
		                        "ElleKit\nEvelyn\n\n"
		                        "Theos\nThe Theos team and contributors\n\n"
		                        "roothide\nThe roothide developers")
		         title:QTPText(@"Credits")];
	};
	return @[versions, @[source, twitter, report], @[license, credits]];
}

- (void)showText:(NSString *)text title:(NSString *)title {
	QTPPushPage([[QTPTextViewController alloc] initWithTitle:title text:text], self);
}

- (void)viewDidLoad {
	[super viewDidLoad];
	self.navigationItem.backButtonDisplayMode = UINavigationItemBackButtonDisplayModeMinimal;
	QTPHeaderView *header = [[QTPHeaderView alloc] initWithText:@"TweakPrefs" searchBar:nil];
	[header setNote:@"Made by Qn_ with ❤️"];
	self.tableView.tableHeaderView = header;
	QTPFooterView *footer = [[QTPFooterView alloc] init];
	footer.text = @"© 2026 Qn (Đạt Nguyễn)";
	CGFloat width = self.view.bounds.size.width;
	footer.frame = CGRectMake(0, 0, width, [footer heightForWidth:width]);
	self.tableView.tableFooterView = footer;
	[self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:kCellIdentifier];
}

- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
	[(QTPHeaderView *)self.tableView.tableHeaderView listDidScroll:scrollView];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
	return _sections.count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return _sections[section].count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kCellIdentifier forIndexPath:indexPath];
	QTPAboutRow *row = _sections[indexPath.section][indexPath.row];
	UIListContentConfiguration *content = [UIListContentConfiguration valueCellConfiguration];
	content.text = row.title;
	content.secondaryText = row.value;
	QTPSetSymbol(content, row.symbol);
	cell.contentConfiguration = content;
	cell.selectionStyle = row.link || row.action ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
	cell.accessoryType = row.opensPage ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
	UIImageView *arrow = nil;
	if (row.link) {
		arrow = [[UIImageView alloc] initWithImage:
			[UIImage systemImageNamed:@"arrow.up.right" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightSemibold]]];
		arrow.tintColor = UIColor.tertiaryLabelColor;
	}
	cell.accessoryView = arrow;
	return cell;
}

- (NSIndexPath *)tableView:(UITableView *)tableView willSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	QTPAboutRow *row = _sections[indexPath.section][indexPath.row];
	return row.link || row.action ? indexPath : nil;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	[tableView deselectRowAtIndexPath:indexPath animated:YES];
	QTPAboutRow *row = _sections[indexPath.section][indexPath.row];
	if (row.link) {
		[UIApplication.sharedApplication openURL:[NSURL URLWithString:row.link] options:@{} completionHandler:nil];
	} else if (row.action) {
		row.action();
	}
}

@end
