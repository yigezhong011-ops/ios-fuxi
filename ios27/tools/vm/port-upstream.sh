#!/bin/bash
# Port one upstream Mrioosts/UniXNU-fuxi commit onto our branch's copies of the files it touches (WSL; Claude 2026-12-10).
# usage: port-upstream.sh <sha> <workdir>   needs GH_TOKEN in env. Writes ported files under <workdir>/tree and reports rejects.
set -u
SHA=$1; W=$2; rm -rf "$W"; mkdir -p "$W/tree"; cd "$W/tree"; git init -q
api() { curl -s -H "Authorization: Bearer $GH_TOKEN" -H "User-Agent: generic-client" "$@"; }
api -H "Accept: application/vnd.github.patch" "https://api.github.com/repos/Mrioosts/UniXNU-fuxi/commits/$SHA" > ../up.patch
grep -E '^diff --git' ../up.patch | awk '{print substr($4,3)}' > ../files.txt
while read -r f; do mkdir -p "$(dirname "$f")"
  api -H "Accept: application/vnd.github.raw" "https://api.github.com/repos/yigezhong011-ops/unixnu-fuxi/contents/$f?ref=ios27-stage8-unified" > "$f"
done < ../files.txt
git add -A; git -c user.email=x@x -c user.name=x commit -qm base
git apply --reject --whitespace=nowarn -C2 ../up.patch 2>&1 | grep -v '^Checking' | head -30
echo "---- result"; git status --short; ls -1 $(find . -name '*.rej') 2>/dev/null
