#!/bin/bash
mkdir -p out ini; echo build >out/label
bash diag/watch.sh & w=$!
BUILD_CORPUS_NETWORK_HOST=1 tests/build-corpus.sh 8.4 >out/build.log 2>&1; echo "real build rc=$?"; grep -E 'drupal .*(->|never)|Fatal error|FATAL' out/build.log | tail -5
docker build -q -f php/pgo/Dockerfile.corpus-nv --network host --build-arg BUILDER_IMAGE=lotuswebagency/php:8.4-cli-builder --build-arg TIER=8.4 --build-arg INPUTS_HASH=diag -t corpus84 php/pgo >/dev/null || echo "nv build failed"
one() { local n=$1; shift; echo "$n" >out/label; : >ini/zz-diag.ini; for x in "$@"; do echo "$x" >>ini/zz-diag.ini; done; chmod -R a+rX ini
  docker run --rm --init --network none -v "$PWD/ini/zz-diag.ini:/usr/local/etc/php/conf.d/zz-diag.ini:ro" --entrypoint sh corpus84 -c 'rm -f /corpus/MANIFEST; /corpus-src/verify.sh /corpus /corpus-src /corpus/MANIFEST' >out/$n.log 2>&1; echo "$n rc=$? $(grep -cE 'drupal .* -> 200' out/$n.log) drupal pages"; }
for i in 1 2 3 4; do one default-$i; done
one jit-off 'opcache.jit=disable'
one jit-function 'opcache.jit=function'
one opcache-off 'opcache.enable=0'
one opt-0 'opcache.optimization_level=0'
one pcre-nojit 'pcre.jit=0'
one jit-256m 'opcache.jit_buffer_size=256M'
for i in 5 6; do one default-$i; done
kill $w
