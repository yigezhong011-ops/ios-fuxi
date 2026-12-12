import struct, subprocess, sys, pathlib
img, out = sys.argv[1], pathlib.Path(sys.argv[2]); out.mkdir(parents=True, exist_ok=True)
d = open(img, 'rb').read()
sig = d.find(b"FUXIESP    FAT32")
if sig < 0: sig = d.find(b"FAT32   ")
off = sig - 0x47 if d[sig-0x47:sig-0x44] == b"\xeb\x58\x90" else sig - 0x52
assert d[off:off+3] == b"\xeb\x58\x90", hex(off)
n = struct.unpack_from("<I", d, off + 32)[0] * 512
fat = out / "fat.img"; fat.write_bytes(d[off:off+n])
print("fat", hex(off), n)
print(subprocess.run(["mdir", "-/", "-i", str(fat), "::/EFI/UniXNU"], capture_output=True, text=True).stdout[-3000:])
subprocess.run(["mcopy", "-n", "-o", "-i", str(fat), "::/EFI/UniXNU/unixnu.toml", str(out / "unixnu.toml")], check=True)
