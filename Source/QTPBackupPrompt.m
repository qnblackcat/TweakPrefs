#import "QTPBackupPrompt.h"
#import "QTPBackup.h"
#import "QTPEntry.h"
#import "QTPExport.h"
#import "QTPFilza.h"
#import "QTPText.h"

void QTPShareBackup(QTPBackup *backup, UIViewController *presenter) {
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:QTPText(@"Share Backup?")
	                                                               message:QTPText(@"It has everything the tweaks saved, which can include private things such as words you typed or phone numbers.")
	                                                        preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Share") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
		QTPShareFiles(@[[NSURL fileURLWithPath:backup.path]], presenter);
	}]];
	[presenter presentViewController:alert animated:YES completion:nil];
}

void QTPBackUpEntries(NSArray<QTPEntry *> *entries, UIViewController *presenter, void (^ended)(BOOL)) {
	NSError *error = nil;
	QTPBackup *backup = [QTPBackup backUpEntries:entries error:&error];
	void (^end)(void) = ^{ if (ended) ended(backup != nil); };
	NSString *message = error.localizedDescription;
	if (backup) {
		NSString *what = backup.items.count == 1 ? backup.items.firstObject.title
		                                         : [NSString stringWithFormat:QTPText(@"%lu tweaks"), (unsigned long)backup.items.count];
		message = [NSString stringWithFormat:QTPText(@"%@\nSaved in %@"), what, QTPShortPath([QTPBackup directory])];
	}
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:backup ? QTPText(@"Backup Finished") : QTPText(@"Backup Failed")
	                                                               message:message
	                                                        preferredStyle:UIAlertControllerStyleAlert];
	if (backup) {
		[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Open Folder in Filza") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
			end();
			QTPOpenInFilza([QTPBackup directory], presenter);
		}]];
		// Without `ended`, which may close the page this is shown on.
		[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Share") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
			QTPShareBackup(backup, presenter);
		}]];
	}
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"OK") style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) { end(); }]];
	[presenter presentViewController:alert animated:YES completion:nil];
}
