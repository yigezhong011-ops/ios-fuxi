
# Apple ID 会话：确认虚拟机空闲后，放好本地专用中继配置，启动 ios27-appleid 整套编译（Claude 2026-12-10）
busy=$(pgrep -fl '03-build|package.sh|xcodebuild|ipsw|r2 ' | grep -v pgrep)
if [ -n "$busy" ]; then echo "BUSY:"; echo "$busy"; exit 3; fi
mkdir -p ~/ci/secrets/appleid && chmod 700 ~/ci/secrets/appleid
printf '%s\n' "$1" > ~/ci/secrets/appleid/relay.txt
APPLEID=1 bash ~/ci/04-start-build.sh ios27-appleid
