import os,sys; sys.path.insert(0,os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); from where import HERE
src=open(HERE+'/scan.py',encoding='utf8').read(); src=src[:src.index("tex('shrub_02'")]; exec(src)
tex('fern_02','fern',.55,1.0,(1.25,.92,.55),'Alpha') 
import cv2
a=pack('fern_02',.45,'n'); [add(f'fern{k}_n',a[x],scale=1.55) for k,x in enumerate(sorted(a))]
a=pack('dry_branches_medium_01',.30,'n'); [add(f'limb{k}_n',a[x],.02,scale=2.3) for k,x in enumerate(sorted(a))]
open(D+'scan2.bin','wb').write(blob); json.dump(meta,open(D+'scan2.json','w')); print(len(blob)/1e6,'MB')
