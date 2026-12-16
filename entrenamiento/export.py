import torch,numpy as np,base64,json,sys
sys.argv=['x'];src=open('/home/claude/ocr/train.py').read()
ns={};exec(src.split("d=np.load")[0],ns);exec("import torch.nn as nn,torch.nn.functional as F,math\n"+src[src.index("class Net"):src.index("def aug")],ns)
m=ns['Net']();m.load_state_dict(torch.load('/home/claude/ocr/m2.pt'));m.eval()
buf=bytearray();meta=[]
def put(arr,dt):
    global buf
    while len(buf)%4:buf+=b'\0'
    off=len(buf);buf+=np.ascontiguousarray(arr,dt).tobytes();return off
def qlayer(w,b,kind):
    o=w.shape[0];wf=w.reshape(o,-1);sc=np.abs(wf).max(1)/127+1e-12;q=np.round(wf/sc[:,None]).clip(-127,127)
    return {'t':kind,'o':int(o),'i':int(w.shape[1]),'w':put(q,np.int8),'s':put(sc,np.float32),'b':put(b,np.float32)}
for mod in m.f:
    if isinstance(mod,torch.nn.MaxPool2d):meta.append({'t':'p'});continue
    conv,bn=mod[0],mod[1];w=conv.weight.detach().numpy();g=bn.weight.detach().numpy();be=bn.bias.detach().numpy();mu=bn.running_mean.numpy();var=bn.running_var.numpy()
    s=g/np.sqrt(var+bn.eps);meta.append(qlayer(w*s[:,None,None,None],be-mu*s,'c'))
for fc in [m.fc1,m.fc]:meta.append(qlayer(fc.weight.detach().numpy(),fc.bias.detach().numpy(),'f'))
b64=base64.b64encode(bytes(buf)).decode()
open('/home/claude/ocr/model.js','w').write('const OCRM='+json.dumps(meta,separators=(',',':'))+',OCRW="'+b64+'";\n')
print(len(b64))
# reference outputs for a few test images
d=np.load('/home/claude/ocr/ds.npz');x=torch.from_numpy(d['Xte'][:5]).float().unsqueeze(1)/255
with torch.no_grad():print(json.dumps(torch.softmax(m(x),1).argmax(1).tolist()), json.dumps(m(x)[0,:5].tolist()))
np.save('/home/claude/ocr/ref.npy',d['Xte'][:5])
