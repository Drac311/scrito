import numpy as np,cv2,random,glob,os
from PIL import Image,ImageDraw,ImageFont
exec(open('/home/claude/ocr/prep.py').read().split("R=random.Random(1)")[0].split("Xtr=imgs")[0])  # imports + norm helpers
def norm(a):
    ys,xs=np.where(a>.1)
    if len(xs)==0:return None
    a=a[ys.min():ys.max()+1,xs.min():xs.max()+1];h,w=a.shape;k=24/max(h,w)
    nw,nh=max(1,round(w*k)),max(1,round(h*k));r=cv2.resize(a,(nw,nh),interpolation=cv2.INTER_AREA)
    out=np.zeros((28,28),np.float32);x0=(28-nw)//2;y0=(28-nh)//2;out[y0:y0+nh,x0:x0+nw]=r
    out=cv2.GaussianBlur(out,(3,3),.8);m=out.max()
    return (np.clip(out/m,0,1)*255).astype(np.uint8) if m>0 else None
MAP={}
for i,c in enumerate("0123456789"):MAP[c]=i
for i,c in enumerate("ABCDEFGHIJKLMNOPQRSTUVWXYZ"):MAP[c]=10+i
for i,c in enumerate("abdefghnqrt"):MAP[c]=36+i
for c in "cijklmopsuvwxyz":MAP[c]=MAP[c.upper()]
R=random.Random(7)
def photo(a):
    """simula la extracción de la app: desenfoque + umbral suave"""
    a=cv2.GaussianBlur(a,(0,0),R.uniform(.6,1.6))*R.uniform(.55,1.0)
    lo=R.uniform(.06,.16);hi=lo+R.uniform(.2,.4);t=np.clip((a-lo)/(hi-lo),0,1);return t*t*(3-2*t)
def render(font,ch):
    sz=R.randint(70,110);f=ImageFont.truetype(font,sz);im=Image.new('L',(sz*3,sz*3),0);d=ImageDraw.Draw(im)
    sw=R.choice([0,0,0,1,2,3]);d.text((sz*.7,sz*.5),ch,fill=255,font=f,stroke_width=sw,stroke_fill=255)
    a=np.asarray(im).astype(np.float32)/255
    if a.max()==0:return None
    H,W=a.shape;ang=R.uniform(-12,12);sh=R.uniform(-.3,.3);M=cv2.getRotationMatrix2D((W/2,H/2),ang,R.uniform(.85,1.1));M[0,1]+=sh;M[0,2]-=sh*H/2
    a=cv2.warpAffine(a,M,(W,H))
    if R.random()<.3:a=cv2.erode(a,np.ones((2,2),np.uint8))
    return norm(photo(a))
fonts=sorted(glob.glob('/tmp/hf/ttf/*.ttf'))
chars=list(MAP.keys());X=[];Y=[]
for fp in fonts:
    for ch in chars:
        for v in range(12 if ch.islower() or ch.isdigit() else 8):
            r=render(fp,ch)
            if r is not None and (r>60).mean()>.02:X.append(r);Y.append(MAP[ch])
X=np.stack(X);Y=np.array(Y,np.uint8);print(X.shape)
np.savez('/home/claude/ocr/fonts.npz',X=X,Y=Y)
Image.fromarray(np.concatenate([np.concatenate(list(X[R.sample(range(len(X)),20)]),1) for i in range(5)],0)).resize((560*2,140*2)).save('/tmp/fonts.png')
