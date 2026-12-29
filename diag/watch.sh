#!/bin/bash
# inspects any `php -S` that has used over 25 s of CPU, then kills it; the label comes from out/label
G='sudo gdb -q -batch -iex "set auto-load off"'
while sleep 1; do
  for p in $(pgrep -x php); do
    tr '\0' ' ' </proc/$p/cmdline 2>/dev/null | grep -q -- '-S ' || continue
    t=$(awk '{print int(($14+$15)/100)}' /proc/$p/stat 2>/dev/null); [ "${t:-0}" -ge 25 ] || continue
    o=out/$(cat out/label)-$p; echo "HANG $(cat out/label) pid $p cpu ${t}s"
    sudo cat /proc/$p/maps >$o.maps
    s="set sysroot /proc/$p/root"
    for k in 1 2 3; do sudo gdb -q -batch -p $p -iex 'set auto-load off' -iex "$s" -ex 'info registers' -ex 'bt 40' -ex 'x/60i $pc-90' -ex 'source diag/walk.py' ; done >$o.gdb 2>&1
    sudo gdb -q -batch -p $p -iex 'set auto-load off' -iex "$s" -ex 'source diag/loop.py' -ex 'info registers' >$o.loop 2>&1
    [ -e out/core.zst ] || { sudo gdb -q -batch -p $p -iex 'set auto-load off' -iex "$s" -ex 'set use-coredump-filter off' -ex 'set dump-excluded-mappings on' -ex 'gcore core.tmp' >$o.gcore 2>&1; sudo zstd -q -T0 -6 --rm core.tmp -o out/core.zst; sudo chmod a+r out/core.zst; }
    sudo kill -9 $p
  done
done
