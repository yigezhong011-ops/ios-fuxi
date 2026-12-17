"""img-args.py IMG...: print "ARGS <boot-args>" of the boot.conf inside a UniXNU boot image. USED BY i17-test.ps1's safety check - do not
overwrite or change the output format. Every args = "..." line of the payload is printed as one ARGS line; more than one distinct line is an error.
(Rewritten 12-17 after Claude overwrote the original.)"""
import importlib.util,sys,re
s=importlib.util.spec_from_file_location("repack_fv","/mnt/d/Codex/repack-fv.py"); rf=importlib.util.module_from_spec(s); sys.modules["repack_fv"]=rf; s.loader.exec_module(rf)
for f in sys.argv[1:]:
    raw=rf.read_file(f,"b"); d=rf.locate_payload(raw,rf.parse_boot(raw,"b")).payload
    L={m.group(1).decode().strip() for m in re.finditer(rb'\bargs\s*=\s*"([ -!#-~]{200,1100})"',d) if b'fuxi-' in m.group(1)}
    if len(L)!=1: print('ERROR',len(L),'different args lines in',f); continue
    print('ARGS',L.pop())
