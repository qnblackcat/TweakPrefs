#import <Foundation/Foundation.h>

// Splits a list by the first letters of what is at `titlePath`, from A to Z and then # for anything else.
// The order within a letter stays the same. `letters` gets one per section.
NSArray<NSArray *> *QTPSplitByLetter(NSArray *items, NSString *titlePath, NSArray<NSString *> **letters);

// How a list of tweaks is laid out. Each of these lists has its own choice, by name unless changed.
typedef NS_ENUM(NSInteger, QTPList) { QTPListHome, QTPListInstalled };
typedef NS_ENUM(NSInteger, QTPViewMode) {
	QTPViewByName,
	QTPViewByLetter, // split by first letter
	QTPViewByDate,   // the last installed or updated first
};
QTPViewMode QTPViewModeOfList(QTPList list);
void QTPSetViewModeOfList(QTPList list, QTPViewMode mode);

// Whether a list split by letter has its letters down the right edge, to jump to one. Off unless turned on.
BOOL QTPShowsLetterIndex(QTPList list);
void QTPSetShowsLetterIndex(QTPList list, BOOL shows);

// Whether the three tabs have the app's logo at the top. On unless turned off. The About page always has it.
BOOL QTPShowsLogo(void);
void QTPSetShowsLogo(BOOL shows);

// Whether the buttons of the tab bar have their names below. On unless turned off.
BOOL QTPShowsTabLabels(void);
void QTPSetShowsTabLabels(BOOL shows);

// Whether the tab bar shrinks while a page is scrolled, on iOS 26 and later. Off unless turned on.
BOOL QTPMinimizesTabBar(void);
void QTPSetMinimizesTabBar(BOOL minimizes);

// The button at the top right of the pages of tweaks. Respring unless changed.
typedef NS_ENUM(NSInteger, QTPPageButton) {
	QTPPageButtonRespring,
	QTPPageButtonHome, // back to the list of the Home tab
	QTPPageButtonNone,
};
QTPPageButton QTPChosenPageButton(void);
void QTPSetPageButton(QTPPageButton button);

// A UIUserInterfaceStyle: light, dark, or unspecified to do as the system does, which is the default.
NSInteger QTPTheme(void);
void QTPSetTheme(NSInteger style);

// Whether the Home tab has a search bar. On unless turned off in the Advanced tab.
BOOL QTPShowsSearchBar(void);
void QTPSetShowsSearchBar(BOOL shows);

// Whether searching also finds the rows of the tweaks' settings. On unless turned off.
BOOL QTPSearchesSettings(void);
void QTPSetSearchesSettings(BOOL searches);

// Whether the Home and Tools tabs have their small text at the end. On unless turned off.
BOOL QTPShowsFootnote(void);
void QTPSetShowsFootnote(BOOL shows);

// Identifiers of the entries left out of the list of the Home tab. Searching and links still find them. An entry
// stays in here when its tweak is removed, so it is still hidden if the tweak comes back.
NSSet<NSString *> *QTPHiddenEntries(void);
void QTPSetEntryHidden(NSString *identifier, BOOL hidden);

// Identifiers of the entries kept at the top of the list. They stay in here like hidden ones.
NSSet<NSString *> *QTPPinnedEntries(void);
void QTPSetEntryPinned(NSString *identifier, BOOL pinned);
