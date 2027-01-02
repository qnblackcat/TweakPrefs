#import "QTPAppIconViewController.h"
#import "QTPAppIcon.h"
#import "QTPCommon.h"
#import "QTPLog.h"
#import "QTPText.h"

static NSString *const kCellIdentifier = @"icon";

@implementation QTPAppIconViewController

- (instancetype)init {
	if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) {
		self.title = QTPText(@"App Icon");
	}
	return self;
}

- (void)viewDidLoad {
	[super viewDidLoad];
	[self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:kCellIdentifier];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
	return QTPAppIconGroups().count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return QTPAppIconGroups()[section].count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
	return QTPAppIconGroupTitle(section);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
	UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kCellIdentifier forIndexPath:indexPath];
	NSString *icon = QTPAppIconGroups()[indexPath.section][indexPath.row];
	UIListContentConfiguration *content = [UIListContentConfiguration cellConfiguration];
	content.text = QTPAppIconTitle(icon);
	content.image = QTPAppIconImage(icon);
	content.imageProperties.maximumSize = CGSizeMake(52, 52);
	content.imageProperties.cornerRadius = 12;
	content.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(10, 16, 10, 8);
	cell.contentConfiguration = content;
	BOOL current = [icon isEqualToString:QTPCurrentAppIcon()];
	cell.accessoryType = current ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
	return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
	[tableView deselectRowAtIndexPath:indexPath animated:YES];
	NSString *icon = QTPAppIconGroups()[indexPath.section][indexPath.row];
	if ([icon isEqualToString:QTPCurrentAppIcon()]) return;
	QTPSetAppIcon(icon, ^(NSError *error) {
		QTPLog(@"[icon] %@: %@", icon, error ?: @"done");
		if (error) QTPShowMessage(QTPText(@"Icon Not Changed"), error.localizedDescription, self);
		[self.tableView reloadData];
	});
}

@end
