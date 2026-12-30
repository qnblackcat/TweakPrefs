#import "QTPSettingsSearch.h"
#import "QTPEntry.h"
#import "QTPLog.h"
#import <Preferences/Preferences.h>

static const NSTimeInterval kPushTime = 0.5;

static NSString *StringValue(id value) {
	return [value isKindOfClass:NSString.class] && [value length] ? value : nil;
}

// Preferences looks for the translations of a page in the table named after its plist.
static NSString *Localized(NSBundle *bundle, NSString *string, NSString *table) {
	if (!bundle || !string) return string;
	NSString *result = [bundle localizedStringForKey:string value:string table:table];
	if ([result isEqualToString:string]) result = [bundle localizedStringForKey:string value:string table:nil];
	return result;
}

// Letters and digits only, in lower case, to compare names written in different ways.
static NSString *Plain(NSString *string) {
	NSCharacterSet *others = NSCharacterSet.alphanumericCharacterSet.invertedSet;
	return [[string componentsSeparatedByCharactersInSet:others] componentsJoinedByString:@""].lowercaseString;
}

@implementation QTPSetting

- (instancetype)initWithEntry:(QTPEntry *)entry title:(NSString *)title page:(NSString *)page
                    pageTitle:(NSString *)pageTitle key:(NSString *)key {
	if ((self = [super init])) {
		_entry = entry;
		_title = [title copy];
		_page = [page copy];
		_pageTitle = [pageTitle copy];
		_key = [key copy];
	}
	return self;
}

// `first` is whether this plist is the page that opens when the tweak is tapped.
+ (void)addSettingsOfEntry:(QTPEntry *)entry plist:(NSString *)path first:(BOOL)first
                    bundle:(NSBundle *)bundle to:(NSMutableArray<QTPSetting *> *)settings {
	NSDictionary *plist = [NSDictionary dictionaryWithContentsOfFile:path];
	// The second name is for pages that read the plist with code of their own.
	NSArray *items = plist[@"items"] ?: plist[@"specifiers"];
	if (![items isKindOfClass:NSArray.class]) return;
	NSString *name = path.lastPathComponent.stringByDeletingPathExtension;
	NSString *pageTitle = Localized(bundle, StringValue(plist[@"title"]), name);
	for (NSDictionary *item in items) {
		if (![item isKindOfClass:NSDictionary.class]) continue;
		if ([StringValue(item[@"cell"]) isEqualToString:@"PSGroupCell"]) continue;
		NSString *label = StringValue(item[@"label"]);
		if (!label) continue;
		[settings addObject:[[QTPSetting alloc] initWithEntry:entry
		                                                title:Localized(bundle, label, name)
		                                                 page:first ? nil : name
		                                            pageTitle:first ? nil : pageTitle
		                                                  key:StringValue(item[@"key"])]];
	}
}

+ (NSArray<QTPSetting *> *)settingsOfEntries:(NSArray<QTPEntry *> *)entries {
	NSMutableArray<QTPSetting *> *settings = [NSMutableArray array];
	for (QTPEntry *entry in entries) {
		if (!entry.bundleName) {
			// The page is described by the entry's own plist.
			NSString *path = [entry.sourceDirectory stringByAppendingPathComponent:
			                  [entry.plistName stringByAppendingPathExtension:@"plist"]];
			[self addSettingsOfEntry:entry plist:path first:YES bundle:[NSBundle bundleWithPath:entry.sourceDirectory] to:settings];
			continue;
		}
		if (!entry.bundlePath) continue;
		NSBundle *bundle = [NSBundle bundleWithPath:entry.bundlePath];
		NSArray<NSString *> *files = [NSFileManager.defaultManager contentsOfDirectoryAtPath:entry.bundlePath error:nil];
		for (NSString *file in [files sortedArrayUsingSelector:@selector(compare:)]) {
			if (![file.pathExtension isEqualToString:@"plist"] || [file isEqualToString:@"Info.plist"]) continue;
			BOOL first = [file caseInsensitiveCompare:@"Root.plist"] == NSOrderedSame
			          || [file.stringByDeletingPathExtension caseInsensitiveCompare:entry.plistName] == NSOrderedSame;
			[self addSettingsOfEntry:entry plist:[entry.bundlePath stringByAppendingPathComponent:file]
			                   first:first bundle:bundle to:settings];
		}
	}
	return settings;
}

#pragma mark - Showing the row

- (PSSpecifier *)rowInList:(PSListController *)list {
	for (PSSpecifier *specifier in list.specifiers) {
		if (self.key && [[specifier propertyForKey:@"key"] isEqual:self.key]) return specifier;
	}
	for (PSSpecifier *specifier in list.specifiers) {
		if (specifier.cellType != PSGroupCell && [specifier.name isEqualToString:self.title]) return specifier;
	}
	return nil;
}

// The row that leads to the page the setting is on. Nothing says which one does, so it is told by its
// name, by what it is given, or by the name of its class. Some tweaks use list cells for their pages.
- (PSSpecifier *)linkInList:(PSListController *)list {
	NSString *page = Plain(self.page), *title = self.pageTitle ? Plain(self.pageTitle) : nil;
	NSMutableArray<PSSpecifier *> *byClass = [NSMutableArray array];
	for (PSSpecifier *specifier in list.specifiers) {
		if (specifier.cellType != PSLinkCell && specifier.cellType != PSLinkListCell) continue;
		NSString *name = Plain(specifier.name ?: @"");
		if ([name isEqualToString:page] || [name isEqualToString:title]) return specifier;
		for (id value in specifier.properties.allValues) {
			if ([value isKindOfClass:NSString.class] && [Plain(value) isEqualToString:page]) return specifier;
		}
		Class detail = specifier.detailControllerClass;
		if (detail && page.length > 3 && [Plain(NSStringFromClass(detail)) containsString:page]) [byClass addObject:specifier];
	}
	// A class that several rows use does not tell which of them it is.
	return byClass.count == 1 ? byClass.firstObject : nil;
}

static void Flash(UITableView *table, NSIndexPath *indexPath) {
	[table scrollToRowAtIndexPath:indexPath atScrollPosition:UITableViewScrollPositionMiddle animated:YES];
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		UITableViewCell *cell = [table cellForRowAtIndexPath:indexPath];
		UIView *flash = [[UIView alloc] initWithFrame:cell.bounds];
		flash.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
		flash.backgroundColor = [cell.tintColor colorWithAlphaComponent:0.3];
		flash.userInteractionEnabled = NO;
		[cell addSubview:flash];
		[UIView animateWithDuration:0.6 delay:0.9 options:0 animations:^{ flash.alpha = 0; }
		                 completion:^(BOOL finished) { [flash removeFromSuperview]; }];
	});
}

- (void)revealInPage:(UIViewController *)page further:(BOOL)further {
	if (![page isKindOfClass:PSListController.class]) return;
	PSListController *list = (PSListController *)page;
	// A page of a tweak can do anything, so whatever goes wrong here leaves it as it is.
	@try {
		// The other page first, since this one can have a row with the same key or name.
		PSSpecifier *row = further && self.page ? [self linkInList:list] : nil;
		BOOL isLink = row != nil;
		if (!row) row = [self rowInList:list];
		NSIndexPath *indexPath = row ? [list indexPathForSpecifier:row] : nil;
		UITableView *table = indexPath ? list.table : nil;
		if (!table) {
			QTPLog(@"[search] %@: no row for %@", self.entry.title, self.title);
			return;
		}
		if (!isLink) {
			Flash(table, indexPath);
			return;
		}
		UINavigationController *navigation = page.navigationController;
		[table selectRowAtIndexPath:indexPath animated:NO scrollPosition:UITableViewScrollPositionNone];
		[table.delegate tableView:table didSelectRowAtIndexPath:indexPath];
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kPushTime * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
			if (navigation.topViewController != page) [self revealInPage:navigation.topViewController further:NO];
		});
	} @catch (NSException *exception) {
		QTPLog(@"[search] %@ threw %@: %@", self.entry.title, exception.name, exception.reason);
	}
}

- (void)revealInPage:(UIViewController *)page {
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kPushTime * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		// Left already.
		if (page.navigationController.topViewController == page) [self revealInPage:page further:YES];
	});
}

@end
