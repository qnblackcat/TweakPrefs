#import "QTPSystemLoad.h"
#import <mach/mach.h>

static host_t Host(void) {
	// Each call of mach_host_self() takes another reference.
	static host_t host;
	static dispatch_once_t once;
	dispatch_once(&once, ^{ host = mach_host_self(); });
	return host;
}

NSInteger QTPCPUPercent(void) {
	static host_cpu_load_info_data_t last;
	static BOOL hasLast;
	host_cpu_load_info_data_t now;
	mach_msg_type_number_t count = HOST_CPU_LOAD_INFO_COUNT;
	if (host_statistics(Host(), HOST_CPU_LOAD_INFO, (host_info_t)&now, &count) != KERN_SUCCESS) return -1;
	uint64_t total = 0, idle = 0;
	for (int state = 0; state < CPU_STATE_MAX; state++) {
		// Right also after a counter started over.
		natural_t ticks = now.cpu_ticks[state] - last.cpu_ticks[state];
		total += ticks;
		if (state == CPU_STATE_IDLE) idle = ticks;
	}
	BOOL known = hasLast && total;
	last = now;
	hasLast = YES;
	return known ? (NSInteger)((total - idle) * 100 / total) : -1;
}

uint64_t QTPUsedMemory(void) {
	vm_statistics64_data_t memory;
	mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
	if (host_statistics64(Host(), HOST_VM_INFO64, (host_info64_t)&memory, &count) != KERN_SUCCESS) return 0;
	uint64_t used = (uint64_t)memory.internal_page_count + memory.wire_count + memory.compressor_page_count;
	used -= MIN(used, memory.purgeable_count);
	return MIN(used * vm_kernel_page_size, NSProcessInfo.processInfo.physicalMemory);
}
