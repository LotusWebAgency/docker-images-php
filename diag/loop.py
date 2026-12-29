import gdb
seen = {}; order = []
for i in range(20000):
    pc = int(gdb.parse_and_eval('$pc'))
    if pc not in seen: order.append(pc)
    seen[pc] = seen.get(pc, 0) + 1
    gdb.execute('stepi', to_string=True)
for a in order: print(seen[a], gdb.execute('x/i ' + hex(a), to_string=True).strip())
