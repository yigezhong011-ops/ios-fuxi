import struct, subprocess, sys, pathlib
img, out = sys.argv[1], pathlib.Path(sys.argv[2]); out.mkdir(parents=True, exist_ok=True)
d = open(img, 'rb').read(); sig = d.find(b"FUXIESP    FAT32"); off = sig - 0x47
n = struct.unpack_from("<I", d, off + 32)[0] * 512
fat = out / "fat.img"; fat.write_bytes(d[off:off+n]); print("fat MiB", n/1048576)
print(subprocess.run(["mdir", "-i", str(fat), "::/EFI/UniXNU/Payloads"], capture_output=True, text=True).stdout)
