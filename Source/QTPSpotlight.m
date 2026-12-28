#import "QTPSpotlight.h"
#import "QTPText.h"
#import "QTPEntry.h"
#import "QTPLog.h"
#import "QTPSettingsApp.h"
#import <CoreSpotlight/CoreSpotlight.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <version.h>

static NSString *const kDomain = @"entries";
static NSString *const kSpotlightKey = @"ShowInSpotlight";

@interface CSSearchableIndex (QTPPrivate)
- (instancetype)initWithName:(NSString *)name protectionClass:(NSString *)protectionClass bundleIdentifier:(NSString *)bundleIdentifier;
@end

@interface CSSearchableItemAttributeSet (QTPPrivate)
@property (nonatomic, copy) NSString *thumbnailBundleID;
@end

@interface PSCoreSpotlightIndexer : NSObject
+ (instancetype)sharedInstance;
- (NSString *)searchableFirstPartyItemClassIdentifier;
@end

static void (^LogResult(NSString *what))(NSError *) {
	return ^(NSError *error) {
		QTPLog(@"[spotlight] %@: %@", what, error ? error.description : @"done");
	};
}

#pragma mark - This app's results

static CSSearchableItem *SearchableItem(QTPEntry *entry) {
	CSSearchableItemAttributeSet *attributes = [[CSSearchableItemAttributeSet alloc] initWithContentType:UTTypeItem];
	attributes.title = entry.title;
	attributes.displayName = entry.title;
	attributes.contentDescription = QTPText(@"Tweak settings");
	if (entry.icon) attributes.thumbnailData = UIImagePNGRepresentation(entry.icon);
	// Spotlight ranks by how recent a result is, and puts one without a date below everything else.
	attributes.lastUsedDate = NSDate.date;

	CSSearchableItem *item = [[CSSearchableItem alloc] initWithUniqueIdentifier:entry.identifier
	                                                           domainIdentifier:kDomain
	                                                               attributeSet:attributes];
	// The default is to drop an item after a month.
	item.expirationDate = NSDate.distantFuture;
	return item;
}

// An empty list only removes what was there.
static void ReplaceOwnResults(NSArray<QTPEntry *> *entries) {
	NSMutableArray<CSSearchableItem *> *items = [NSMutableArray array];
	for (QTPEntry *entry in entries) [items addObject:SearchableItem(entry)];

	// Emptied first, so that a removed tweak does not stay behind.
	CSSearchableIndex *index = [CSSearchableIndex defaultSearchableIndex];
	[index deleteSearchableItemsWithDomainIdentifiers:@[kDomain] completionHandler:^(NSError *error) {
		if (error || !items.count) {
			LogResult(@"clear own results")(error);
			if (!items.count) return;
		}
		NSString *what = [NSString stringWithFormat:@"index %lu entries", (unsigned long)items.count];
		[index indexSearchableItems:items completionHandler:LogResult(what)];
	}];
}

#pragma mark - The results of Settings

// PreferenceLoader (PLSearchIndex.m) adds its entries to the index Settings keeps for its own
// pages, and the results stay there when it is turned off. Settings may not run again for days, so
// they are taken out from here. Name and protection class are those PSCoreSpotlightIndexer uses.
static CSSearchableIndex *SettingsIndex(void) {
	if (![CSSearchableIndex instancesRespondToSelector:@selector(initWithName:protectionClass:bundleIdentifier:)]) {
		QTPLog(@"[spotlight] cannot reach the index of Settings");
		return nil;
	}
	static CSSearchableIndex *index;
	if (!index) {
		index = [[CSSearchableIndex alloc] initWithName:@"com.apple.Preferences.SearchableIndex"
		                                protectionClass:NSFileProtectionCompleteUntilFirstUserAuthentication
		                               bundleIdentifier:@"com.apple.Preferences"];
	}
	return index;
}

// What PSSearchableItem uses as the item's identifier.
static NSString *SettingsURL(NSString *root) {
	NSCharacterSet *allowed = NSCharacterSet.URLQueryAllowedCharacterSet;
	return [@"prefs:root=" stringByAppendingString:[root stringByAddingPercentEncodingWithAllowedCharacters:allowed]];
}

static void RemoveSettingsResults(NSArray<QTPEntry *> *entries) {
	NSMutableSet<NSString *> *identifiers = [NSMutableSet set];
	for (QTPEntry *entry in entries) {
		// The label from iOS 18 on, the identifier of the specifier before. An unknown one is ignored.
		for (id root in @[entry.title, entry.plistName, entry.properties[@"label"] ?: @"", entry.properties[@"id"] ?: @""]) {
			if ([root isKindOfClass:NSString.class] && [root length]) [identifiers addObject:SettingsURL(root)];
		}
	}
	if (!identifiers.count) return;
	[SettingsIndex() deleteSearchableItemsWithIdentifiers:identifiers.allObjects
	                                    completionHandler:LogResult(@"remove the results of Settings")];
}

// Fills the time until Settings is opened and PreferenceLoader writes the same items again.
static void RestoreSettingsResults(NSArray<QTPEntry *> *entries) {
	// Before iOS 18 the identifier is only known inside Settings.
	if (!IS_IOS_OR_NEWER(iOS_18_0)) return;
	Class indexer = NSClassFromString(@"PSCoreSpotlightIndexer");
	if (![indexer instancesRespondToSelector:@selector(searchableFirstPartyItemClassIdentifier)]) return;
	NSString *type = [[indexer sharedInstance] searchableFirstPartyItemClassIdentifier];
	if (!type) return;

	NSMutableArray<CSSearchableItem *> *items = [NSMutableArray array];
	for (QTPEntry *entry in entries) {
		// PreferenceLoader leaves out an entry without a label.
		NSString *label = entry.properties[@"label"];
		if (![label isKindOfClass:NSString.class] || !label.length) continue;
		NSString *url = SettingsURL(label);

		CSSearchableItemAttributeSet *attributes = [[CSSearchableItemAttributeSet alloc] initWithItemContentType:type];
		attributes.title = label;
		attributes.subject = label;
		attributes.keywords = @[label];
		attributes.theme = label;
		attributes.identifier = url;
		if ([attributes respondsToSelector:@selector(setThumbnailBundleID:)]) {
			attributes.thumbnailBundleID = @"com.apple.Preferences";
		}
		[items addObject:[[CSSearchableItem alloc] initWithUniqueIdentifier:url domainIdentifier:type attributeSet:attributes]];
	}
	if (!items.count) return;
	[SettingsIndex() indexSearchableItems:items completionHandler:LogResult(@"restore the results of Settings")];
}

#pragma mark -

BOOL QTPIsInSpotlight(void) {
	NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
	return ![defaults objectForKey:kSpotlightKey] || [defaults boolForKey:kSpotlightKey];
}

void QTPSetInSpotlight(BOOL inSpotlight) {
	[NSUserDefaults.standardUserDefaults setBool:inSpotlight forKey:kSpotlightKey];
}

void QTPIndexEntries(NSArray<QTPEntry *> *entries) {
	static NSArray<NSString *> *indexed;
	static BOOL inSettingsBefore, inSpotlightBefore;
	BOOL inSettings = QTPShowsInSettings();
	BOOL inSpotlight = QTPIsInSpotlight();
	NSMutableArray<NSString *> *signature = [NSMutableArray array];
	for (QTPEntry *entry in entries) {
		[signature addObject:[NSString stringWithFormat:@"%@\n%@", entry.identifier, entry.title]];
	}
	if (inSettings == inSettingsBefore && inSpotlight == inSpotlightBefore && [signature isEqualToArray:indexed]) return;
	BOOL turnedOn = indexed && inSettings && !inSettingsBefore;
	indexed = signature;
	inSettingsBefore = inSettings;
	inSpotlightBefore = inSpotlight;

	if (![CSSearchableIndex isIndexingAvailable]) {
		QTPLog(@"[spotlight] indexing is not available");
		return;
	}
	QTPLog(@"[spotlight] results open in %@", inSettings ? @"Settings" : inSpotlight ? @"TweakPrefs" : @"nothing, turned off");
	if (inSettings) {
		ReplaceOwnResults(@[]);
		if (turnedOn) RestoreSettingsResults(entries);
	} else {
		RemoveSettingsResults(entries);
		ReplaceOwnResults(inSpotlight ? entries : @[]);
	}
}

NSString *QTPEntryIdentifierForActivity(NSUserActivity *activity) {
	if (![activity.activityType isEqualToString:CSSearchableItemActionType]) return nil;
	return activity.userInfo[CSSearchableItemActivityIdentifier];
}
