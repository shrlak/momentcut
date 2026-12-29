import sys, glob, os, hashlib
from PIL import Image, ImageChops
d='/tmp/react-rw/parity-extras'
for f in sorted(glob.glob(d+'/*-live.*')):
    k=os.path.basename(f).rsplit('-live',1)[0]; ext=f.rsplit('.',1)[1]; g=f.replace('-live.','-next.')
    if not os.path.exists(g): print(k,'MISSING next'); continue
    if ext=='gif':
        a=open(f,'rb').read(); b=open(g,'rb').read()
        print(k, 'gif bytes', len(a), len(b), 'IDENTICAL' if a==b else 'DIFF')
        if a!=b:
            A=Image.open(f); B=Image.open(g); n=0; tot=0
            try:
                while True:
                    da=ImageChops.difference(A.convert('RGB'),B.convert('RGB')); bb=da.getbbox(); tot+= (0 if bb is None else sum(1 for p in da.getdata() if p!=(0,0,0))); n+=1; A.seek(A.tell()+1); B.seek(B.tell()+1)
            except EOFError: pass
            print('  frames',n,'diff px',tot)
        continue
    A=Image.open(f).convert('RGBA'); B=Image.open(g).convert('RGBA')
    if A.size!=B.size: print(k,'SIZE',A.size,B.size); continue
    da=ImageChops.difference(A,B); n=sum(1 for p in da.getdata() if p!=(0,0,0,0)); print(k, A.size, 'diff px', n)
