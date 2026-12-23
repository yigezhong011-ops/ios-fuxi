#!/usr/bin/env python3
# 在已打好 v3 的 sched_prim.c 上加“位 8 = 画面线程优先空闲大核”。用法: fastcpu-v4.py sched_prim.c
import sys
p = sys.argv[1]; s = open(p, encoding='utf-8').read()
def rep(a, b):
    global s
    if s.count(a) != 1: sys.exit(f'锚点 {s.count(a)} 次: {a[:70]!r}')
    s = s.replace(a, b)
rep(''' * 4 (use 6) = it does so even while an A510 core is idle, as sched_edge_ui_bucket_stays_on_p does.
 */
static uint32_t fuxi_fast_cpu_first = 0;
#define FUXI_FAST_CPUS 0xF8ULL
''', ''' * 4 (use 6) = it does so even while an A510 core is idle, as sched_edge_ui_bucket_stays_on_p does.
 * 8 (use 14) = the compositor's thread and its peers (priority 54 to MAXPRI_USER) take the idle X3 core,
 * CPU 7, before any other and leave an idle core for it.
 */
static uint32_t fuxi_fast_cpu_first = 0;
#define FUXI_FAST_CPUS 0xF8ULL
#define FUXI_PRIME_CPU 0x80ULL
#define FUXI_PRIME_PRI 54

static inline bool
fuxi_wants_prime(thread_t thread, cpumap_t idle_map)
{
	return (fuxi_fast_cpu_first & 8) && (idle_map & FUXI_PRIME_CPU) != 0 &&
	       thread->sched_pri >= FUXI_PRIME_PRI && thread->sched_pri <= MAXPRI_USER;
}
''')
rep('''					if (!fuxi_leave_slow &&
''', '''					fuxi_leave_slow = fuxi_leave_slow || (processor->cpu_id != 7 && fuxi_wants_prime(thread, idle_primary_map));
					if (!fuxi_leave_slow &&
''')
rep('''		const bool fuxi_ui = (fuxi_fast_cpu_first & 2) && thread->sched_pri >= BASEPRI_USER_INITIATED;
''', '''		if (fuxi_wants_prime(thread, idle_primary_map)) {
			return processor_array[7];
		}
		const bool fuxi_ui = (fuxi_fast_cpu_first & 2) && thread->sched_pri >= BASEPRI_USER_INITIATED;
''')
open(p, 'w', encoding='utf-8', newline='\n').write(s); print('v4 改动已写入')
