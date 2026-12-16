p = '/Users/user/ci/03-build.sh'
s = open(p).read()
key = 'echo "$d gitlink -> $(git -C UniXNU ls-files -s drivers/$d | cut -c8-14) (UP1213=1)"\n  done\nfi\n'
assert s.count(key) == 1, s.count(key)
block = key + (
'# 12-13 (Claude): UP1213_GOP51=1 applies patch 51 (r311 2 ms VSync-to-latch lead) on top of the pinned GopFramebuffer;\n'
'# the patch lives in the repo, the submodule gets a local commit and the gitlink follows it.\n'
'if [ "${UP1213_GOP51:-0}" = 1 ]; then\n'
'  g=UniXNU/drivers/GopFramebuffer\n'
'  git -C $g apply "$PWD/UniXNU-fuxi/patches/gop/51-gop-r311-2ms-vsync-lead.patch" && \\\n'
'  git -C $g -c user.name=fuxi -c user.email=fuxi@localhost commit -qam "gop: r311 2 ms vsync lead (patch 51)" && \\\n'
'  git -C UniXNU update-index --cacheinfo 160000,$(git -C $g rev-parse HEAD),drivers/GopFramebuffer\n'
'  echo "GopFramebuffer patch 51 -> $(git -C $g rev-parse --short HEAD)"\n'
'fi\n')
open(p, 'w').write(s.replace(key, block))
print('hook ok')
