import struct,sys,capstone
f='/root/fuxi/ios17/dsc/'+sys.argv[1]; base=int(sys.argv[2],16); h=open(f,'rb'); md=capstone.Cs(capstone.CS_ARCH_ARM64,capstone.CS_MODE_ARM); md.skipdata=True
for r in sys.argv[3:]:
    a,n=r.split(':'); a=int(a,16); h.seek(a-base); print('==',hex(a))
    for i in md.disasm(h.read(4*int(n)),a): print('%x %s %s'%(i.address,i.mnemonic,i.op_str))
