#!/bin/bash
# Read-only observation of one running instance. No launch, preference changes or logs.
set -euo pipefail
export LC_ALL=C
samples=${1:-80}
if [[ ! "$samples" =~ ^[1-9][0-9]{0,3}$ ]]; then
  echo '用法：./macOS/measure.sh [采样次数，1 到 9999]' >&2
  exit 2
fi
pid=$(pgrep -u "$(id -u)" -f '/咕咕嘎嘎\.app/Contents/MacOS/Gugu$' || true)
if [[ ! "$pid" =~ ^[0-9]+$ ]]; then
  echo '请只运行一份「咕咕嘎嘎.app」再测量。' >&2
  exit 1
fi
echo "正在采样咕咕嘎嘎进程 $pid，共 $samples 次。"
# The first top snapshot has no meaningful CPU interval.
top -l "$((samples+1))" -s 1 -pid "$pid" -stats pid,command,cpu,mem,time |
  awk -v pid="$pid" -v count="$samples" '
    $1 == pid && $2 == "Gugu" && ++n > 1 {
      sum += $3
      if ($3 > peak) peak = $3
      if ($3 < 1) low++
    }
    END {
      if (n != count + 1) { print "样本不完整，请确认桌宠仍在运行。"; exit 1 }
      printf "CPU 均值 %.3f%%，最高 %.1f%%，低于 1%% 的样本 %d/%d\n", sum/count,peak,low,count
    }'
# vmmap reports the high-water mark since launch, including time before the samples.
vmmap -summary "$pid" | grep -i 'Physical footprint'
