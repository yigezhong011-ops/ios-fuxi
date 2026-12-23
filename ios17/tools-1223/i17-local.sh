#!/bin/bash
# i17-local.sh [FROM_STEP] (Git Bash on Windows, Claude 12-18): build the iOS 17 kernel of /root/fuxi/ci17 HEAD in the Mac VM instead of on GitHub.
# WSL makes the bundle (steps from the CI workflow, the CI repo at HEAD); Git Bash sends it with the VerifiedRoot inputs and runs vm-i17-run.sh.
# The VM's ssh port is forwarded on the Windows side, which WSL's 127.0.0.1 does not reach.
set -euo pipefail
E=/e/DSH-Fuxi; L=$E/local-i17; FROM=${1:-1}
KEY=$E/keys/macvm_ed25519; O="-i $KEY -o BatchMode=yes -o UserKnownHostsFile=$E/keys/known_hosts"
SSH="ssh $O -p 2222 user@127.0.0.1"; SCP="scp -q $O -P 2222"
rm -rf $L; mkdir -p $L
MSYS_NO_PATHCONV=1 wsl -e bash -c 'set -e; W=$(mktemp -d /root/fuxi/lci.XXXX); python3 -I /mnt/e/DSH-Fuxi/dump/wsl/local-ci.py /root/fuxi/ci17/.github/workflows/ios17-grandslam.yml $W/steps >/dev/null
  git -C /root/fuxi/ci17 archive --format=tar HEAD > $W/ci-self.tar; git -C /root/fuxi/ci17 log --oneline -1 | cut -c1-80 > $W/ci-self.commit
  tar cf /mnt/e/DSH-Fuxi/local-i17/send.tar -C $W steps ci-self.tar ci-self.commit; cp /root/fuxi/vroot/vroot.tgz /mnt/e/DSH-Fuxi/local-i17/vroot.tgz; rm -rf $W'
$SSH 'mkdir -p ~/i17 && rm -rf ~/i17/steps'
$SCP $L/send.tar $L/vroot.tgz $E/dump/wsl/vm-i17-run.sh user@127.0.0.1:i17/
rm -f $L/vroot.tgz
$SSH 'cd ~/i17 && mv vm-i17-run.sh run.sh && tar xf send.tar && rm send.tar && chmod +x run.sh && cat ci-self.commit && ls steps | tr "\n" " "'
echo; $SSH "cd ~/i17 && ./run.sh $FROM"
$SCP user@127.0.0.1:i17/out/kernel.macho $L/kernel.macho && ls -la $L/kernel.macho
echo "pack: MSYS_NO_PATHCONV=1 wsl -e bash /root/fp.sh local LABEL"
