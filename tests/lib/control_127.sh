#!/usr/bin/env bash
# Negative controls for check 127 (HEAVY, real jdt.ls, ~1.5 min each): break nv4j/exprcomplete.lua, the named case must FAIL, restore.
#   nobool  : a condition is compiled as Object (anything is accepted)  -> cond_not_boolean
#   nogate  : accept ignores the errors                                  -> cond_unknown_name
#   nocolor : no highlight extmarks                                      -> cond_valid
set -u
HERE="$(cd "$(dirname "$0")/.." && pwd)"; F="$HERE/../nvim/lua/nv4j/exprcomplete.lua"
BAK="$(mktemp /tmp/nv4j/ctl127.XXXXXX)"; mkdir -p /tmp/nv4j/logs; cp "$F" "$BAK"
trap 'cp "$BAK" "$F"; rm -f "$BAK"' EXIT
spec() { case "$1" in
  nobool)  echo 's/local type_ = mode == "bool" and "boolean" or "Object"/local type_ = "Object"/|cond_not_boolean' ;;
  nogate)  echo 's/elseif sess\.errors and #sess\.errors > 0 then/elseif false then/|cond_unknown_name' ;;
  nocolor) echo 's/if sr == 0 and er == 0 and sc >= #pre/if false and sr == 0 and sc >= #pre/|cond_valid' ;;
esac; }
P=("$@"); [ ${#P[@]} -gt 0 ] || P=(nobool nogate nocolor); rc=0
for p in "${P[@]}"; do
  IFS='|' read -r expr case <<<"$(spec "$p")"
  cp "$BAK" "$F"; perl -0pi -e "$expr" "$F"
  cmp -s "$BAK" "$F" && { echo "CONTROL $p: patch changed nothing"; rc=1; continue; }
  out=/tmp/nv4j/logs/control-127-$p.out; rm -f "$out"
  ( cd "$HERE" && NV4J_FIXTURE="$HERE/fixtures/demo" NV4J_LOG=/tmp/nv4j/logs/control-127-$p.log env -u JAVA_HOME NVIM_APPNAME=nv4j NV4J_RUNNER=1 NV4J_CHECK=127_expr_complete \
    nvim --headless --cmd "set rtp+=$HERE/lib" -c "lua package.path='$HERE/lib/?.lua;'..package.path" -c "luafile $HERE/checks/127_expr_complete.lua" -c "qa!" </dev/null >"$out" 2>&1 )
  cp "$BAK" "$F"
  if grep -qE "^FAIL 127_expr_complete\.$case( |\$)" "$out"; then v=OK; elif ! grep -q "^DONE 127" "$out"; then v="OK (check crashed: also a detection)"; else v="DID NOT FAIL"; rc=1; fi
  echo "CONTROL $p: $v ($case)"
done; exit $rc
