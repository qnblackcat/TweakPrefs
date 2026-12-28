#import <Foundation/Foundation.h>

// How busy all cores together were since the last call, 0 to 100. Negative the first time, when there is
// nothing to compare with, and when unknown.
NSInteger QTPCPUPercent(void);

// The bytes of memory in use, without files that are only cached. 0 when unknown.
uint64_t QTPUsedMemory(void);
