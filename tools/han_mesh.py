"""Build reusable Han market modules. Run from the project root with Python 3 + numpy."""
from math import sin, cos, pi, sqrt, tau
from random import choice, uniform as rand, seed
import json, struct, numpy as np
from collections import defaultdict
seed(191)
doc=dict(asset={"version":"2.0"},scene=0,scenes=[dict(nodes=[])],nodes=[],meshes=[],materials=[],accessors=[],bufferViews=[])
data=bytearray()
materials={}
parts=defaultdict(lambda:[[],[]])
def store(a,t):
    idx=len(doc['accessors'])
    doc['bufferViews'].append(dict(buffer=0,byteOffset=len(data),byteLength=a.nbytes))
    data.extend(a.tobytes())
    d=dict(bufferView=idx,componentType=5126 if a.dtype==np.float32 else 5125,count=len(a),type=t)
    if t=='VEC3': d.update(min=a.min(0).tolist(),max=a.max(0).tolist())
    doc['accessors'].append(d)
    return idx
def finish(name):
    primitives=[]
    for m,(v,i) in parts.items():
        if m not in materials:
            materials[m]=len(materials)
            doc['materials'].append(dict(name=m,doubleSided=True))
        a=np.array(v,'f')
        attr=dict(POSITION=store(a[:,:3],'VEC3'),NORMAL=store(a[:,3:6],'VEC3'),TEXCOORD_0=store(a[:,6:8],'VEC2'),COLOR_0=store(a[:,8:11]**2.2,'VEC3'))
        primitives.append(dict(attributes=attr,indices=store(np.array(i,'I'),'SCALAR'),material=materials[m]))
    n=len(doc['meshes'])
    doc['meshes'].append(dict(name=name,primitives=primitives))
    doc['scenes'][0]['nodes'].append(n)
    doc['nodes'].append(dict(name=name,mesh=n))
    parts.clear()
def save(path='luoyang/market.glb'):
    doc['buffers']=[dict(byteLength=len(data))]
    s=json.dumps(doc).encode()
    s+=b' '*(-len(s)%4)
    with open(path,'wb') as f:
        f.write(struct.pack('<4sIII4s',b'glTF',2,len(s)+len(data)+28,len(s),b'JSON')+s+struct.pack('<I4s',len(data),b'BIN\0')+data)
def add(a,b): return (a[0]+b[0],a[1]+b[1],a[2]+b[2])
def sub(a,b): return (a[0]-b[0],a[1]-b[1],a[2]-b[2])
def mul(a,x): return (a[0]*x,a[1]*x,a[2]*x)
def cross(a,b): return a[1]*b[2]-b[1]*a[2],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]
def length(a): return sqrt(sum(t*t for t in a))
def unit(a): return mul(a,1/max(.000001,length(a)))
def tint(c,s=1):
    if isinstance(c,str): c=tuple(i/255 for i in bytes.fromhex(c))
    return tuple(min(1,x*s) for x in c)
X,Y,Z=(1,0,0),(0,1,0),(0,0,1)
red='973e29'; lacquer='672819'; ebony='301d19'; wood='875535'; oak='503327'; gold='dca955'; jade='2c5855'; tile='46505a'; stone='77736f'
def face(a,b,c,d,col,m='wood',uv=None,n=None):
    v,i=parts[m]; k=len(v); col=tint(col)
    n=n or unit(cross(sub(b,a),sub(d,a)))
    if uv is None:
        w,h=length(sub(b,a))*.7,length(sub(d,a))*.7
        uv=[(0,0),(w,0),(w,h),(0,h)] if h>=w or m!='wood' else [(0,0),(0,w),(h,w),(h,0)]
    v.extend(p+n+t+col for p,t in zip((a,b,c,d),uv))
    i.extend([k,k+1,k+2,k,k+2,k+3])
def block(o,u,v,w,col,m):
    for a,b,c in [(u,v,w),(w,u,v),(v,w,u)]:
        for j in [-1,1]:
            p=add(o,mul(c,j*.5)); r=mul(a,j*.5); s=mul(b,.5)
            face(sub(sub(p,r),s),sub(add(p,r),s),add(add(p,r),s),add(sub(p,r),s),col,m)
def box(x,y,z,w,h,d,c,m='wood'): block((x,y,z),(w,0,0),(0,h,0),(0,0,d),c,m)
def axis(a,b):
    w=sub(b,a); u=unit(cross(Y if abs(unit(w)[1])<.94 else Z,w))
    return u,cross(unit(w),u),w
def beam(a,b,r,c,h=None,m='wood'):
    u,v,w=axis(a,b); block(mul(add(a,b),.5),mul(u,r),mul(v,h or r),w,c,m)
def rod(a,b,r,c,m='wood',n=8,r2=None):
    u,v,w=axis(a,b)
    if r2==None: r2=r
    def p(t): return add(mul(u,cos(t*tau/n)),mul(v,sin(t*tau/n)))
    for j in range(n):
        q,t=p(j),p(j+1)
        face(add(a,mul(q,r)),add(a,mul(t,r)),add(b,mul(t,r2)),add(b,mul(q,r2)),c,m)
        if j%2==0 and r2>.014:
            face(b,add(b,mul(q,r2)),add(b,mul(t,r2)),add(b,mul(p(j+2),r2)),c,m,n=unit(w))
def lathe(x,y,z,rings,c,m='plain',n=16,fold=0):
    v,i=parts[m]; start=len(v)
    for l,row in enumerate(rings):
        h,r,d,*off=row; dz,dx=(off+[0,0])[:2]
        below=rings[max(0,l-1)]; above=rings[min(len(rings)-1,l+1)]
        for j in range(n+1):
            a=j*tau/n; f=1+fold*sin(a*8+.8*h)
            normal=unit((sin(a)*(above[0]-below[0]),below[1]-above[1],cos(a)*(above[0]-below[0])))
            p=(x+dx+r*sin(a)*f,y+h,z+dz+d*cos(a)*f)
            v.append(p+normal+(j/n,h)+tint(c,1+fold*sin(a*8+.8*h)*2))
            if l*j:
                k=len(v)-1;i.extend([k-n-2,k-n-1,k,k-n-2,k,k-1])
def ball(x,y,z,w,h,d,c,m='plain',n=10):
    lathe(x,y,z,[(h*sin(a*pi/6),w*cos(a*pi/6),d*cos(a*pi/6)) for a in range(-3,4)],c,m,n)
def jar(x,y,z,r,h,c,basket=False):
    profile=[(0,.65),(.12,.8),(.63,1),(.8,.94),(.97,.53),(1,.59),(1,.44),(.8,.47)]
    if basket: profile=[(0,.75),(.94,1),(1,1.02),(1,.93),(.08,.7)]
    lathe(x,y,z,[(a*h,b*r,b*r) for a,b in profile],c,'wood' if basket else 'pot')
    for a in ([.12,.26,.4,.54,.68,.82,.95] if basket else [.68,.74,.97]):
        s=r*(.82+a*.22 if basket else (.6 if a>.9 else 1))
        lathe(x,y+a*h,z,[(0,s,s),(.012,s,s)],tint(c,.64 if basket else 1.42))
