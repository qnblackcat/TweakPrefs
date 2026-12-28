#import "QTPProcess.h"
#import <errno.h>
#import <signal.h>
#import <sys/sysctl.h>

int QTPSignalProcesses(const char *name, int signal) {
	int query[] = {CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0};
	size_t size = 0;
	if (sysctl(query, 4, NULL, &size, NULL, 0) != 0) return -1;
	// Room for processes started in between.
	size += 32 * sizeof(struct kinfo_proc);
	struct kinfo_proc *processes = malloc(size);
	if (!processes) return -1;
	if (sysctl(query, 4, processes, &size, NULL, 0) != 0) {
		int error = errno;
		free(processes);
		errno = error;
		return -1;
	}

	int reached = 0, error = 0;
	for (size_t i = 0; i < size / sizeof(struct kinfo_proc); i++) {
		if (strcmp(processes[i].kp_proc.p_comm, name) != 0) continue;
		if (kill(processes[i].kp_proc.p_pid, signal) == 0) {
			reached++;
		} else {
			error = errno;
		}
	}
	free(processes);
	if (!error) return reached;
	errno = error;
	return -1;
}
