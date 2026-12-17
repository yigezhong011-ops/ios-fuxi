#!/bin/bash
cd /root/fuxi/friends
for g in FoXLinne_NativeMetal.git Kerfand_NativeMetal.git UniXNU_NativeMetal.git; do echo "== $g"; git -C $g branch -a --format='%(refname:short) %(objectname:short) %(committerdate:short) %(subject)' 2>/dev/null | sort -k3 -r | head -6; done
G=FoXLinne_NativeMetal.git; git -C $G cat-file -t 4462109
[ -d /root/fuxi/ios17/nm ] || git -C $G worktree add --detach /root/fuxi/ios17/nm 4462109 2>&1 | tail -1
cd /root/fuxi/ios17/nm; git log --oneline -12
echo "== ios18 commits"; git log --oneline --all-match -i --grep='ios.\?18' | head -20
B=$(git merge-base HEAD $(git -C . rev-parse --verify -q refs/heads/main || git rev-parse refs/remotes/origin/main) 2>/dev/null); echo base $B; git diff --stat $B HEAD 2>/dev/null | tail -25
grep -rniE "ios.?18|iphoneos18|@available|macos(x)?_version|respondsToSelector|NSClassFromString|objc_getClass|dlsym" objc/NativeAdrenoMetalV2/NativeAdrenoMetalV2.mm | cut -c1-170 | head -70
