#import <Foundation/Foundation.h>

// Puts an installed package back into a .deb in QTPExportDirectory, from its files as they are on the
// device now. Needs root to read them all. Changes nothing about the package or in dpkg's database.
// Returns 0, QTPExportIncomplete, or 1 with the reason on stderr.
// `run` starts one of the jailbreak's tools and returns its exit code.
int QTPRepack(NSString *identifier, int (^run)(const char *path, char *const arguments[]));
