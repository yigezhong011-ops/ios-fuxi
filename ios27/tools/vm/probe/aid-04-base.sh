
# Apple ID 会话：只读导出 e35d53f 版本的打包脚本（Claude 2026-12-10）
cd ~/ci/work/UniXNU-fuxi
git rev-parse e35d53f
git branch -r --contains e35d53f | head -3
mkdir -p ~/aid/base
git show e35d53f:scripts/build-fuxi-gpu-addon.py > ~/aid/base/build-fuxi-gpu-addon.py
git show e35d53f:.github/workflows/package.yml > ~/aid/base/package.yml
git log --oneline e35d53f..267d01e -- scripts/build-fuxi-gpu-addon.py .github/workflows/package.yml
ls -la ~/aid/base
