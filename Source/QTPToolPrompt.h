#import <UIKit/UIKit.h>
#import "QTPTools.h"

NSString *QTPToolTitle(QTPTool tool);
NSString *QTPToolSymbol(QTPTool tool); // an SF Symbol

// Asks on `presenter` whether to run the tool, runs it on a yes, and shows what went wrong. Either
// block may be nil: `started` comes after the yes, `ended` once the tool is done.
void QTPAskToRunTool(QTPTool tool, UIViewController *presenter, void (^started)(void), void (^ended)(void));
