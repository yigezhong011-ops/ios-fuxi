#!/bin/bash
. ~/ci/env.sh
sed -n '1,120p' /tmp/det.txt | cut -c1-150
