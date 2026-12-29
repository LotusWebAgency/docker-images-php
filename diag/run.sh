#!/bin/bash
mkdir -p out ini
docker build -q -f php/pgo/Dockerfile.corpus-nv --network host --build-arg BUILDER_IMAGE=lotuswebagency/php:8.4-cli-builder --build-arg TIER=8.4 --build-arg INPUTS_HASH=diag -t corpus84 php/pgo >/dev/null || echo "nv build failed"
one() { local img=$1 n=$2; shift 2; : >ini/$n.ini; for x in "$@"; do echo "$x" >>ini/$n.ini; done; chmod -R a+rX ini
  docker run --rm --init --network none -v "$PWD/ini/$n.ini:/usr/local/etc/php/conf.d/zz-diag.ini:ro" --entrypoint sh $img -c 'sed "s/max_execution_time=120/max_execution_time=15/" /corpus-src/verify.sh >/tmp/v.sh; bash /tmp/v.sh /corpus /corpus-src /tmp/MANIFEST; r=$?; exit $r' >out/$n.log 2>&1; r=$?; echo "RESULT $n rc=$r pages=$(grep -cE 'drupal .* -> 200' out/$n.log)"; return $r; }
one corpus84 rel-default; r=$?
docker run --rm --network none --entrypoint sh corpus84 -c 'cd /corpus && find drupal' >out/order.txt
[ $r = 0 ] && exit 0
one corpus84 rel-noavx 'opcache.jit=254' & one corpus84 rel-regnone 'opcache.jit=1054' & wait
one corpus84 rel-reglocal 'opcache.jit=1154' & one corpus84 rel-noside 'opcache.jit_max_side_traces=0' & wait
one corpus84 rel-nogc 'zend.enable_gc=0' & one corpus84 rel-noret 'opcache.jit_hot_return=0' & wait
one corpus84 rel-noloop 'opcache.jit_hot_loop=0' & one corpus84 rel-nofunc 'opcache.jit_hot_func=0' & wait
docker run --rm --network none --entrypoint sh corpus84 -c 'cd /corpus && tar c drupal' | zstd -q -T0 -9 -o out/drupal.tar.zst
