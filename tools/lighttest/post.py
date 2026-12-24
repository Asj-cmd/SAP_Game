import numpy as np, sys, json, oidn
from scipy import ndimage
from PIL import Image
src,OUT,size=sys.argv[1],sys.argv[2],int(sys.argv[3])
z=np.load(src);px=z['px'].astype('f4');H=px.shape[0]
g=json.load(open('room.json'));d=np.fromfile('room.bin','f4').reshape(-1,12)
# coverage from the UVs themselves: texel centres well inside a triangle
import cv2
uv=z['uv'].copy();cov=np.zeros((H,H),'u1')
tri=(uv.reshape(-1,3,2)*[H,-H]+[0,H])
for t in tri: cv2.fillPoly(cov,[np.round((t-.5)*16).astype('i4')],1,shift=4)
cov=(cov>0)&(px.sum(2)>0)
K=np.ones((3,3))
def fill(im,m,rings=6):
    # grow each island outward ring by ring with the average of its neighbours, then nearest
    im=np.where(m[...,None],im,0).astype('f4').copy();m=m.copy()
    for _ in range(rings):
        w=cv2.filter2D(m.astype('f4'),-1,K,borderType=cv2.BORDER_CONSTANT);s_=cv2.filter2D(im,-1,K,borderType=cv2.BORDER_CONSTANT)
        new=(~m)&(w>0);im[new]=s_[new]/w[new][:,None];m|=new
    i=ndimage.distance_transform_edt(~m,return_distances=False,return_indices=True);return im[i[0],i[1]]
# texels buried under a skirting, frame or cabinet are black and would bleed over its edge
lum=px.mean(2);bl=cv2.blur(lum*cov,(3,3))/np.maximum(cv2.blur(cov.astype('f4'),(3,3)),1e-3)
buried=cov&(bl<.05);good=cov&~ndimage.binary_dilation(buried,K)
lab,n=ndimage.label(cov);has=np.zeros(n+1,bool);has[np.unique(lab[good])]=1
good=np.where(has[lab],good,cov)&cov
im=fill(px,good)
dv=oidn.NewDevice();oidn.CommitDevice(dv);f=oidn.NewFilter(dv,'RTLightmap');out=np.zeros_like(im);im=np.ascontiguousarray(im)
oidn.SetSharedFilterImage(f,'color',im,oidn.FORMAT_FLOAT3,H,H);oidn.SetSharedFilterImage(f,'output',out,oidn.FORMAT_FLOAT3,H,H)
oidn.CommitFilter(f);oidn.ExecuteFilter(f);print('islands',n,oidn.GetDeviceError(dv) if hasattr(oidn,'GetDeviceError') else '')
im=fill(out,good)
if size!=H: im=cv2.resize(im,(size,size),interpolation=cv2.INTER_AREA)
lmax=float(np.percentile(im,99.95));enc=np.sqrt(np.clip(im/lmax,0,1))
rng=np.random.default_rng(1);enc8=np.clip(enc*255+rng.random(enc.shape),0,255).astype('u1')
Image.fromarray(enc8).save(OUT+'_light.png')
# vertex light: average noise over shared corners
Vc=z['Vc'];vl=z['vl'];p=d[Vc]
k=np.concatenate([np.round(p[:,:3]*10),np.round(p[:,3:6]*4)],1).astype('i8')
_,inv=np.unique(k,axis=0,return_inverse=True);inv=inv.reshape(-1);c=np.bincount(inv)
vl=np.stack([np.bincount(inv,vl[:,i])/c for i in range(3)],1)[inv]
vmax=float(vl.max())
# groups -> arrays
G=[];blob=b''
def add(name,a):
    global blob
    G[-1][name]=[len(blob),a.nbytes];blob+=a.tobytes()
for rows,corn,extra,kind in ((z['Lm'],z['Lc'],z['uv'],'L'),(z['Vm'],Vc,vl,'V')):
    cm=np.repeat(rows,3)
    keys=[json.dumps([g[i][q] for q in ('mat','tex','albedo','tri','scale','offset1','vc','cull','transparency')]) for i in range(len(g))]
    for key in dict.fromkeys(keys[i] for i in sorted(set(rows))):
        m=np.isin(cm,[i for i in range(len(g)) if keys[i]==key])
        a=d[corn[m]];e=extra[m]
        full=np.concatenate([a,e],1).astype('f4')
        full=full.reshape(-1,3,full.shape[1])[:,::-1].reshape(-1,full.shape[1]) # godot winds clockwise
        u,inv=np.unique(np.round(full,4),axis=0,return_inverse=True);inv=inv.reshape(-1)
        i0=[i for i in rows if keys[i]==key][0];G.append({'kind':kind,'verts':len(u),'tris':len(inv)//3,**{q:g[i0][q] for q in ('mat','tex','albedo','tri','scale','offset1','vc','vc_srgb','cull','transparency')}})
        nn=u[:,3:6]/np.maximum(np.linalg.norm(u[:,3:6],axis=1,keepdims=True),1e-6)
        add('pos',u[:,:3].astype('<f4'));add('nor',nn.astype('<f4'));add('uv',u[:,6:8].astype('<f4'))
        col=u[:,8:12].copy()
        if not G[-1]['vc']: col[:]=1
        elif G[-1]['vc_srgb']: col[:,:3]=col[:,:3]**2.2
        add('col',col.astype('<f4'))
        if kind=='L': w=u[:,12:14].copy();w[:,1]=1-w[:,1];add('uv2',w.astype('<f4'))
        else: add('lit',np.concatenate([u[:,12:15]/vmax,np.ones((len(u),1))],1).astype('<f4'))
        add('idx',inv.astype('<i4'))
open(OUT+'.bin','wb').write(blob);json.dump({'lmax':lmax,'vmax':vmax,'groups':G},open(OUT+'.json','w'))
print('lmax',lmax,'vmax',vmax,'mean',im[cov if size==H else slice(None)].mean(),len(G),'groups',len(blob)//1024,'KB')
