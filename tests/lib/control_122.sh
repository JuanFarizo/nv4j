#!/usr/bin/env bash
# Negative controls for check 122: break one thing in nv4j/debugplus.lua, the named case must FAIL, restore.
set -u
HERE="$(cd "$(dirname "$0")/.." && pwd)"; F="$HERE/../nvim/lua/nv4j/debugplus.lua"
BAK="$(mktemp /tmp/nv4j/ctl122.XXXXXX)"; mkdir -p /tmp/nv4j/logs; cp "$F" "$BAK"
trap 'cp "$BAK" "$F"; rm -f "$BAK"' EXIT
spec() { case "$1" in
  nolog)   echo 's/dap\(\)\.set_breakpoint\(nil, nil, msg\)/dap().set_breakpoint(nil, nil, nil)/|logpoint' ;;
  nohit)   echo 's/dap\(\)\.set_breakpoint\(nil, cond\)/dap().set_breakpoint(cond)/|hit_count' ;;
  nodisc)  echo 's/terminateDebuggee = false/terminateDebuggee = true/|disconnect' ;;
  noclear) echo 's/dap\(\)\.clear_breakpoints\(\)/-- nothing/|list_clear' ;;
  nohints) echo 's/vim\.wo\[win\]\.winbar = /local _ = /|hints' ;;
esac; }
P=("$@"); [ ${#P[@]} -gt 0 ] || P=(nolog nohit noclear nohints nodisc); rc=0
for p in "${P[@]}"; do
  IFS='|' read -r expr case <<<"$(spec "$p")"
  cp "$BAK" "$F"; perl -0pi -e "$expr" "$F"
  cmp -s "$BAK" "$F" && { echo "CONTROL $p: patch changed nothing"; rc=1; continue; }
  log=/tmp/nv4j/logs/control-122-$p.log; rm -f "$log"
  NV4J_LOG="$log" "$HERE/lib/run1.sh" 122_debug_plus >/dev/null 2>&1
  cp "$BAK" "$F"
  grep -qE "^FAIL 122_debug_plus\.$case( |$)" "$log" && v=OK || { v="DID NOT FAIL"; rc=1; }
  echo "CONTROL $p: $v ($case)"
done; exit $rc
