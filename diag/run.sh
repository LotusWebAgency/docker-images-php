#!/bin/bash
mkdir -p out ini; echo start >out/label; amd=no; grep -q AuthenticAMD /proc/cpuinfo && amd=yes; echo "amd=$amd"
docker build -q -f php/pgo/Dockerfile.corpus-nv --network host --build-arg BUILDER_IMAGE=lotuswebagency/php:8.4-cli-builder --build-arg TIER=8.4 --build-arg INPUTS_HASH=diag -t corpus84 php/pgo >/dev/null || echo "nv build failed"
one() { local img=$1 n=$2; shift 2; : >ini/$n.ini; for x in "$@"; do echo "$x" >>ini/$n.ini; done; chmod -R a+rX ini
  docker run --rm --init --network none -v "$PWD/ini/$n.ini:/usr/local/etc/php/conf.d/zz-diag.ini:ro" --entrypoint sh $img -c 'sed -i "s/max_execution_time=120/max_execution_time=15/" /corpus-src/verify.sh; rm -f /corpus/MANIFEST; /corpus-src/verify.sh /corpus /corpus-src /corpus/MANIFEST; r=$?; cat /tmp/verify-drupal.log >&2; exit $r' >out/$n.log 2>&1; echo "RESULT $n rc=$? pages=$(grep -cE 'drupal .* -> 200' out/$n.log)"; }
TR='opcache.jit_debug=0x3f000'
one corpus84 rel-default; one corpus84 rel-trace "$TR"
if [ $amd = no ]; then exit 0; fi
one corpus84 rel-noavx 'opcache.jit=0254' & one corpus84 rel-noavx2 'opcache.jit=254' & wait
one corpus84 rel-regnone 'opcache.jit=1054' & one corpus84 rel-reglocal 'opcache.jit=1154' & wait
one corpus84 rel-noside 'opcache.jit_max_side_traces=0' & one corpus84 rel-opt3 'opcache.jit=1253' & wait
one corpus84 rel-nogc 'zend.enable_gc=0' & one corpus84 rel-noret 'opcache.jit_hot_return=0' & wait
one corpus84 rel-noloop 'opcache.jit_hot_loop=0' & one corpus84 rel-nofunc 'opcache.jit_hot_func=0' & wait
b() { docker buildx bake -f matrix.gen.hcl -f docker-bake.hcl php-8_4-cli-builder-bootstrap --set '*.platform=linux/amd64' --set "php-8_4-cli-builder-bootstrap.tags=$1" --set bootstrap-empty-corpus.tags=empty --load >out/bake-$1.txt 2>&1 || { echo "bake $1 failed"; tail -20 out/bake-$1.txt; }
  printf 'FROM %s AS p\nFROM corpus84\nCOPY --from=p /usr/local/ /usr/local/\n' $1 | docker build -q -t c-$1 - >/dev/null; }
b control; one c-control control; one c-control control-2; one c-control control-trace "$TR"
cp diag/up/*.patch deps/patches/php-8.4/
b jitfix; one c-jitfix jitfix; one c-jitfix jitfix-2; one c-jitfix jitfix-trace "$TR"
docker run --rm --entrypoint sh c-jitfix -c 'php -v; ls -la /usr/local/bin/php'
