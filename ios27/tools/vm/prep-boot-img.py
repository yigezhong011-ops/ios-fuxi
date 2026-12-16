#!/usr/bin/env python3
import argparse, json, pathlib, re, struct, subprocess, sys, urllib.request, zipfile

OLD_UUID = b"734B21A3-1F70-4D8F-9674-6A56B010111B"
REF_ORIG_GPU = pathlib.Path("/root/fuxi/tmp/s7v2_gpuaddon")
REF_PATCHED_GPU = pathlib.Path("/root/fuxi/tmp/s7v2_gpuaddon_patched")
SCRATCH_IMG = pathlib.Path("/root/fuxi/tmp/v2_scratch.img")

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--run-id", required=True)
    ap.add_argument("--out-dir", required=True)
    ap.add_argument("--out-name", required=True)
    ap.add_argument("--extra-args", nargs="*", default=[])
    ap.add_argument("--addon-file", nargs="*", default=[],
                    help="NAME=LOCALPATH[@MODE] entries appended to the NGPUADD2 gpuaddon (NAME relative to /private/var/ngpu, e.g. etc/logdump/processes.txt; MODE is octal, default 644, use @755 for executables)")
    ap.add_argument("--drop-args", nargs="*", default=[], help="args removed from the image's defaults (exact tokens) to fit 994 B")
    ap.add_argument("--addon-remove", nargs="*", default=[], help="12-12: gpuaddon entry names to drop (exact)")
    ap.add_argument("--tmp-tag", required=True)
    ap.add_argument("--seed-uuid", default=None, help="12-14: Data seed UUID of another installation (default: ours)")
    ap.add_argument("--adt-udid2", action="store_true", help="12-11: set ADT /product udid-version=2 (dump/wsl/adt-udid2.py), as on iOS 17 bb13c3u")
    args = ap.parse_args()

    out_dir = pathlib.Path(args.out_dir)
    out_img = out_dir / args.out_name
    tmp = pathlib.Path("/root/fuxi/tmp") / args.tmp_tag
    tmp.mkdir(parents=True, exist_ok=True)
    out_dir.mkdir(parents=True, exist_ok=True)

    tok = pathlib.Path("/mnt/e/DSH-Fuxi/token2.txt").read_text(encoding="utf-8-sig").strip()
    hdrs = {"Authorization": f"Bearer {tok}", "Accept": "application/vnd.github+json", "User-Agent": "fuxi-ci"}

    def api_get(url):
        req = urllib.request.Request(url, headers=hdrs)
        with urllib.request.urlopen(req, timeout=60) as r:
            return json.loads(r.read().decode())

    zip_path = tmp / "images.zip"
    # 12-10: --run-id local:<boot.img path on /mnt/e> takes a local CI (macOS VM) image instead of a GitHub artifact
    if args.run_id.startswith("local:"):
        boot_raw = tmp / "boot_raw.img"
        src = pathlib.Path(args.run_id[6:])
        if not boot_raw.exists() or boot_raw.stat().st_mtime < src.stat().st_mtime:
            subprocess.run(["cp", str(src), str(boot_raw)], check=True)
        print(f"Local image {src} ({src.stat().st_size} B)", flush=True)
    elif not zip_path.exists():
        arts = api_get(f"https://api.github.com/repos/yigezhong011-ops/unixnu-fuxi/actions/runs/{args.run_id}/artifacts")["artifacts"]
        img_art = next(a for a in arts if a["name"].startswith("images") or "boot" in a["name"].lower())
        print(f"Downloading artifact {img_art['name']} ({img_art['size_in_bytes']} B)...", flush=True)
        subprocess.run([
            "curl", "-fsSL",
            "-H", f"Authorization: Bearer {tok}",
            "-H", "Accept: application/vnd.github+json",
            "-o", str(zip_path),
            img_art["archive_download_url"],
        ], check=True)
        print(f"Downloaded {zip_path.stat().st_size} B", flush=True)

    boot_raw = tmp / "boot_raw.img"
    if not boot_raw.exists():
        with zipfile.ZipFile(zip_path) as zf:
            boot_member = next(n for n in zf.namelist() if n.endswith("boot.img"))
            with zf.open(boot_member) as src, open(boot_raw, "wb") as dst:
                while True:
                    c = src.read(1024 * 1024)
                    if not c: break
                    dst.write(c)
    print(f"boot_raw: {boot_raw.stat().st_size} B ({boot_raw.stat().st_size/1048576:.2f} MiB)", flush=True)

    data = boot_raw.read_bytes()
    fat_sig = data.find(b"FUXIESP    FAT32")
    assert fat_sig > 0, "FUXIESP FAT32 not found"
    fat_off = fat_sig - 0x47
    assert data[fat_off:fat_off+3] == b"\xeb\x58\x90", f"Bad VBR at {fat_off:#x}"
    tot_sec = struct.unpack_from("<I", data, fat_off + 32)[0]
    fat_len = tot_sec * 512
    print(f"FAT32 offset={fat_off:#x} len={fat_len} ({fat_len/1048576:.2f} MiB)", flush=True)

    fat_img = tmp / "fat.img"
    fat_img.write_bytes(data[fat_off:fat_off+fat_len])

    def mcmd(*cmd):
        subprocess.run(list(cmd), check=True)

    k_in, g_in, t_in = tmp / "kernel.macho", tmp / "gpuaddon", tmp / "unixnu.toml"
    for fp in (k_in, g_in, t_in):
        fp.unlink(missing_ok=True)
    mcmd("mcopy", "-n", "-i", str(fat_img), "-o", "::/EFI/UniXNU/Payloads/kernel.macho", str(k_in))
    mcmd("mcopy", "-n", "-i", str(fat_img), "-o", "::/EFI/UniXNU/Payloads/kernel.macho.gpuaddon", str(g_in))
    mcmd("mcopy", "-n", "-i", str(fat_img), "-o", "::/EFI/UniXNU/unixnu.toml", str(t_in))

    # 1. Patch oldseed UUID in kernel.macho (< 0x3b00000, anchored by \x00owner-staged-apps\x00)
    kdata = bytearray(k_in.read_bytes())
    uuid_re = re.compile(rb"([0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12})\x00owner-staged-apps\x00")
    hits = [m.start(1) for m in uuid_re.finditer(kdata[:0x3b00000])]
    assert len(hits) == 1, f"Expected 1 data-seed UUID before owner-staged-apps, found {len(hits)}"
    seed_off = hits[0]
    orig_u = bytes(kdata[seed_off:seed_off+36]).decode()
    new_uuid = args.seed_uuid.upper().encode() if args.seed_uuid else OLD_UUID
    assert len(new_uuid) == 36
    kdata[seed_off:seed_off+36] = new_uuid
    k_out = tmp / "kernel_patched.macho"
    k_out.write_bytes(kdata)
    print(f"UUID patched at {seed_off:#x}: {orig_u} -> {new_uuid.decode()}", flush=True)

    # 2. Append join.txt + vpu30_4v.mbn tail (exact NGPUADD2 entries) to build's OWN gpuaddon
    orig_ref = REF_ORIG_GPU.read_bytes()
    patched_ref = REF_PATCHED_GPU.read_bytes()
    tail_off = (len(orig_ref) + 7) & ~7
    tail = patched_ref[tail_off:]
    assert b"join.txt" in tail and b"vpu30_4v.mbn" in tail, "Ref tail missing join.txt/vpu30_4v.mbn"

    gdata = bytearray(g_in.read_bytes())
    magic, cnt, flags, tot = struct.unpack_from("<8sIIQ", gdata, 0)
    assert magic == b"NGPUADD2", f"Bad magic: {magic}"
    assert tot == len(gdata), f"Header len {tot} != {len(gdata)}"
    if b"join.txt" not in gdata:
        if len(gdata) % 8:
            gdata.extend(b"\x00" * (8 - len(gdata) % 8))
        gdata.extend(tail)
        cnt += 2
        struct.pack_into("<8sIIQ", gdata, 0, magic, cnt, flags, len(gdata))
    # 2a. (12-12) Drop named entries, e.g. fp-engines/libCoreFP.so, which builds after 09:53 carried and which with
    #     the Mav25 firmware no longer fit the FAT (mcopy: Disk full). fuxi-fpengine loads only libCoreADI/libstoreapi.
    if args.addon_remove:
        out = bytearray(gdata[:24]); o = 24; kept = 0
        for _ in range(cnt):
            start = o
            nl, mode, size, packed = struct.unpack_from("<IIQQ", gdata, o); o += 24
            name = gdata[o:o + nl - 1].decode(errors="replace"); o += nl; o += (8 - o % 8) % 8
            o += packed; o += (8 - o % 8) % 8
            if name in args.addon_remove:
                print(f"addon entry removed: {name} ({size} B)", flush=True); continue
            out.extend(gdata[start:o]); kept += 1
        if kept == cnt: print(f"addon-remove: none of {args.addon_remove} in this build (nothing to drop)", flush=True)
        gdata = out; cnt = kept
        struct.pack_into("<8sIIQ", gdata, 0, magic, cnt, flags, len(gdata))
    # 2b. Extra files (same entry layout as the tail above: u32 name_len incl. NUL, u32 mode, u64 size, u64 packed,
    #     name padded to 8, zlib data padded to 8).
    import zlib
    for spec in args.addon_file:
        name, local = spec.split("=", 1)
        ent_mode = 0o644
        if "@" in local:
            local, _m = local.rsplit("@", 1)
            ent_mode = int(_m, 8)  # 12-13: @MODE, e.g. wifi-bin/ldid=/path/ldid@755
        assert not name.startswith("/") and ".." not in name, f"bad addon name {name}"
        raw = pathlib.Path(local).read_bytes()
        packed = zlib.compress(raw, 9)
        nb = name.encode() + b"\x00"
        ent = struct.pack("<IIQQ", len(nb), ent_mode, len(raw), len(packed)) + nb
        ent += b"\x00" * ((8 - len(ent) % 8) % 8) + packed
        ent += b"\x00" * ((8 - len(ent) % 8) % 8)
        if len(gdata) % 8:
            gdata.extend(b"\x00" * (8 - len(gdata) % 8))
        gdata.extend(ent)
        cnt += 1
        struct.pack_into("<8sIIQ", gdata, 0, magic, cnt, flags, len(gdata))
        print(f"addon file {name}: {len(raw)} B ({len(packed)} packed)", flush=True)
    g_out = tmp / "gpuaddon_patched"
    g_out.write_bytes(gdata)
    print(f"gpuaddon patched: count={cnt} size={len(gdata)} B (own gpuaddon + join.txt + vpu30_4v.mbn)", flush=True)

    # 3. Patch unixnu.toml with extra args
    toml_txt = t_in.read_text()
    m = re.search(r'(?m)^args\s*=\s*"([^"]*)"', toml_txt)
    assert m, "args= not found in unixnu.toml"
    cur_args = m.group(1)
    for a in args.drop_args:
        assert a not in ("use_contiguous_hint=0", "dk=0"), f"refusing to drop required arg {a}"
        toks = cur_args.split()
        assert a in toks, f"drop-arg {a} not in defaults"
        cur_args = " ".join(t for t in toks if t != a)
    for a in args.extra_args:
        if a not in cur_args.split():
            cur_args = cur_args + " " + a
    print(f"boot-args ({len(cur_args)} B <= 994): ...{cur_args[-80:]}", flush=True)
    assert len(cur_args) <= 994, f"boot-args too long: {len(cur_args)}"
    t_out = tmp / "unixnu_patched.toml"
    t_out.write_text(toml_txt[:m.start(1)] + cur_args + toml_txt[m.end(1):])

    # 4. Write back to FAT32 & fsck.vfat -n
    mcmd("mcopy", "-i", str(fat_img), "-o", str(k_out), "::/EFI/UniXNU/Payloads/kernel.macho")
    mcmd("mcopy", "-i", str(fat_img), "-o", str(g_out), "::/EFI/UniXNU/Payloads/kernel.macho.gpuaddon")
    mcmd("mcopy", "-i", str(fat_img), "-o", str(t_out), "::/EFI/UniXNU/unixnu.toml")
    if SCRATCH_IMG.exists():
        mcmd("mcopy", "-i", str(fat_img), "-o", str(SCRATCH_IMG), "::/EFI/UniXNU/Payloads/scratch-data.img")
        print(f"Injected clean-v1 scratch-data.img ({SCRATCH_IMG.stat().st_size} B)", flush=True)

    if args.adt_udid2:
        adt_in, adt_out = tmp / "kernel.macho.adt", tmp / "kernel_udid2.macho.adt"
        mcmd("mcopy", "-n", "-i", str(fat_img), "-o", "::/EFI/UniXNU/Payloads/kernel.macho.adt", str(adt_in))
        r = subprocess.run(["python3", "-I", "/mnt/e/DSH-Fuxi/dump/wsl/adt-udid2.py", str(adt_in), str(adt_out)], capture_output=True, text=True, check=True)
        print("ADT: " + r.stdout.strip().replace("\n", "; "), flush=True)
        mcmd("mcopy", "-n", "-i", str(fat_img), "-o", str(adt_out), "::/EFI/UniXNU/Payloads/kernel.macho.adt")

    r_fsck = subprocess.run(["fsck.vfat", "-n", str(fat_img)], capture_output=True, text=True)
    print(f"fsck.vfat -n rc={r_fsck.returncode}: {r_fsck.stdout.strip()}", flush=True)
    assert r_fsck.returncode == 0, f"fsck failed: {r_fsck.stderr}"

    # 5. Splice FAT32 back into boot.img & chunked write to /mnt/e
    out_bytes = bytearray(data)
    out_bytes[fat_off:fat_off+fat_len] = fat_img.read_bytes()
    with open(out_img, "wb") as f:
        mv = memoryview(out_bytes)
        for off in range(0, len(out_bytes), 4 * 1024 * 1024):
            f.write(mv[off:off + 4 * 1024 * 1024])
    print(f"WROTE {out_img} ({out_img.stat().st_size} B, {out_img.stat().st_size/1048576:.2f} MiB)", flush=True)
    print("6-POINT CHECK: PASS", flush=True)

if __name__ == "__main__":
    main()
