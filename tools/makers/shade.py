# how much each square metre of woods stands in the sun's way, in four storeys. Written as half floats, RGBA, for scenery.gd to march through
import json,gzip,numpy as np
from where import GAME
G=GAME+'/'; v=json.load(open(G+'data/veg.json')); rad=v['_rad']; far=v['_far']['of']
# family: storey (1 high evergreen crown, 2 bare crown, 3 low), how dense per metre, crown radius as a part of its width
CROWN={'pine':(1,.060,.40),'oak':(2,.024,.42),'cyp':(2,.026,.42),'slim':(2,.022,.40),'pole':(2,.16,.42),'snag':(2,.03,.4),'holly':(3,.80,.42),'ypine':(3,.55,.42),'gum':(3,.16,.42)}
for m in ['farm','pocomoke']:
    j=json.load(open(G+f'data/{m}.json')); S=j['size']; N=1024; px=S/N
    d=np.frombuffer(gzip.decompress(open(G+f'data/{m}_p.bin','rb').read()),'u1').reshape(-1,6); xz=d[:,:4].copy().view('<i2')/50.; s=.2+d[:,4]*.01; g=np.array(j['groups']).reshape(-1,5)
    o=np.zeros((N,N,4),'f8'); ang=np.linspace(0,2*np.pi,12,False)
    for i,nm in enumerate(j['names']):
        q=g[g[:,0]==i]
        if nm not in far or not len(q): continue
        idx=np.concatenate([np.arange(a,a+n) for _,_,_,a,n in q]); fam=nm.rstrip('0123456789'); ch,den,cr=CROWN[fam]; p=(xz[idx]+S/2)/px-.5; sc=s[idx]
        def put(c,X,Y,w):      # spread over the four nearest squares
            x0=np.floor(X).astype(int); y0=np.floor(Y).astype(int); fx=X-x0; fy=Y-y0
            for a,b,k in [(0,0,(1-fx)*(1-fy)),(1,0,fx*(1-fy)),(0,1,(1-fx)*fy),(1,1,fx*fy)]:
                xx=x0+a; yy=y0+b; ok=(xx>=0)&(yy>=0)&(xx<N)&(yy<N); np.add.at(o[...,c],(yy[ok],xx[ok]),(w*k)[ok])
        r=rad.get(nm,0)*sc
        if rad.get(nm,0)>.06: put(0,p[:,0],p[:,1],2*r*(.6 if fam=='slim' else 1)/px**2)
        R=cr*far[nm][1]*sc/px; n=48; k=np.arange(n)+.5; rr=np.sqrt(k/n); th=k*2.39996; rng=np.random.default_rng(i)
        lump=rng.uniform(.55,1.45,(len(idx),n)); edge=1-.45*rr; edge/=edge.mean(); W=den*np.pi*R**2/n      # sums to the crown's area
        for a in range(n): put(ch,p[:,0]+np.cos(th[a])*rr[a]*R,p[:,1]+np.sin(th[a])*rr[a]*R,W*edge[a]*lump[:,a])
    o=np.minimum(o,[4,.5,.5,2.5]); print(m,'mean',o.mean((0,1)).round(4),'max',o.max((0,1)).round(2)); raw=(o.astype('<f2').view('<u2')+16&0xFFE0).astype('<u2').tobytes()
    open(G+f'data/{m}_s.bin','wb').write(gzip.compress(raw,9)); import os; print(os.path.getsize(G+f'data/{m}_s.bin'))
