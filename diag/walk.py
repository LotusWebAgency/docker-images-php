import gdb, struct
inf = gdb.selected_inferior()
def q(a): return struct.unpack('<Q', bytes(inf.read_memory(a, 8)))[0]
def d(a): return struct.unpack('<I', bytes(inf.read_memory(a, 4)))[0]
def zs(a):
    if not a: return '-'
    n = q(a + 16); return bytes(inf.read_memory(a + 24, min(n, 200))).decode('latin1')
def reg(r): return int(gdb.parse_and_eval('$' + r)) & (2**64 - 1)
def walk(ex):
    for i in range(40):
        if not ex: break
        try:
            op, call, func, prev = q(ex), q(ex + 8), q(ex + 24), q(ex + 48)
            t = bytes(inf.read_memory(func, 1))[0]
            line = d(op + 24) if t == 2 and op else 0; code = bytes(inf.read_memory(op + 28, 1))[0] if t == 2 and op else -1
            sc = q(func + 16)
            print('#%d ex=%x type=%d %s::%s line %d opcode %d' % (i, ex, t, zs(q(sc + 8)) if sc else '', zs(q(func + 8)), line, code))
        except Exception as e:
            print('walk stopped', e); break
        ex = prev
for r in ('r14', 'rdi', 'rbx', 'r12', 'r13', 'rbp'):
    print('--- from', r, hex(reg(r)))
    walk(reg(r))
