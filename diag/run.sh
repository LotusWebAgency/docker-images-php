#!/bin/bash
# diag/run.sh <corpus image>: first page of Drupal under several settings; a hung one is inspected with gdb
img=$1; n=0; mkdir -p out
one() { # name, php args...
  local name=$1; shift; n=$((n+1)); local port=$((18300+n)) c="d$n"
  docker run -d --rm --init --name $c -p 127.0.0.1:$port:18205 --entrypoint sh "$img" -c \
    'cp -a /corpus/drupal /tmp/d && cd /tmp/d && exec php "$@"' sh -d max_execution_time=60 "$@" -S 0.0.0.0:18205 -t web >/dev/null
  for _ in $(seq 100); do docker logs $c 2>&1 | grep -q started && break; sleep 0.2; done
  local t0=$(date +%s.%N) code
  curl -sL -m 100 -o /dev/null -w '%{http_code}' http://127.0.0.1:$port/ >out/$name.code & local w=$!
  sleep 15
  if kill -0 $w 2>/dev/null; then
    p=$(pgrep -f 'php .*-S 0.0.0.0:18205' | while read -r x; do [ "$(cat /proc/$x/comm)" = php ] && echo $x; done | tail -1)
    echo "HANG $name pid $p cpu $(ps -o %cpu= -p $p)"
    sudo cat /proc/$p/maps >out/$name.maps
    for k in 1 2 3; do sudo gdb -q -p $p -iex 'set auto-load off' -ex "set sysroot /proc/$p/root" -ex 'set pagination off' -ex 'info registers' -ex 'bt 25' -ex 'x/40i $pc-60' -ex detach -ex quit; sleep 0.3; done >out/$name.gdb 2>&1
    sudo gdb -q -p $p -iex 'set auto-load off' -ex "set sysroot /proc/$p/root" -ex 'set pagination off' -ex 'python
import gdb
seen={}
for i in range(4000):
    pc=int(gdb.parse_and_eval("$pc")); seen[pc]=seen.get(pc,0)+1
    gdb.execute("stepi",to_string=True)
for a in sorted(seen): print(hex(a),seen[a],gdb.execute("x/i "+hex(a),to_string=True).strip())
' -ex 'info registers' -ex detach -ex quit >out/$name.loop 2>&1
  fi
  wait $w; echo "$name code=$(cat out/$name.code) $(echo "$(date +%s.%N) - $t0" | bc | cut -c1-6)s"
  docker logs $c >out/$name.log 2>&1; docker rm -f $c >/dev/null 2>&1
}
one tracing
one tracing-again
one tracing-debug -d opcache.jit_debug=0x7f000
one jit-off -d opcache.jit=disable
one function -d opcache.jit=function
one opcache-off -d opcache.enable=0
one pcre-nojit -d pcre.jit=0
one tracing-pcre-nojit-off -d opcache.jit=disable -d pcre.jit=0
one tracing-256m -d opcache.jit_buffer_size=256M
