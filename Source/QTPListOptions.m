#import "QTPListOptions.h"

static NSString *const kDateKey = @"SortByDate";
static NSString *const kGroupKey = @"GroupByLetter";
static NSString *const kIndexKey = @"ShowLetterIndex";
static NSString *const kFootnoteKey = @"ShowFootnote";
static NSString *const kLogoKey = @"ShowLogo";
static NSString *const kSearchBarKey = @"ShowSearchBar";
static NSString *const kSearchSettingsKey = @"SearchSettings";
static NSString *const kTabLabelsKey = @"ShowTabLabels";
static NSString *const kMinimizeTabBarKey = @"MinimizeTabBar";
static NSString *const kPageButtonKey = @"PageButton";
static NSString *const kThemeKey = @"Theme";
static NSString *const kHiddenKey = @"HiddenEntries";
static NSString *const kPinnedKey = @"PinnedEntries";

// A to Z without accents, or # for anything else.
static NSString *SectionLetter(NSString *title) {
	NSString *plain = [title stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
	plain = [plain stringByFoldingWithOptions:NSDiacriticInsensitiveSearch | NSWidthInsensitiveSearch locale:nil].uppercaseString;
	if (!plain.length) return @"#";
	unichar first = [plain characterAtIndex:0];
	// A letter of its own to Unicode, not a D with an accent.
	if (first == 0x0110) first = 'D';
	return first >= 'A' && first <= 'Z' ? [NSString stringWithCharacters:&first length:1] : @"#";
}

NSArray<NSArray *> *QTPSplitByLetter(NSArray *items, NSString *titlePath, NSArray<NSString *> **letters) {
	NSMutableDictionary<NSString *, NSMutableArray *> *groups = [NSMutableDictionary dictionary];
	for (id item in items) {
		NSString *letter = SectionLetter([item valueForKeyPath:titlePath]);
		if (!groups[letter]) groups[letter] = [NSMutableArray array];
		[groups[letter] addObject:item];
	}
	NSMutableArray<NSString *> *sorted = [[groups.allKeys sortedArrayUsingSelector:@selector(compare:)] mutableCopy];
	if (groups[@"#"]) {
		// It sorts before the letters.
		[sorted removeObject:@"#"];
		[sorted addObject:@"#"];
	}
	*letters = sorted;
	return [groups objectsForKeys:sorted notFoundMarker:[NSMutableArray array]];
}

static NSString *Key(NSString *key, QTPList list) {
	return list == QTPListHome ? key : [@"Tweaks" stringByAppendingString:key];
}

QTPViewMode QTPViewModeOfList(QTPList list) {
	NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
	if ([defaults boolForKey:Key(kDateKey, list)]) return QTPViewByDate;
	return [defaults boolForKey:Key(kGroupKey, list)] ? QTPViewByLetter : QTPViewByName;
}

void QTPSetViewModeOfList(QTPList list, QTPViewMode mode) {
	[NSUserDefaults.standardUserDefaults setBool:mode == QTPViewByDate forKey:Key(kDateKey, list)];
	[NSUserDefaults.standardUserDefaults setBool:mode == QTPViewByLetter forKey:Key(kGroupKey, list)];
}

BOOL QTPShowsLetterIndex(QTPList list) {
	return [NSUserDefaults.standardUserDefaults boolForKey:Key(kIndexKey, list)];
}

void QTPSetShowsLetterIndex(QTPList list, BOOL shows) {
	[NSUserDefaults.standardUserDefaults setBool:shows forKey:Key(kIndexKey, list)];
}

BOOL QTPShowsLogo(void) {
	NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
	return ![defaults objectForKey:kLogoKey] || [defaults boolForKey:kLogoKey];
}

void QTPSetShowsLogo(BOOL shows) {
	[NSUserDefaults.standardUserDefaults setBool:shows forKey:kLogoKey];
}

BOOL QTPShowsTabLabels(void) {
	NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
	return ![defaults objectForKey:kTabLabelsKey] || [defaults boolForKey:kTabLabelsKey];
}

void QTPSetShowsTabLabels(BOOL shows) {
	[NSUserDefaults.standardUserDefaults setBool:shows forKey:kTabLabelsKey];
}

BOOL QTPMinimizesTabBar(void) {
	return [NSUserDefaults.standardUserDefaults boolForKey:kMinimizeTabBarKey];
}

void QTPSetMinimizesTabBar(BOOL minimizes) {
	[NSUserDefaults.standardUserDefaults setBool:minimizes forKey:kMinimizeTabBarKey];
}

QTPPageButton QTPChosenPageButton(void) {
	return [NSUserDefaults.standardUserDefaults integerForKey:kPageButtonKey];
}

void QTPSetPageButton(QTPPageButton button) {
	[NSUserDefaults.standardUserDefaults setInteger:button forKey:kPageButtonKey];
}

NSInteger QTPTheme(void) {
	return [NSUserDefaults.standardUserDefaults integerForKey:kThemeKey];
}

void QTPSetTheme(NSInteger style) {
	[NSUserDefaults.standardUserDefaults setInteger:style forKey:kThemeKey];
}

BOOL QTPShowsFootnote(void) {
	NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
	return ![defaults objectForKey:kFootnoteKey] || [defaults boolForKey:kFootnoteKey];
}

void QTPSetShowsFootnote(BOOL shows) {
	[NSUserDefaults.standardUserDefaults setBool:shows forKey:kFootnoteKey];
}

BOOL QTPShowsSearchBar(void) {
	NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
	return ![defaults objectForKey:kSearchBarKey] || [defaults boolForKey:kSearchBarKey];
}

void QTPSetShowsSearchBar(BOOL shows) {
	[NSUserDefaults.standardUserDefaults setBool:shows forKey:kSearchBarKey];
}

BOOL QTPSearchesSettings(void) {
	NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
	return ![defaults objectForKey:kSearchSettingsKey] || [defaults boolForKey:kSearchSettingsKey];
}

void QTPSetSearchesSettings(BOOL searches) {
	[NSUserDefaults.standardUserDefaults setBool:searches forKey:kSearchSettingsKey];
}

static NSSet<NSString *> *Entries(NSString *key) {
	return [NSSet setWithArray:[NSUserDefaults.standardUserDefaults stringArrayForKey:key] ?: @[]];
}

static void SetEntry(NSString *key, NSString *identifier, BOOL included) {
	NSMutableSet<NSString *> *entries = [Entries(key) mutableCopy];
	if (included) {
		[entries addObject:identifier];
	} else {
		[entries removeObject:identifier];
	}
	[NSUserDefaults.standardUserDefaults setObject:entries.allObjects forKey:key];
}

NSSet<NSString *> *QTPHiddenEntries(void) {
	return Entries(kHiddenKey);
}

void QTPSetEntryHidden(NSString *identifier, BOOL hidden) {
	SetEntry(kHiddenKey, identifier, hidden);
}

NSSet<NSString *> *QTPPinnedEntries(void) {
	return Entries(kPinnedKey);
}

void QTPSetEntryPinned(NSString *identifier, BOOL pinned) {
	SetEntry(kPinnedKey, identifier, pinned);
}
