import numpy as np,torch,torch.nn as nn,torch.nn.functional as F,time,math,sys
torch.set_num_threads(2);torch.manual_seed(0)
d=np.load('/home/claude/ocr/ds.npz')
fo=np.load('/home/claude/ocr/fonts.npz');nf=len(fo['X']);ft=nf*9//10
Xtr=np.concatenate([d['Xtr'],d['Ntr'],fo['X'][:ft],fo['X'][:ft],fo['X'][:ft]]);ytr=np.concatenate([d['ytr'],np.full(len(d['Ntr']),47,np.uint8),fo['Y'][:ft],fo['Y'][:ft],fo['Y'][:ft]])
Xte=np.concatenate([d['Xte'],d['Nte'],fo['X'][ft:]]);yte=np.concatenate([d['yte'],np.full(len(d['Nte']),47,np.uint8),fo['Y'][ft:]])
Xtr=torch.from_numpy(Xtr);ytr=torch.from_numpy(ytr.astype(np.int64));Xte=torch.from_numpy(Xte);yte=torch.from_numpy(yte.astype(np.int64))
class Net(nn.Module):
    def __init__(s):
        super().__init__()
        def cb(i,o):return nn.Sequential(nn.Conv2d(i,o,3,padding=1,bias=False),nn.BatchNorm2d(o),nn.ReLU())
        s.f=nn.Sequential(cb(1,16),cb(16,32),nn.MaxPool2d(2),cb(32,64),nn.MaxPool2d(2),cb(64,96),cb(96,128))
        s.fc1=nn.Linear(128,128);s.fc=nn.Linear(128,48);s.dp=nn.Dropout(.2)
    def forward(s,x):
        x=s.f(x);x=x.amax((2,3))*.5+x.mean((2,3))*.5;return s.fc(s.dp(F.relu(s.fc1(x))))
def aug(x):
    B=x.shape[0];x=x.float()/255;x=x.unsqueeze(1)
    a=(torch.rand(B)-.5)*2*math.radians(14);sh=(torch.rand(B)-.5)*.5;sx=.82+torch.rand(B)*.3;sy=sx*(.88+torch.rand(B)*.24)
    tx=(torch.rand(B)-.5)*.16;ty=(torch.rand(B)-.5)*.16
    c,s_=torch.cos(a),torch.sin(a)
    th=torch.zeros(B,2,3);th[:,0,0]=c/sx;th[:,0,1]=(-s_+sh)/sx;th[:,1,0]=s_/sy;th[:,1,1]=c/sy;th[:,0,2]=tx;th[:,1,2]=ty
    g=F.affine_grid(th,x.shape,align_corners=False);x=F.grid_sample(x,g,align_corners=False)
    r=torch.rand(B,1,1,1);dil=F.max_pool2d(x,3,1,1);ero=-F.max_pool2d(-x,2,1,0);ero=F.pad(ero,(0,1,0,1))
    x=torch.where(r<.25,dil,torch.where(r>.88,ero,x))
    x=x*(.7+.3*torch.rand(B,1,1,1))+torch.randn_like(x)*.04*torch.rand(B,1,1,1)
    return x.clamp(0,1)
m=Net();import os
if os.environ.get('INIT'):m.load_state_dict(torch.load(os.environ['INIT']))
EP=int(sys.argv[1]) if len(sys.argv)>1 else 3;BS=512;steps=EP*(len(Xtr)//BS)
LR=float(os.environ.get('LR','3e-3'));opt=torch.optim.AdamW(m.parameters(),LR,weight_decay=1e-4);sch=torch.optim.lr_scheduler.OneCycleLR(opt,LR,total_steps=steps,pct_start=.15)
print('params',sum(p.numel() for p in m.parameters()))
def evaluate():
    m.eval();ok=0;okn=0;nn_=0
    with torch.no_grad():
        for i in range(0,len(Xte),2048):
            p=m(Xte[i:i+2048].float().unsqueeze(1)/255).argmax(1);y=yte[i:i+2048];ok+=(p==y).sum().item()
    m.train();return ok/len(Xte)
t0=time.time();st=0
for ep in range(EP):
    perm=torch.randperm(len(Xtr))
    for i in range(0,len(Xtr)-BS+1,BS):
        idx=perm[i:i+BS];x=aug(Xtr[idx]);y=ytr[idx]
        loss=F.cross_entropy(m(x),y,label_smoothing=.05);opt.zero_grad();loss.backward();opt.step();sch.step();st+=1
        if st%300==0:print(f'ep{ep} step{st}/{steps} loss {loss.item():.3f} {time.time()-t0:.0f}s',flush=True)
    print('epoch',ep,'acc',evaluate(),f'{time.time()-t0:.0f}s',flush=True);torch.save(m.state_dict(),os.environ.get('OUT','/home/claude/ocr/m.pt'))
