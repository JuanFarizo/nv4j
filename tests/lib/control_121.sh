#!/usr/bin/env bash
# Negative controls for check 121 (replace panel): ONE perl patch on nvim/lua/nv4j/replace.lua per run, run the check, restore,
# cmp, the named case must FAIL. Usage: control_121.sh [patch ...] (default all).
#   nostale   apply ignores the changedtick guard        -> stale_apply, stale_panel
#   noqf      a multi-file replace writes no quickfix    -> folder_scope
#   nowipe    close keeps the files loaded for the search -> folder_search_only
#   nosave    (guard of the "never saves" promise) apply writes the buffer -> folder_scope
set -u
HERE="$(cd "$(dirname "$0")/.." && pwd)"; F="$HERE/../nvim/lua/nv4j/replace.lua"
BAK="$(mktemp /tmp/nv4j/ctl121.XXXXXX)"; mkdir -p /tmp/nv4j/logs; cp "$F" "$BAK"
trap 'cp "$BAK" "$F"; rm -f "$BAK"' EXIT
spec() { case "$1" in
  nostale) echo 's/vim\.api\.nvim_buf_get_changedtick\(m\.buf\) ~= m\.ticks\[m\.buf\]\)\n        or not/false)\n        or not/|stale_apply' ;;
  noqf)    echo 's/if multi and #changed > 0 then changed_to_qf/if false and #changed > 0 then changed_to_qf/|folder_scope' ;;
  nowipe)  echo 's/and #vim\.fn\.win_findbuf\(b\) == 0 then pcall\(vim\.api\.nvim_buf_delete, b, \{\}\) end/and false then pcall(vim.api.nvim_buf_delete, b, {}) end/|folder_search_only' ;;
  nosave)  echo 's/(      done = done \+ 1\n)/$1      vim.api.nvim_buf_call(m.buf, function() vim.cmd("silent! write") end)\n/|folder_scope' ;;
  norgerr) echo 's/if r\.code == 2 and/if false and/|folder_rg_errors' ;;
  noreset) echo 's/P\.bufs = \{\} -- only/local _ = {} -- only/|folder_old_files_dropped' ;;
esac; }
P=("$@"); [ ${#P[@]} -gt 0 ] || P=(nostale noqf nowipe nosave norgerr noreset); rc=0
for p in "${P[@]}"; do
  IFS='|' read -r expr case <<<"$(spec "$p")"
  cp "$BAK" "$F"; perl -0pi -e "$expr" "$F"
  cmp -s "$BAK" "$F" && { echo "CONTROL $p: patch changed nothing"; rc=1; continue; }
  log=/tmp/nv4j/logs/control-121-$p.log; rm -f "$log"
  NV4J_LOG="$log" "$HERE/lib/run1.sh" 121_replace >/dev/null 2>&1
  cp "$BAK" "$F"
  grep -qE "^FAIL 121_replace\.$case( |$)" "$log" && v=OK || { v="DID NOT FAIL"; rc=1; }
  cmp -s "$BAK" "$F" && r=restored || { r="NOT RESTORED"; rc=1; }
  echo "CONTROL $p: $v ($case); $r"
done; exit $rc
