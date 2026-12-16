import pathlib, sys
p = pathlib.Path(sys.argv[1]) / "scripts/build-fuxi-gpu-addon.py"
s = p.read_text()
if "NM_BUNDLE" in s:
    print("already"); sys.exit(0)
anchor = "        plugin = mod.build_plugin(args.target)\n"
assert s.count(anchor) == 1
add = anchor + """        # 12-15 NativeMetal trial (Claude, user approved): NM_BUNDLE=<dir of a NativeAdrenoMetal.bundle built from
        # UniXNU/NativeMetal for iOS 27> packs that bundle instead of the metal2vulkan + Turnip one. Unset = unchanged.
        nm_bundle = os.environ.get('NM_BUNDLE')
        if nm_bundle:
            import shutil as _sh
            nm_plugin = out_addon.parent / 'nm-plugin'
            if nm_plugin.exists():
                _sh.rmtree(nm_plugin)
            _sh.copytree(plugin, nm_plugin, symlinks=True)
            _sh.rmtree(nm_plugin / 'NativeAdrenoMetal.bundle')
            _sh.copytree(nm_bundle, nm_plugin / 'NativeAdrenoMetal.bundle', symlinks=True)
            plugin = nm_plugin
            print(f'NM_BUNDLE: packing NativeMetal bundle from {nm_bundle}', flush=True)
"""
s = s.replace(anchor, add)
p.write_text(s)
print("patched")
