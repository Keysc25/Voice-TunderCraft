import struct,sys
def parse(b):
    n=struct.unpack('>H',b[8:10])[0]; i=10; k=1; out=[]
    while k<n:
        t=b[i]
        if t==1:
            l=struct.unpack('>H',b[i+1:i+3])[0]; out.append((i,l,b[i+3:i+3+l])); i+=3+l
        elif t in (3,4): i+=5
        elif t in (5,6): i+=9; k+=1
        elif t in (7,8,16,19,20): i+=3
        elif t in (9,10,11,12,17,18): i+=5
        elif t==15: i+=4
        else: raise Exception('tag %d'%t)
        k+=1
    return out,i
if __name__=='__main__':
    import glob
    for f in sorted(glob.glob(sys.argv[1]+'/**/*.class',recursive=True)):
        if '/shadow/' in f: continue
        b=open(f,'rb').read()
        for off,l,s in parse(b)[0]:
            s=s.decode('utf-8','replace')
            if ' ' in s and len(s)>6 and not s.startswith(('L','(')) : print(f.split('simplevoicegeyser/')[-1],'|',s)
