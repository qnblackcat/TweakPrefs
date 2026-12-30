#import "QTPToolsViewController.h"
#import "QTPText.h"
#import "QTPHeaderView.h"
#import "QTPListOptions.h"
#import "QTPSystemLoad.h"
#import "QTPCommon.h"
#import "QTPDiversion.h"
#import "QTPToolPrompt.h"
#import "QTPHunt.h"
#import "QTPTweakManager.h"
#import "QTPTweaksViewController.h"
#import <sys/sysctl.h>

static NSString *const kToolCellIdentifier = @"tool";
static NSString *const kSwitchCellIdentifier = @"switch";
static NSString *const kLinkCellIdentifier = @"link";
static const NSTimeInterval kLoadInterval = 2;

// Since the kernel started, so a respring or a userspace reboot does not reset it. nil if unknown.
static NSString *Uptime(void) {
	struct timeval boot;
	size_t size = sizeof(boot);
	if (sysctlbyname("kern.boottime", &boot, &size, NULL, 0) != 0) return nil;
	NSDateComponentsFormatter *formatter = [[NSDateComponentsFormatter alloc] init];
	formatter.allowedUnits = NSCalendarUnitDay | NSCalendarUnitHour | NSCalendarUnitMinute;
	formatter.unitsStyle = NSDateComponentsFormatterUnitsStyleAbbreviated;
	formatter.maximumUnitCount = 2;
	return [formatter stringFromTimeInterval:MAX(0, NSDate.date.timeIntervalSince1970 - boot.tv_sec)];
}

// Like "⚡️ CPU: 12%  🧠 RAM: 2.9/5.5 GB (53%)".
static NSString *Load(void) {
	NSInteger cpu = QTPCPUPercent();
	NSString *text = cpu < 0 ? @"⚡️ CPU: –" : [NSString stringWithFormat:@"⚡️ CPU: %ld%%", (long)cpu];
	uint64_t used = QTPUsedMemory(), total = NSProcessInfo.processInfo.physicalMemory;
	if (!used) return text;
	double gigabyte = 1 << 30;
	return [text stringByAppendingFormat:@"  🧠 RAM: %.1f/%.1f GB (%d%%)", used / gigabyte, total / gigabyte, (int)(used * 100 / total)];
}

@implementation QTPToolsViewController {
	NSArray<NSArray<NSNumber *> *> *_sections;
	// The tool that is running, nil for none. One at a time.
	NSNumber *_running;
	NSTimer *_loadTimer; // while the page is on screen
}

- (instancetype)init {
	if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) {
		_sections = @[
			@[@(QTPToolRespring), @(QTPToolSafeMode), @(QTPToolUICache)],
			@[@(QTPToolUserspaceReboot), @(QTPToolReboot), @(QTPToolPowerOff)],
		];
	}
	return self;
}

- (void)viewDidLoad {
	[super viewDidLoad];
	self.tableView.tableHeaderView = [[QTPHeaderView alloc] initWithText:QTPText(@"Tools") searchBar:nil];
	[self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:kToolCellIdentifier];
	[self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:kSwitchCellIdentifier];
	[self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:kLinkCellIdentifier];
	self.navigationItem.backButtonTitle = QTPText(@"Tools");
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	[(QTPHeaderView *)self.tableView.tableHeaderView updateLogoInTable:self.tableView];
	[self updateFootnote];
}

- (void)viewDidAppear:(BOOL)animated {
	[super viewDidAppear:animated];
	[_loadTimer invalidate];
	_loadTimer = nil;
	if (!QTPShowsFootnote()) return;
	__weak QTPToolsViewController *page = self;
	_loadTimer = [NSTimer timerWithTimeInterval:kLoadInterval repeats:YES block:^(NSTimer *timer) {
		[page updateFootnote];
	}];
	[NSRunLoop.mainRunLoop addTimer:_loadTimer forMode:NSRunLoopCommonModes];
}

- (void)viewDidDisappear:(BOOL)animated {
	[super viewDidDisappear:animated];
	[_loadTimer invalidate];
	_loadTimer = nil;
}

- (void)updateFootnote {
	NSString *uptime = Uptime(), *load = Load();
	if (uptime) load = [NSString stringWithFormat:@"%@\n%@", [NSString stringWithFormat:QTPText(@"⏱️ Uptime: %@"), uptime], load];
	[self setFooterText:load];
}

- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
	[(QTPHeaderView *)self.tableView.tableHeaderView listDidScroll:scrollView];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
	return _sections.count + 1;
}

// The one above the tools, with the switch and the page for managing tweaks.
- (BOOL)isTweakSection:(NSInteger)section {
	return section == 0;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	if ([self isTweakSection:section]) return QTPCanManageTweaks() && QTPManagesTweaks() ? 2 : 1;
	return _sections[section - 1].count;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
	if (![self isTweakSection:section]) return nil;
	return QTPCanManageTweaks() ? QTPText(@"Lets you turn tweaks off without removing them.") : QTPText(@"This needs dpkg-divert, which is not installed.");
}

- (QTPTool)toolAtIndexPath:(NSIndexPath *)indexPath {
	return _sections[indexPath.section - 1][indexPath.row].integerValue;
}

- (BOOL)canRun:(QTPTool)tool {
	return !_running && QTPToolIsAvailable(tool);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	if ([self isTweakSection:indexPath.section]) return [self tweakCellAtIndexPath:indexPath];
	QTPTool tool = [self toolAtIndexPath:indexPath];
	BOOL enabled = [self canRun:tool];
	UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kToolCellIdentifier forIndexPath:indexPath];
	UIListContentConfiguration *content = [UIListContentConfiguration cellConfiguration];
	content.text = QTPToolTitle(tool);
	QTPSetSymbol(content, QTPToolSymbol(tool));
	if (!enabled) {
		content.textProperties.color = UIColor.tertiaryLabelColor;
		content.imageProperties.tintColor = UIColor.tertiaryLabelColor;
	}
	cell.contentConfiguration = content;
	cell.selectionStyle = enabled ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;

	cell.accessoryView = _running && _running.integerValue == tool ? QTPSpinner() : nil;
	return cell;
}

- (NSIndexPath *)tableView:(UITableView *)tableView willSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	if ([self isTweakSection:indexPath.section]) return indexPath.row == 1 ? indexPath : nil;
	return [self canRun:[self toolAtIndexPath:indexPath]] ? indexPath : nil;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	[tableView deselectRowAtIndexPath:indexPath animated:YES];
	if ([self isTweakSection:indexPath.section]) {
		QTPPushPage([[QTPTweaksViewController alloc] init], self);
		return;
	}
	[self askToRunTool:[self toolAtIndexPath:indexPath]];
}

#pragma mark - Managing tweaks

- (UITableViewCell *)tweakCellAtIndexPath:(NSIndexPath *)indexPath {
	BOOL link = indexPath.row == 1;
	UITableViewCell *cell = [self.tableView dequeueReusableCellWithIdentifier:link ? kLinkCellIdentifier : kSwitchCellIdentifier forIndexPath:indexPath];
	UIListContentConfiguration *content = [UIListContentConfiguration cellConfiguration];
	content.text = link ? QTPText(@"Installed Tweaks") : QTPText(@"Manage Tweaks");
	QTPSetSymbol(content, link ? @"power.circle" : @"puzzlepiece.extension");
	cell.contentConfiguration = content;
	if (link) {
		cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
		return cell;
	}
	UISwitch *toggle = [[UISwitch alloc] init];
	toggle.enabled = QTPCanManageTweaks();
	toggle.on = toggle.enabled && QTPManagesTweaks();
	[toggle addTarget:self action:@selector(managesTweaksChanged:) forControlEvents:UIControlEventValueChanged];
	cell.accessoryView = toggle;
	cell.selectionStyle = UITableViewCellSelectionStyleNone;
	return cell;
}

- (void)setManagesTweaks:(BOOL)manages {
	if (manages == QTPManagesTweaks()) return;
	QTPSetManagesTweaks(manages);
	NSArray<NSIndexPath *> *link = @[[NSIndexPath indexPathForRow:1 inSection:0]];
	if (manages) {
		[self.tableView insertRowsAtIndexPaths:link withRowAnimation:UITableViewRowAnimationFade];
	} else {
		[self.tableView deleteRowsAtIndexPaths:link withRowAnimation:UITableViewRowAnimationFade];
	}
}

- (void)managesTweaksChanged:(UISwitch *)toggle {
	NSSet<NSString *> *disabled = QTPDisabledLibraries();
	if (toggle.on || !disabled.count) {
		[self setManagesTweaks:toggle.on];
		return;
	}
	// With the page out of reach, nothing else would tell that these are off.
	NSMutableArray<NSString *> *names = [NSMutableArray array];
	for (NSString *library in disabled) {
		[names addObject:[library.lastPathComponent.stringByDeletingPathExtension stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet]];
	}
	[names sortUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:QTPText(@"Some Tweaks Are Still Off")
	                                                               message:[names componentsJoinedByString:@"\n"]
	                                                        preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Turn All On") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
		toggle.enabled = NO;
		QTPEnableAllTweaks(^(NSString *error) {
			toggle.enabled = YES;
			if (error) {
				[toggle setOn:YES animated:YES];
				QTPShowMessage(QTPText(@"Tweak Not Changed"), error, self);
				return;
			}
			[self setManagesTweaks:NO];
			QTPAskToRunTool(QTPToolRespring, self, nil, nil);
		});
	}]];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Keep Them Off") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
		// A search for a broken tweak would turn them on later.
		QTPHuntForget();
		[self setManagesTweaks:NO];
	}]];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Cancel") style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) {
		[toggle setOn:YES animated:YES];
	}]];
	[self presentViewController:alert animated:YES completion:nil];
}

#pragma mark -

- (void)askToRunTool:(QTPTool)tool {
	if (![self canRun:tool]) return;
	QTPAskToRunTool(tool, self, ^{
		self->_running = @(tool);
		[self.tableView reloadData];
	}, ^{
		self->_running = nil;
		[self.tableView reloadData];
	});
}

@end
