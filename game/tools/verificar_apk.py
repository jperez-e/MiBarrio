import zipfile,struct,sys
z=zipfile.ZipFile(sys.argv[1])
for n in z.namelist():
    if n.endswith('.so'):
        d=z.read(n); off=struct.unpack_from('<Q',d,32)[0]; es,num=struct.unpack_from('<HH',d,54)
        al=[struct.unpack_from('<Q',d,off+i*es+48)[0] for i in range(num) if struct.unpack_from('<I',d,off+i*es)[0]==1]
        print(n,'PT_LOAD align',[hex(a) for a in al],'OK 16KB' if min(al)>=16384 else 'NO 16KB')
names=[n for n in z.namelist() if n.startswith('assets/')]
print(len(names),[n for n in names if n.endswith('.json')]); print([n for n in names if 'test' in n or 'tools' in n or 'shots' in n])
