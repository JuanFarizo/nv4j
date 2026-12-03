#!/usr/bin/env bash
# Negative controls for check 126: break one thing in nv4j/breakpoints.lua, the named case must FAIL, restore.
set -u
HERE="$(cd "$(dirname "$0")/.." && pwd)"; F="$HERE/../nvim/lua/nv4j/breakpoints.lua"
BAK="$(mktemp /tmp/nv4j/ctl126.XXXXXX)"; mkdir -p /tmp/nv4j/logs; cp "$F" "$BAK"
trap 'cp "$BAK" "$F"; rm -f "$BAK"' EXIT
spec() { case "$1" in
  nopersist) echo 's/os\.rename\(tmp, M\.STORE\)/os.remove(tmp)/|roundtrip' ;;
  nounloaded) echo 's/local data = wipe and \{\} or read_store\(\)/local data = {}/|unloaded' ;;
  nowipe) echo 's/local data = wipe and \{\} or read_store\(\)/local data = read_store()/|clear_wipes' ;;
  nokeep) echo 's/    table\.insert\(M\.disabled\[e\.path\], \{ line = e\.line, condition = e\.condition, logMessage = e\.logMessage, hitCondition = e\.hitCondition \}\)\n    sync/    sync/|disable' ;;
  noroot) echo 's/path:sub\(1, #prefix\) == prefix and //|other_root' ;;
esac; }
P=("$@"); [ ${#P[@]} -gt 0 ] || P=(nopersist nounloaded nowipe nokeep noroot); rc=0
for p in "${P[@]}"; do
  IFS='|' read -r expr case <<<"$(spec "$p")"
  cp "$BAK" "$F"; perl -0pi -e "$expr" "$F"
  cmp -s "$BAK" "$F" && { echo "CONTROL $p: patch changed nothing"; rc=1; continue; }
  log=/tmp/nv4j/logs/control-126-$p.log; rm -f "$log"
  NV4J_LOG="$log" "$HERE/lib/run1.sh" 126_breakpoints >/dev/null 2>&1
  cp "$BAK" "$F"
  if grep -qE "^FAIL 126_breakpoints\.$case( |\$)" "$log"; then v=OK; elif ! grep -q "^DONE 126_breakpoints" "$log"; then v="OK (the check crashed: also a detection)"; else v="DID NOT FAIL"; rc=1; fi
  echo "CONTROL $p: $v ($case)"
done; exit $rc
