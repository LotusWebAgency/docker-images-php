<?php
// $obj->staticMethod() in a tracing-JIT trace, at every distance from the end of a VM stack page
// (deps/patches/php-8.*/*-jit-static-method-stack-page.patch). Unpatched PHP 8.0-8.6 corrupts the heap.
class Check
{
    public static function int($v)
    {
        return is_int($v);
    }
}

class Validator
{
    private $check;
    private $date;

    public function __construct()
    {
        $this->check = new Check();
        $this->date = new DateTime();
    }

    public function check()
    {
        return $this->check;
    }

    public function count($n)
    {
        $hits = 0;
        for ($i = 0; $i < $n; $i++) {
            if ($this->check()->int($i)) {
                $hits++;
            }
        }
        return $hits;
    }

    public function countInternal($n)
    {
        $hits = 0;
        for ($i = 0; $i < $n; $i++) {
            if ($this->date->createFromFormat('Y', '2020')) {
                $hits++;
            }
        }
        return $hits;
    }
}

function deep(Validator $v, $depth)
{
    $hits = $v->count(3);
    return $depth ? $hits + deep($v, $depth - 1) : $hits;
}

function deepInternal(Validator $v, $depth)
{
    $hits = $v->countInternal(3);
    return $depth ? $hits + deepInternal($v, $depth - 1) : $hits;
}

function padded(Validator $v, $deep, $depth, ...$pad)
{
    return $deep($v, $depth);
}

// Without an argument both kinds of method run; "user" or "internal" picks one.
$kinds = ['user' => 'deep', 'internal' => 'deepInternal'];
if (isset($argv[1])) {
    $kinds = [$argv[1] => $kinds[$argv[1]]];
}

$v = new Validator();
for ($i = 0; $i < 300; $i++) {
    $v->count(5);
    $v->countInternal(5);
}

$hits = $expected = 0;
$keep = [];
for ($i = 0; $i < 60; $i++) {
    $pad = array_fill(0, $i, 1);
    foreach ($kinds as $deep) {
        if (class_exists('Fiber', false)) {
            $fiber = new Fiber(static function () use ($v, $deep, $pad) {
                return padded($v, $deep, 400, ...$pad);
            });
            $fiber->start();
            $hits += $fiber->getReturn();
            $expected += 401 * 3;
        }
        $hits += padded($v, $deep, 4000, ...$pad);
        $expected += 4001 * 3;
    }
    $keep[] = str_repeat(chr(65 + $i % 26), 3000) . $i;
}
foreach ($keep as $i => $string) {
    if ($string !== str_repeat(chr(65 + $i % 26), 3000) . $i) {
        exit("heap string $i overwritten\n");
    }
}
echo $hits === $expected ? "ok\n" : "$hits calls counted, expected $expected\n";
