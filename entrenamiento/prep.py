import gzip,numpy as np,cv2,random
D='/home/claude/ocr/data/gzip/'
def L(p,h):
    with gzip.open(D+p) as f: return np.frombuffer(f.read(),np.uint8,offset=h)
def imgs(n):return L(n,16).reshape(-1,28,28).transpose(0,2,1).copy()
Xtr=imgs('emnist-bymerge-train-images-idx3-ubyte.gz');ytr=L('emnist-bymerge-train-labels-idx1-ubyte.gz',8)
Xte=imgs('emnist-bymerge-test-images-idx3-ubyte.gz');yte=L('emnist-bymerge-test-labels-idx1-ubyte.gz',8)
def norm(a):
    """a: float32 ink alpha (0..1), any size -> 28x28 uint8 like EMNIST"""
    ys,xs=np.where(a>.1)
    if len(xs)==0:return None
    a=a[ys.min():ys.max()+1,xs.min():xs.max()+1];h,w=a.shape;k=24/max(h,w)
    nw,nh=max(1,round(w*k)),max(1,round(h*k))
    r=cv2.resize(a,(nw,nh),interpolation=cv2.INTER_AREA)
    out=np.zeros((28,28),np.float32);x0=(28-nw)//2;y0=(28-nh)//2;out[y0:y0+nh,x0:x0+nw]=r
    out=cv2.GaussianBlur(out,(3,3),.8)
    m=out.max()
    return (np.clip(out/m,0,1)*255).astype(np.uint8) if m>0 else None
R=random.Random(1)
def canvas():return np.zeros((96,96),np.float32)
def thick():return R.randint(2,7)
def neg():
    c=canvas();t=R.random();th=thick()
    if t<.16: # horizontal or diagonal line (not vertical: looks like l/1)
        ang=R.choice([R.uniform(-.25,.25),R.uniform(.75,1.1),R.uniform(-1.1,-.75)]);L_=R.uniform(40,90);cx,cy=48,48
        dx,dy=np.cos(ang)*L_/2,np.sin(ang)*L_/2;cv2.line(c,(int(cx-dx),int(cy-dy)),(int(cx+dx),int(cy+dy)),1,th,cv2.LINE_AA)
    elif t<.28: # grid patch
        s=R.randint(14,30);o=R.randint(0,s)
        for v in range(o,96,s):
            if R.random()<.9:cv2.line(c,(v,0),(v,95),1,R.randint(1,3),cv2.LINE_AA)
            if R.random()<.9:cv2.line(c,(0,v),(95,v),1,R.randint(1,3),cv2.LINE_AA)
    elif t<.36: # rectangle / box
        x0,y0=R.randint(5,30),R.randint(5,30);x1,y1=R.randint(60,90),R.randint(60,90);cv2.rectangle(c,(x0,y0),(x1,y1),1,th,cv2.LINE_AA)
        if R.random()<.5:cv2.line(c,(x0,(y0+y1)//2),(x1,(y0+y1)//2),1,th,cv2.LINE_AA)
    elif t<.48: # scribble / hatch
        n=R.randint(7,14);pts=np.array([[R.randint(10,86),R.randint(10,86)] for _ in range(n)],np.int32);cv2.polylines(c,[pts],False,1,th,cv2.LINE_AA)
    elif t<.56: # filled blob / smudge
        for _ in range(R.randint(1,4)):cv2.ellipse(c,(R.randint(30,66),R.randint(30,66)),(R.randint(8,30),R.randint(8,30)),R.uniform(0,180),0,360,R.uniform(.5,1),-1,cv2.LINE_AA)
    elif t<.66: # speckles / dots
        for _ in range(R.randint(3,25)):cv2.circle(c,(R.randint(5,90),R.randint(5,90)),R.randint(1,4),1,-1,cv2.LINE_AA)
    elif t<.72: # star / asterisk / hash
        for k in range(R.randint(3,6)):
            a=k*np.pi/R.randint(3,6)+R.uniform(-.1,.1);cv2.line(c,(int(48-35*np.cos(a)),int(48-35*np.sin(a))),(int(48+35*np.cos(a)),int(48+35*np.sin(a))),1,th,cv2.LINE_AA)
    elif t<.88: # two letters side by side
        i,j=R.randrange(len(Xtr)),R.randrange(len(Xtr));a=Xtr[i].astype(np.float32)/255;b=Xtr[j].astype(np.float32)/255;ov=R.randint(0,6)
        c=np.zeros((28,56-ov),np.float32);c[:,:28]=a;c[:,28-ov:]=np.maximum(c[:,28-ov:],b)
    else: # zigzag / wave
        xs=np.linspace(8,88,R.randint(6,14));ys=48+np.array([(-1)**k*R.uniform(8,30) for k in range(len(xs))]);cv2.polylines(c,[np.stack([xs,ys],1).astype(np.int32)],False,1,th,cv2.LINE_AA)
    if R.random()<.7:
        c=cv2.GaussianBlur(c,(0,0),R.uniform(.6,1.6))*R.uniform(.55,1.0);lo=R.uniform(.06,.16);hi=lo+R.uniform(.2,.4);t=np.clip((c-lo)/(hi-lo),0,1);c=t*t*(3-2*t)
    return norm(c)
N=[];
while len(N)<70000:
    v=neg()
    if v is not None and (v>60).mean()>.03:N.append(v)
N=np.stack(N);perm=np.random.RandomState(0).permutation(len(N));N=N[perm]
np.savez('/home/claude/ocr/ds.npz',Xtr=Xtr,ytr=ytr,Xte=Xte,yte=yte,Ntr=N[:62000],Nte=N[62000:])
from PIL import Image
Image.fromarray(np.concatenate([np.concatenate(list(N[i*20:(i+1)*20]),1) for i in range(5)],0)).resize((560*2,140*2)).save('/tmp/neg.png')
print(Xtr.shape,N.shape)
