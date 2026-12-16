p='package/BootProcessProbe.c'; s=open(p).read()
a='''void fuxi_stall_diag_tick(unsigned sec);

void
fuxi_stall_diag_tick'''
assert s.count(a)==1
s=s.replace(a,'''/* claude 12-15: while the screen stands still, which other process uses the CPU? All threads' CPU time per process since the previous
 * call; the busiest one that is not SpringBoard, backboardd or the kernel, with its main thread's state. base=1 only stores the times. */
struct fuxi_tsim_busy { char name[18]; int pid; uint64_t delta, main_pc, main_lr; uint32_t main_state, running, slide; int32_t main_trap; int base; };
void fuxi_tsim_busiest(struct fuxi_tsim_busy *out, int base);
static struct { int pid; uint64_t cpu; } gTsimPrev[1024];

static int
tsim_busy_scan(proc_t p, void *arg)
{
	struct fuxi_tsim_busy *out = (struct fuxi_tsim_busy *)arg;
	const int pid = proc_pid(p);
	const char *name = proc_best_name(p);
	if (pid <= 0 || !strcmp(name, "SpringBoard") || !strcmp(name, "backboardd")) return PROC_RETURNED;
	task_t task = proc_task(p);
	if (!task || !task_lock_try(task)) return PROC_RETURNED;
	uint64_t total = 0, pc = 0, lr = 0;
	int64_t trap = 0;
	unsigned visited = 0, running = 0, mst = 0;
	const unsigned slide = task->task_shared_region_slide;
	thread_t thread;
	queue_iterate(&task->threads, thread, thread_t, task_threads) {
		if (visited >= 256) break;
		bool irq = ml_set_interrupts_enabled(false);
		const unsigned st = (unsigned)thread->state;
		total += recount_thread_time_mach(thread);
		if (!visited) {
			mst = st;
			arm_saved_state_t *upcb = thread->machine.upcb;
			if (upcb && is_saved_state64(upcb)) {
				pc = FUXI_STRIP_PC((uint64_t)get_saved_state_pc(upcb));
				lr = FUXI_STRIP_PC((uint64_t)get_saved_state_lr(upcb));
				trap = (int64_t)get_saved_state_reg(upcb, 16);
			}
		}
		ml_set_interrupts_enabled(irq);
		if (st & TH_RUN) ++running;
		++visited;
	}
	task_unlock(task);
	const unsigned k = (unsigned)pid & 1023;
	const uint64_t delta = (!out->base && gTsimPrev[k].pid == pid && total > gTsimPrev[k].cpu) ? total - gTsimPrev[k].cpu : 0;
	gTsimPrev[k].pid = pid;
	gTsimPrev[k].cpu = total;
	if (delta > out->delta) {
		strlcpy(out->name, name, sizeof(out->name));
		out->pid = pid; out->delta = delta; out->main_pc = pc; out->main_lr = lr; out->main_trap = (int32_t)trap;
		out->main_state = mst; out->running = running; out->slide = slide;
	}
	return PROC_RETURNED;
}

void
fuxi_tsim_busiest(struct fuxi_tsim_busy *out, int base)
{
	memset(out, 0, sizeof(*out));
	out->base = base;
	proc_iterate(PROC_ALLPROCLIST | PROC_NOWAITTRANS, tsim_busy_scan, out, NULL, NULL);
}

'''+a)
open(p,'w').write(s)
p='package/FuxiTouchProbe.cpp'; s=open(p).read()
def r(a,b):
    global s
    assert s.count(a)==1,a
    s=s.replace(a,b)
r('void fuxi_tsim_probe(struct fuxi_tsim_proc out[2]);\n','''void fuxi_tsim_probe(struct fuxi_tsim_proc out[2]);
struct fuxi_tsim_busy { char name[18]; int pid; uint64_t delta, main_pc, main_lr; uint32_t main_state, running, slide; int32_t main_trap; int base; };
void fuxi_tsim_busiest(struct fuxi_tsim_busy *out, int base);
''')
r('static StallSample gStall[kStallSamples];\n','''static StallSample gStall[kStallSamples];
struct BusySample { char name[18]; int pid; uint16_t ms10; uint8_t st, run; int16_t trap; uint32_t slide; uint64_t pc; };
static BusySample gBusy[kStallSamples];   // same index as gStall; filled only while no flip arrives
static bool gBusyBase;
''')
r('    if (gStallN < kStallSamples) gStall[gStallN++] = s;\n}','''    if (gStallN >= kStallSamples) return;
    BusySample &b = gBusy[gStallN];
    b = {};
    if (s.flips) gBusyBase = false;
    else {   // still screen: the first such sample only stores the times, the next ones name the busiest process since then
        fuxi_tsim_busy q;
        fuxi_tsim_busiest(&q, gBusyBase ? 0 : 1);
        gBusyBase = true;
        if (q.pid) {
            uint64_t ns = 0;
            absolutetime_to_nanoseconds(q.delta, &ns);
            strlcpy(b.name, q.name, sizeof b.name);
            b.pid = q.pid; b.ms10 = (uint16_t)(ns / 100000ull > 65535 ? 65535 : ns / 100000ull);
            b.st = (uint8_t)q.main_state; b.run = (uint8_t)q.running; b.trap = (int16_t)q.main_trap; b.slide = q.slide; b.pc = q.main_pc;
        }
    }
    gStall[gStallN++] = s;
}''')
r('''    printf("%s\\n", line);
    char pcLine[1200];''','''    printf("%s\\n", line);
    at = snprintf(line, sizeof line, "[fuxi-tsim-busy] app %u pause %u ms at %u ms:", k, gap, gapAt);
    for (unsigned i = 0; i < gStallN && at < (int)sizeof line - 90; ++i) {
        const StallSample &s = gStall[i];
        const BusySample &b = gBusy[i];
        if (!b.pid || s.t < gapAt || s.t > gapAt + gap + kStallStepMs) continue;
        at += snprintf(line + at, sizeof line - (size_t)at, " %u|%s[%d] %u.%u ms (%u) %c%d %llx", s.t, b.name, b.pid, b.ms10 / 10, b.ms10 % 10,
                       b.run, (b.st & 4) ? 'R' : 'W', b.trap, (unsigned long long)(b.pc - b.slide));
    }
    printf("%s\\n", line);
    char pcLine[1200];''')
open(p,'w').write(s)
