#!/bin/bash
LOG="/var/log/jetbackup-post-cleanup.log"
[ -f "$LOG" ] && [ "$(stat -c%s "$LOG" 2>/dev/null || echo 0)" -gt 1048576 ] && \
  mv "$LOG" "${LOG}.1"
TS(){ date '+%Y-%m-%d %H:%M:%S'; }
oIFS="$IFS"
declare -A PARAM
while IFS='=' read -r -d '&' key value; do
  [[ -z "$key" ]] && continue
  PARAM["$key"]="$value"
done <<< "$(cat)&"
IFS="$oIFS"
JOB_NAME="${PARAM[name]:-unknown}"
STAGE="${PARAM[stage]:-unknown}"
echo "$(TS): hook — job=[${JOB_NAME}] stage=${STAGE}" >> "$LOG"
[ "$STAGE" != "onBackupEnd" ] && exit 0
RUNNING=$(ps aux | grep -E "jetbackup5d|jb_worker" | grep -v grep | wc -l)
if [ "$RUNNING" -gt 3 ]; then
  echo "$(TS): SKIP — ${RUNNING} procs running" >> "$LOG"
  exit 0
fi
echo "$(TS): last job done — starting cleanup" >> "$LOG"
sleep 60
sync
echo 2 > /proc/sys/vm/drop_caches
echo "$(TS): drop_caches done" >> "$LOG"
sleep 30
SWAP_MB=$(free -m | awk '/^Swap:/{print $3}'); SWAP_MB="${SWAP_MB:-0}"
FREE_MB=$(free -m | awk '/^Mem:/{print $7}'); FREE_MB="${FREE_MB:-0}"
NEED_MB=$(( SWAP_MB + 3072 ))
echo "$(TS): swap_used=${SWAP_MB}MB free_RAM=${FREE_MB}MB need=${NEED_MB}MB" >> "$LOG"
if [ "$FREE_MB" -ge "$NEED_MB" ]; then
  swapoff -a && sleep 5 && swapon -a
  DONE=$(free -m | awk '/^Swap:/{print $3}'); DONE="${DONE:-0}"
  echo "$(TS): swapoff/swapon OK — swap_used=${DONE}MB" >> "$LOG"
else
  echo "$(TS): SKIP swapoff — RAM ไม่พอ (free=${FREE_MB}MB need=${NEED_MB}MB)" >> "$LOG"
fi
echo "$(TS): cleanup DONE" >> "$LOG"
exit 0
