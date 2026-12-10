
# Apple ID 会话：用上游 build-fuxi-fpengine.py 编 fuxi-fpengine，放到 ~/ci/secrets/appleid/（只本地）（Claude 2026-12-10）
set -eo pipefail
. ~/ci/env.sh
cd ~/ci/work/UniXNU-fuxi
git fetch -q origin ios27-appleid && git checkout -q -B ios27-appleid FETCH_HEAD
git log --oneline -1
mkdir -p ~/ci/secrets/appleid ~/ci/cache
python3 scripts/build-fuxi-fpengine.py --cache-dir ~/ci/cache/unicorn-ios --output ~/ci/secrets/appleid/fuxi-fpengine 2>&1 | tail -15
ls -la ~/ci/secrets/appleid
