import struct,sys,capstone
d=open(sys.argv[1],'rb').read(); md=capstone.Cs(capstone.CS_ARCH_ARM64,capstone.CS_MODE_ARM); md.skipdata=True
for r in sys.argv[2:]:
    a,n=r.split(':'); a=int(a,16); o=a-0x100000000; print('==',hex(a))
    for i in md.disasm(d[o:o+4*int(n)],a): print('%x %s %s %s'%(i.address,d[i.address-0x100000000:i.address-0x100000000+4].hex(),i.mnemonic,i.op_str))
