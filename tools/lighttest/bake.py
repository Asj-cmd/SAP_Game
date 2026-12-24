import bpy, json, sys, time, numpy as np, os
from scipy import ndimage
LM=int(sys.argv[1]); SPP=int(sys.argv[2]); OUT=sys.argv[3]
FILL=float(sys.argv[4]) if len(sys.argv)>4 else 230
from PIL import Image
g=json.load(open('room.json'));d=np.fromfile('room.bin','f4').reshape(-1,12).astype('f8')
O=np.array([1410.,300.,1410.])
def P(v): v=(v-O)*.01; return np.stack([v[:,0],-v[:,2],v[:,1]],1)
def N(v): return np.stack([v[:,0],-v[:,2],v[:,1]],1)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.device='CPU'
sc.cycles.use_denoising=False; sc.cycles.max_bounces=6; sc.cycles.diffuse_bounces=5
srgb=lambda c: np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
LMAP={'white_paint','pale_stone_tile','plaster','fridge_steel','light_oak','dressing_paint','charcoal_paint','Hobs','dressing_cloth'}
def lm(r): return r['mat'] in LMAP or r['mat'].startswith('white_stone')
def flat(r):
    c=srgb(np.array(r.get('albedo',[.7]*3)[:3],'f8'))
    if r.get('tex'):
        im=np.asarray(Image.open('/home/claude/sapg/godot/'+r['tex'][6:]).convert('RGB').resize((64,64)),'f8')/255
        c=c*srgb(im).reshape(-1,3).mean(0)
    return np.clip(c,0.01,.9)
objs={}
for kind in ('L','V'):
    rows=[(i,r) for i,r in enumerate(g) if kind=='V' or lm(r)]
    pos=[];src=[];mid=[];mats=[]
    me=bpy.data.meshes.new(kind)
    for m,(i,r) in enumerate(rows):
        s=r['offset']//48; n=r['tris']*3
        t3=d[s:s+n,:3].reshape(-1,3,3);ar=np.linalg.norm(np.cross(t3[:,1]-t3[:,0],t3[:,2]-t3[:,0]),axis=1)/2
        big=(ar>120)|r['node'].startswith('shell') if lm(r) else np.zeros(len(ar),bool)
        if r['mat'] in('fridge_steel','dressing_paint'): big=ar>400
        ids=(np.arange(s,s+n).reshape(-1,3)[big==(kind=='L')]).reshape(-1)
        pos.append(P(d[ids,:3]));src.append(ids);mid+= [m]*(len(ids)//3)
        mt=bpy.data.materials.new(f'{i}');mt.use_nodes=True
        b=mt.node_tree.nodes['Principled BSDF'];c=flat(r)
        if r['mat']=='plaster': c=np.array([.78,.73,.63])
        b.inputs['Base Color'].default_value=(*c,1);b.inputs['Roughness'].default_value=.9
        b.inputs['Specular IOR Level'].default_value=.1
        me.materials.append(mt)
    pos=np.concatenate(pos);src=np.concatenate(src)
    # weld for unwrapping, per material row so islands stay separate
    row=np.repeat(np.array(mid),3)
    key=np.concatenate([np.round(pos*1000).astype('i8'),row[:,None]],1)
    u,first,inv=np.unique(key,axis=0,return_index=True,return_inverse=True);inv=inv.reshape(-1)
    f=inv.reshape(-1,3); ok=(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,0]!=f[:,2])
    # normals decide the winding
    fl=f.copy();gn=np.cross(pos[first][f[:,1]]-pos[first][f[:,0]],pos[first][f[:,2]]-pos[first][f[:,0]])
    vn=N(d[src,3:6]).reshape(-1,3,3).sum(1);flip=(gn*vn).sum(1)<0
    fl[flip]=fl[flip][:,[0,2,1]]
    # drop duplicates
    _,uq=np.unique(np.sort(fl,1),axis=0,return_index=True);kp=np.zeros(len(fl),bool);kp[uq]=1;kp&=ok
    order=np.where(flip[:,None],[[0,2,1]],[[0,1,2]])
    corner=(np.arange(len(fl))[:,None]*3+order)[kp].reshape(-1)
    me.from_pydata(pos[first].tolist(),[],fl[kp].tolist());me.update()
    me.polygons.foreach_set('material_index',np.array(mid,'i4')[kp])
    me.polygons.foreach_set('use_smooth',np.ones(kp.sum(),bool))
    nn=N(d[src,3:6]);nn/=np.maximum(np.linalg.norm(nn,axis=1,keepdims=True),1e-6)
    me.normals_split_custom_set(nn[corner].tolist())
    assert len(me.polygons)==kp.sum()
    ob=bpy.data.objects.new(kind,me);sc.collection.objects.link(ob)
    objs[kind]=(ob,rows,src[corner],np.array(mid)[kp])
    print(kind,len(me.polygons),'dropped',(~kp).sum())
# doors shut
def quad(vs):
    me=bpy.data.meshes.new('q');me.from_pydata(vs,[],[(0,1,2,3)]);ob=bpy.data.objects.new('q',me);sc.collection.objects.link(ob)
    mt=bpy.data.materials.new('door');mt.use_nodes=True;mt.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.7,.68,.63,1);me.materials.append(mt)
a,b=3.8,6.2
quad([(-.1,-a,0),(-.1,-b,0),(-.1,-b,2.4),(-.1,-a,2.4)])
quad([(a,.1,0),(b,.1,0),(b,.1,2.4),(a,.1,2.4)])
def light(kind,loc,e,col,**k):
    l=bpy.data.lights.new('l',kind);l.energy=e;l.color=col
    for a_,v in k.items(): setattr(l,a_,v)
    o=bpy.data.objects.new('l',l);o.location=loc;sc.collection.objects.link(o);return o
from mathutils import Vector
light('POINT',(5,-5,2.5),70,(1,.90,.78),shadow_soft_size=.25)
light('AREA',(5,-5,3.12),FILL,(1,.965,.90),size=8.5)
o=light('AREA',(10.5,-5,1.25),160,(.84,.92,1),shape='RECTANGLE',size=2.3,size_y=2.3);o.rotation_euler=Vector((-1,0,0)).to_track_quat('-Z','Y').to_euler()
o=light('SUN',(20,-5,10),4.5,(1,.93,.80),angle=.03);o.rotation_euler=Vector((-1,.42,-.62)).to_track_quat('-Z','Y').to_euler()
w=bpy.data.worlds.new('w');sc.world=w;w.use_nodes=True;w.node_tree.nodes['Background'].inputs[0].default_value=(.7,.85,1,1);w.node_tree.nodes['Background'].inputs[1].default_value=1.2
def sel(ob):
    bpy.ops.object.select_all(action='DESELECT');ob.select_set(True);bpy.context.view_layer.objects.active=ob
L,Lr,Lc,Lm=objs['L'];V,Vr,Vc,Vm=objs['V']
sel(L);L.data.uv_layers.new(name='lm')
bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=np.radians(50),island_margin=4/LM,area_weight=0,correct_aspect=True,scale_to_bounds=False)
bpy.ops.object.mode_set(mode='OBJECT')
im=bpy.data.images.new('lm',LM,LM,alpha=False,float_buffer=True);im.colorspace_settings.name='Non-Color'
for mt in L.data.materials:
    n=mt.node_tree.nodes.new('ShaderNodeTexImage');n.image=im;mt.node_tree.nodes.active=n
sc.cycles.samples=SPP
bk=sc.render.bake;bk.use_pass_direct=True;bk.use_pass_indirect=True;bk.use_pass_color=False;bk.margin=0
t=time.time();bpy.ops.object.bake(type='DIFFUSE',pass_filter={'DIRECT','INDIRECT'},margin=0,use_clear=True);print('lm bake',round(time.time()-t))
px=np.array(im.pixels[:],'f4').reshape(LM,LM,4)[:,:,:3][::-1].copy()
uv=np.zeros(len(L.data.loops)*2,'f4');L.data.uv_layers['lm'].data.foreach_get('uv',uv);uv=uv.reshape(-1,2)
sel(V);ca=V.data.color_attributes.new('lit','FLOAT_COLOR','CORNER');V.data.color_attributes.active_color=ca
sc.cycles.samples=max(96,SPP);bk.target='VERTEX_COLORS'
t=time.time();bpy.ops.object.bake(type='DIFFUSE',pass_filter={'DIRECT','INDIRECT'},target='VERTEX_COLORS');print('v bake',round(time.time()-t))
vl=np.zeros(len(V.data.loops)*4,'f4');ca.data.foreach_get('color',vl);vl=vl.reshape(-1,4)[:,:3]
np.savez(OUT,px=px,uv=uv,vl=vl,Lc=Lc,Lm=np.array([Lr[m][0] for m in Lm]),Vc=Vc,Vm=np.array([Vr[m][0] for m in Vm]))
print('range',np.percentile(px,[50,90,99,99.9]),vl.mean(),vl.max())
