#import "QTPExport.h"
#import "QTPText.h"
#import "QTPFilza.h"
#import "QTPLog.h"
#import "QTPPackage.h"
#import "QTPTools.h"
#import <roothide.h>

void QTPShareFiles(NSArray<NSURL *> *files, UIViewController *presenter) {
	UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:files applicationActivities:nil];
	// Only used on iPad, which needs to know where it comes from.
	UIView *view = presenter.view;
	sheet.popoverPresentationController.sourceView = view;
	sheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(view.bounds), CGRectGetMidY(view.bounds), 1, 1);
	sheet.popoverPresentationController.permittedArrowDirections = 0;
	[presenter presentViewController:sheet animated:YES completion:nil];
}

static void ShowResult(NSArray<NSURL *> *files, NSArray<NSString *> *incomplete, NSArray<NSString *> *failed, UIViewController *presenter) {
	NSString *directory = jbroot(QTPExportDirectory);
	NSMutableArray<NSString *> *parts = [NSMutableArray array];
	if (files.count) {
		NSString *what = files.count == 1 ? files.firstObject.lastPathComponent
		                                  : [NSString stringWithFormat:QTPText(@"%lu packages"), (unsigned long)files.count];
		[parts addObject:[NSString stringWithFormat:QTPText(@"%@\nSaved in %@"), what, QTPShortPath(directory)]];
	}
	if (incomplete.count) {
		[parts addObject:[QTPText(@"Some files were no longer on the device and were left out of:\n")
			stringByAppendingString:[incomplete componentsJoinedByString:@"\n"]]];
	}
	if (failed.count) {
		[parts addObject:[QTPText(@"Not exported:\n") stringByAppendingString:[failed componentsJoinedByString:@"\n"]]];
	}
	if (incomplete.count || failed.count) [parts addObject:[QTPText(@"Details are in ") stringByAppendingString:QTPLogPath]];

	UIAlertController *alert = [UIAlertController alertControllerWithTitle:files.count ? QTPText(@"Export Finished") : QTPText(@"Export Failed")
	                                                               message:[parts componentsJoinedByString:@"\n\n"]
	                                                        preferredStyle:UIAlertControllerStyleAlert];
	if (files.count) {
		[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Open Folder in Filza") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
			QTPOpenInFilza(directory, presenter);
		}]];
		[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Share") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
			QTPShareFiles(files, presenter);
		}]];
	}
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"OK") style:UIAlertActionStyleCancel handler:nil]];
	[presenter presentViewController:alert animated:YES completion:nil];
}

void QTPExportPackages(NSArray<QTPPackage *> *packages, UIViewController *presenter) {
	if (!packages.count) return;
	UIAlertController *progress = [UIAlertController alertControllerWithTitle:QTPText(@"Exporting…")
	                                                                  message:packages.firstObject.name
	                                                           preferredStyle:UIAlertControllerStyleAlert];
	// Started once this is up, since it cannot be dismissed before.
	[presenter presentViewController:progress animated:YES completion:^{
		dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
			NSMutableArray<NSURL *> *files = [NSMutableArray array];
			NSMutableArray<NSString *> *incomplete = [NSMutableArray array], *failed = [NSMutableArray array];
			[packages enumerateObjectsUsingBlock:^(QTPPackage *package, NSUInteger i, BOOL *stop) {
				if (packages.count > 1) {
					dispatch_async(dispatch_get_main_queue(), ^{
						progress.message = [NSString stringWithFormat:QTPText(@"%lu of %lu\n%@"), (unsigned long)i + 1, (unsigned long)packages.count, package.name];
					});
				}
				int code = 0;
				NSString *error = QTPRunHelper(@[@"export", package.identifier], &code);
				if (error || (code != 0 && code != QTPExportIncomplete)) {
					[failed addObject:error ? [NSString stringWithFormat:@"%@: %@", package.name, error] : package.name];
					return;
				}
				if (code == QTPExportIncomplete) [incomplete addObject:package.name];
				[files addObject:[NSURL fileURLWithPath:[jbroot(QTPExportDirectory) stringByAppendingPathComponent:package.debName]]];
			}];
			QTPLog(@"[export] %lu done, %lu incomplete, %lu failed", (unsigned long)files.count, (unsigned long)incomplete.count, (unsigned long)failed.count);
			dispatch_async(dispatch_get_main_queue(), ^{
				[progress dismissViewControllerAnimated:YES completion:^{ ShowResult(files, incomplete, failed, presenter); }];
			});
		});
	}];
}
