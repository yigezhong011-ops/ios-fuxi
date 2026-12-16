p='package/BootProcessProbe.c'; s=open(p).read()
def r(a,b,n=1):
    global s
    assert s.count(a)==n,(a,s.count(a))
    s=s.replace(a,b)
r('''void fuxi_stall_diag_tick(unsigned sec);

void
fuxi_stall_diag_tick''','''/* claude 12-15: the screen has stood still for ~200 ms while an app opens: print the user stacks of the threads that could hold it up
 * (Safari and its WebKit processes, SpringBoard, backboardd; up to 8 threads each), read after the scan with no lock held. */
struct fuxi_stk_row { char name[18]; int pid; unsigned idx, slide; int32_t trap; uint64_t pc, lr, fp; };
struct fuxi_stk_ctx { unsigned n; struct fuxi_stk_row row[32]; };
void fuxi_tsim_stacks(unsigned app, struct fuxi_stk_ctx *ctx);

static int
tsim_stack_scan(proc_t p, void *arg)
{
	struct fuxi_stk_ctx *ctx = (struct fuxi_stk_ctx *)arg;
	const char *name = proc_best_name(p);
	if (strcmp(name, "MobileSafari") && strncmp(name, "com.apple.WebKit", 16) && strcmp(name, "SpringBoard") &&
	    strcmp(name, "backboardd")) return PROC_RETURNED;
	task_t task = proc_task(p);
	if (!task || !task_lock_try(task)) return PROC_RETURNED;
	unsigned idx = 0;
	thread_t thread;
	queue_iterate(&task->threads, thread, thread_t, task_threads) {
		if (idx >= 8 || ctx->n >= 32) break;
		struct fuxi_stk_row *o = &ctx->row[ctx->n];
		bool irq = ml_set_interrupts_enabled(false);
		arm_saved_state_t *upcb = thread->machine.upcb;
		const bool ok = upcb && is_saved_state64(upcb);
		if (ok) {
			o->pc = FUXI_STRIP_PC((uint64_t)get_saved_state_pc(upcb));
			o->lr = FUXI_STRIP_PC((uint64_t)get_saved_state_lr(upcb));
			o->fp = (uint64_t)get_saved_state_fp(upcb);
			o->trap = (int32_t)get_saved_state_reg(upcb, 16);
		}
		ml_set_interrupts_enabled(irq);
		/* workqueue threads parked in the kernel (368) wait for nothing in particular */
		if (ok && (o->trap != 368 || !idx)) {
			strlcpy(o->name, name, sizeof(o->name));
			o->pid = proc_pid(p); o->idx = idx; o->slide = task->task_shared_region_slide;
			++ctx->n;
		}
		++idx;
	}
	task_unlock(task);
	return PROC_RETURNED;
}

void
fuxi_tsim_stacks(unsigned app, struct fuxi_stk_ctx *ctx)
{
	memset(ctx, 0, sizeof(*ctx));
	proc_iterate(PROC_ALLPROCLIST | PROC_NOWAITTRANS, tsim_stack_scan, ctx, NULL, NULL);
	for (unsigned i = 0; i < ctx->n; ++i) {
		const struct fuxi_stk_row *o = &ctx->row[i];
		printf("[fuxi-stk] app %u %s[%d] t%u slide=0x%x trap %d pc %llx lr %llx\\n", app, o->name, o->pid, o->idx, o->slide, o->trap,
		    (unsigned long long)o->pc, (unsigned long long)o->lr);
		fuxi_print_user_stack(o->name, o->pid, o->fp);
	}
}

void fuxi_stall_diag_tick(unsigned sec);

void
fuxi_stall_diag_tick''')
assert 'get_saved_state_fp' in s
open(p,'w').write(s)
p='package/FuxiTouchProbe.cpp'; s=open(p).read()
r('void fuxi_tsim_busiest(struct fuxi_tsim_busy *out, int base, struct fuxi_tsim_prev *prev);\n','''void fuxi_tsim_busiest(struct fuxi_tsim_busy *out, int base, struct fuxi_tsim_prev *prev);
struct fuxi_stk_row { char name[18]; int pid; unsigned idx, slide; int32_t trap; uint64_t pc, lr, fp; };
struct fuxi_stk_ctx { unsigned n; fuxi_stk_row row[32]; };
void fuxi_tsim_stacks(unsigned app, struct fuxi_stk_ctx *ctx);
''')
r('fuxi_tsim_prev prev[1024]; };','fuxi_tsim_prev prev[1024]; fuxi_stk_ctx stk; };')
r('static bool gBusyBase;\n','static bool gBusyBase;\nstatic uint8_t gStillRun, gStkDumps;   // still samples in a row; stack dumps so far\nstatic uint8_t gStkApp;   // the tap number in progress\n')
r('    if (s.flips) gBusyBase = false;\n','''    if (s.flips || !t) gStillRun = 0; else if (gStillRun < 255) ++gStillRun;
    if (gStillRun == 8 && t < 900 && gStkDumps < 10) {++gStkDumps; fuxi_tsim_stacks(gStkApp, &gStore->stk);}
    if (s.flips) gBusyBase = false;
''')
r('gStallN = 0; stallSample(0, flips);','gStkApp = (uint8_t)k; gStallN = 0; stallSample(0, flips);')
open(p,'w').write(s)
