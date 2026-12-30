#import "QTPHunt.h"
#import "QTPLog.h"
#import "QTPTweakManager.h"

static NSString *const kHuntKey = @"Hunt";
static NSString *const kTweaks = @"tweaks";
static NSString *const kSuspects = @"suspects";
static NSString *const kOff = @"off";

static NSDictionary *State(void) {
	return [NSUserDefaults.standardUserDefaults dictionaryForKey:kHuntKey];
}

// Saved before anything is changed, so that it can be undone whatever happens. The half that is turned
// off is the first one.
static void SaveRound(NSDictionary *tweaks, NSArray<NSString *> *suspects) {
	NSArray<NSString *> *off = [suspects subarrayWithRange:NSMakeRange(0, (suspects.count + 1) / 2)];
	[NSUserDefaults.standardUserDefaults setObject:@{kTweaks: tweaks, kSuspects: suspects, kOff: off} forKey:kHuntKey];
	QTPLog(@"[hunt] %lu suspects, turning off %@", (unsigned long)suspects.count, [off componentsJoinedByString:@" "]);
}

static void ApplyRound(void (^completion)(NSString *)) {
	NSDictionary *state = State();
	NSMutableSet<NSString *> *libraries = [NSMutableSet set];
	for (NSString *identifier in state[kOff]) [libraries addObjectsFromArray:state[kTweaks][identifier] ?: @[]];
	QTPSetTweaksEnabled(state[kTweaks], libraries, completion);
}

BOOL QTPHuntIsOn(void) {
	return State() != nil;
}

NSUInteger QTPHuntCountOfSuspects(void) {
	return [State()[kSuspects] count];
}

NSUInteger QTPHuntCountOfOff(void) {
	return [State()[kOff] count];
}

NSArray<NSString *> *QTPHuntSuspects(void) {
	return State()[kSuspects];
}

void QTPHuntStart(NSDictionary<NSString *, NSArray<NSString *> *> *tweaks, void (^completion)(NSString *)) {
	SaveRound(tweaks, [tweaks.allKeys sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)]);
	ApplyRound(completion);
}

void QTPHuntAnswer(BOOL stillBroken, void (^completion)(BOOL, NSString *, NSString *)) {
	NSDictionary *state = State();
	NSArray<NSString *> *suspects = state[kSuspects], *off = state[kOff];
	NSString *found = nil;
	if (stillBroken) {
		NSMutableArray<NSString *> *rest = [suspects mutableCopy];
		[rest removeObjectsInArray:off];
		suspects = rest;
	} else {
		suspects = off;
		if (off.count == 1) found = off.firstObject;
	}
	QTPLog(@"[hunt] %@", stillBroken ? @"still broken" : @"fixed");
	if (found || !suspects.count) {
		QTPLog(@"[hunt] over, found %@", found ?: @"nothing");
		QTPHuntStop(^(NSString *error) { completion(YES, found, error); });
		return;
	}
	SaveRound(state[kTweaks], suspects);
	ApplyRound(^(NSString *error) { completion(NO, nil, error); });
}

// Ends the search with these libraries off.
static void End(NSArray<NSString *> *off, void (^completion)(NSString *)) {
	NSDictionary *tweaks = State()[kTweaks];
	QTPSetTweaksEnabled(tweaks ?: @{}, [NSSet setWithArray:off ?: @[]], ^(NSString *error) {
		// Kept after a failure, to try again.
		if (!error) QTPHuntForget();
		completion(error);
	});
}

void QTPHuntPick(NSString *identifier, void (^completion)(NSString *)) {
	QTPLog(@"[hunt] picked %@", identifier);
	End(State()[kTweaks][identifier], completion);
}

void QTPHuntStop(void (^completion)(NSString *)) {
	End(nil, completion);
}

void QTPHuntForget(void) {
	[NSUserDefaults.standardUserDefaults removeObjectForKey:kHuntKey];
}
