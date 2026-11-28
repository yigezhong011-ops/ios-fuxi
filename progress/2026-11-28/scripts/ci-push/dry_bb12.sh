set -e
cd /mnt/e/DSH-Fuxi
echo "CR lines: $(grep -c $'\r' dump/gemini/fuxi-bb-data-and-ind.py || true)"
python3 -c "import ast;ast.parse(open('dump/gemini/fuxi-bb-data-and-ind.py').read())" && echo ast-ok
cd /root/fuxi/ci-new
git log --oneline -1
DRY=1 bash /mnt/e/DSH-Fuxi/dump/gemini/push_bb12.sh
