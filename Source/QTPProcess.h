#import <Foundation/Foundation.h>

// Sends a signal to every process with this name. Returns how many got it, or -1 with errno set when
// the processes cannot be listed or one of them refused it. Only root reaches other users' processes.
int QTPSignalProcesses(const char *name, int signal);
