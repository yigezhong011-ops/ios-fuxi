
# Apple ID 会话：在虚拟机里编译并试跑 Absinthe 签名中继 25 秒（Claude 2026-12-10）
mkdir -p ~/aid && cd ~/aid
ls -la
clang -fobjc-arc -framework Foundation fuxi-absinthe-relay.m -o fuxi-absinthe-relay 2>&1 | tail -5
./fuxi-absinthe-relay > relay-test.log 2>&1 &
pid=$!; sleep 25; kill $pid 2>/dev/null; wait $pid 2>/dev/null
cat relay-test.log
echo "== 机型"; sysctl -n hw.model; sw_vers --productVersion
