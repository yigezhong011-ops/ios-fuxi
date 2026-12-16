from pathlib import Path
p=Path('package/GpuPowerProbe.cpp'); s=p.read_text()
a='''        fuxiPipeReport(pipe);
        if (&fuxi_vblank_irq_count) printf('''
assert s.count(a)==1
s=s.replace(a,'''        fuxiPipeReport(pipe);
        // fuxi 12-15: GopFramebuffer's own confirmed-frame intervals (phase1-obs=1, off by default), per 5 s: frames in motion by how
        // many refresh periods apart they latched; idle = no request for 50 ms (a still screen, or a stall that long).
        if (native_legacy_phase1_snapshot) {
            static uint64_t po[40];
            uint64_t o[40] = {};
            if (native_legacy_phase1_snapshot(o, 40)) {
                const uint64_t n = o[10] - po[10], us = o[11] - po[11];
                printf("[fuxi-frames] moving %llu frames, %llu fps | periods <=1 %llu 1.5 %llu 2 %llu 2.5 %llu 3 %llu 4 %llu >4 %llu | idle %llu | same content %llu\\n",
                       n, us ? n * 1000000 / us : 0, o[19] - po[19], o[20] - po[20], o[21] - po[21], o[22] - po[22], o[23] - po[23],
                       o[24] - po[24], o[25] - po[25], o[17] - po[17], o[38] - po[38]);
                for (int k = 0; k < 40; ++k) po[k] = o[k];
            }
        }
        if (&fuxi_vblank_irq_count) printf(''')
i=s.index('fuxi_vblank_irq_count'); ls=s.rfind('\n',0,i)+1; le=s.index('\n',i)
print('decl line:',s[ls:le])
s=s[:le+1]+'extern "C" __attribute__((weak)) bool native_legacy_phase1_snapshot(uint64_t *out, unsigned count);\n'+s[le+1:]
p.write_text(s)
