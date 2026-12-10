#!/bin/bash
# Claude 2026-12-10 night: what IOKit messages / properties our baseband bridge publishes (source grep, text only).
cd ~/ci/work/UniXNU-fuxi
git grep -n -E 'messageClients|kIOMessage|bootstage|BootStage|registerService|setProperty\(' -- package/coachz_baseband.cpp | cut -c1-220 | head -70
