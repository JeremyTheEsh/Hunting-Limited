# The barn: old boards, rusty tin and concrete. Poly Haven photographs (CC0), washed out and brought to one brightness
import cv2,numpy as np
from where import GAME,RAW
for n,s in(('planks','weathered_plank_siding'),('tin','worn_corrugated_iron'),('concrete','concrete_wall_006')):
    c=cv2.imread(f'{RAW}/prev/{s}.jpg'); assert c is not None,s; c=c.astype(np.float32); m=c.mean(-1,keepdims=True)
    cv2.imwrite(f'{GAME}/tex/{n}.png',cv2.resize(np.uint8(np.clip((m+(c-m)*.4)*150/c.mean(),0,255)),(512,512),interpolation=cv2.INTER_AREA))
