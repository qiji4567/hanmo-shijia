import numpy as np
from collections import defaultdict
from pathlib import Path
def load(src,filename="base.obj"):
 g="mesh"; v=[]; vt=[]; groups=defaultdict(list)
 for row in open(src/filename):
    a=row.split()
    if not a:continue
    if a[0]=='g': g=a[1]
    if a[0]=='v': v.append([float(t) for t in a[1:]])
    if a[0]=='vt':vt.append([float(t) for t in a[1:]])
    if a[0]=='f':groups[g].append([[int(t)-1 for t in f.split('/')[:2]] for f in a[1:]])
 return np.array(v),np.array(vt),{k:np.array(g) for k,g in groups.items()}
def form(src,base,name):
 v=base.copy()
 a=np.loadtxt(src/(name+'.target'))
 v[a[:,0].astype(int)]+=a[:,1:]
 return v
from han_mesh import *
import sys
from math import exp
# MakeHuman system assets: see THIRD_PARTY.md for the CC0 source files.
src=Path(sys.argv[1])
base,uv,groups=load(src)
_,eyes_uv,eyes_groups=load(src,'eyes/high-poly/high-poly.obj')
weights=np.loadtxt((src/'eyes/high-poly/high-poly.mhclo').read_text().split('verts 0\n')[1].splitlines())
def emit_surface(pos,tex,faces,m):
    v,i=parts[m]
    a=faces[:,:,0]
    p=pos[a]
    flat=np.cross(p[:,1]-p[:,0],p[:,3]-p[:,0])
    normal=np.zeros_like(pos)
    for j in range(4): np.add.at(normal,a[:,j],flat)
    normal/=np.maximum(.00000001,np.linalg.norm(normal,axis=1)[:,None])
    seen={}
    for quad in faces:
        f=[]
        for iv,it in quad:
            if (iv,it) not in seen:
                seen[iv,it]=len(v)
                v.append(tuple(pos[iv])+tuple(normal[iv])+(tex[it,0],1.-tex[it,1],1.,1.,1.))
            f.append(seen[iv,it])
        i.extend([f[0],f[1],f[2],f[0],f[2],f[3]])
def curl(points,width,c,m='Hair'):
    for k,(a,b) in enumerate(zip(points,points[1:])):
        rod(a,b,width*(1-k/len(points)),c,m,5,width*(1-(k+1)/len(points)))
def head(style,tag):
    girl=style in [1,4]
    grey=style==2
    raw=form(src,base,'asian-'+tag)
    eye=raw[groups['joint-l-eye'][:,:,0]].mean((0,1))
    sc=.108 if not girl else .112
    origin=np.array([0,eye[1],eye[2]-.80])
    def fit(v):
        return (v-origin)*sc+[0,.119,0]
    pos=fit(raw)
    f=groups['body']
    emit_surface(pos,uv,f[np.max(pos[f[:,:,0],1],axis=1)>-.043],['Man','Woman','Elder','Man','Woman'][style])
    pupils=(raw[weights[:,:3].astype(int)]*weights[:,3:6,None]).sum(1)+weights[:,6:9]
    emit_surface(fit(pupils),eyes_uv,next(iter(eyes_groups.values())),'Eyes')
    for folder,asset in [('eyebrows','eyebrow003' if girl else 'eyebrow001'),('eyelashes','eyelashes01'),('hair','ponytail01' if girl else 'short04')]:
        directory=src/folder/asset
        _,coords,quads=load(directory,asset+'.obj')
        info=(directory/(asset+'.mhclo')).read_text().splitlines()
        w=np.loadtxt([l for l in info[info.index('verts 0')+1:] if l.strip() and l.strip()[0].isdigit()])
        if w.ndim==1:
            positions=raw[w.astype(int)]
        else:
            scale=np.ones(3)
            for line in info:
                if '_scale ' in line:
                    k,x,y,factor=line.split()
                    n='xyz'.index(k[0])
                    scale[n]=abs(raw[int(x),n]-raw[int(y),n])/float(factor)
            positions=(raw[w[:,:3].astype(int)]*w[:,3:6,None]).sum(1)+w[:,6:9]*scale
        detail=fit(positions)
        if folder=='eyebrows':detail[:,2]+=.0009
        for quads_group in quads.values(): emit_surface(detail,coords,quads_group,asset)
    hair='28201c'  if not grey else '655951'
    for side in [-1,1]:
        ball(.074*side,.116,.035,.009,.037,.012,hair,'Hair')
        for i in range(17):
            curl([(.077*side+rand(-.004,.004),.149,.04),(.074*side,.116,.044),(.073*side,.084-rand(.0,.026),.038+rand(0,.014))],.00094,hair)
        if girl:
            rod((side*.083,.085,.019),(side*.087,.024,.022),.0018,gold)
            ball(.087*side,.024,.022,.005,.01,.005,'8cbdad','Metal')
        if grey or style==0:
            for i in range(39):
                t=i/39.
                curl([(side*(.003+.022*t),.067+.003*sin(i),.116-.012*t),(.028*t*side,.058,.119-.009*t),(.036*t*side,.044+rand(-.012,.005),.109-.009*t)],.0014,hair)
                curl([(.023*t*side,.035,.104-.011*t),(.027*t*side,.014,.109-.01*t),(.016*t*side,-.024+rand(-.013,.012),.103)],.0023,hair)
    if style==0:
        lathe(0,.192,-.008,[(0,.356,.356),(.006,.356,.356),(.084,.185,.185),(.148,.052,.052),(.154,0,0)],'bba071','Linen',56)
        for k in range(13):
            r=.348-.022*k
            lathe(0,.203+.0104*k,-.008,[(0,r,r),(.003,r,r)],'72593c','Linen',48)
        for side in [-1,1]: curl([(.157*side,.29,0),(.071*side,.072,.055),(0,-.009,.09)],.003,ebony)
    else:
        ball(0,.233,-.064,.058,.053,.057,hair,'Hair',22)
        if girl:
            ball(0,.177,-.119,.077,.077,.053,hair,'Hair',22)
            for a in np.linspace(0,tau,40):
                curl([(.059*cos(a),.238+.044*sin(a),-.079),(.066*cos(a),.243+.052*sin(a),-.049),(.052*cos(a),.238+.043*sin(a),-.008)],.0026,tint(hair,rand(.82,1.48)))
            rod((-.116,.258,-.078),(.106,.24,-.054),.0035,gold,'Metal')
            for j in range(8):
                ball(-.094+.012*sin(j*.78),.243+.014*cos(j*.78),-.04,.009,.011,.013,choice(['b5402f','efe0bf']),'Silk')
        else:
            lathe(0,.182,-.01,[(0,.086,.114),(.036,.083,.109),(.06,.055,.076)],'29232a','Linen',32)
            rod((-.088,.256,-.054),(.082,.248,-.047),.0037,'bc9050','Metal')
    finish('Head'+str(style))
def drape(rows,col,material='Linen',count=64,folds=13):
    # Elliptic cross sections sampled from hem to shoulder, with bias-cut folds.
    v,i=parts[material];start=len(v)
    def sample(row,t):
        h,w,d,z,depth=row
        a=t*folds+.76*sin(3*t+4*h)+.32*sin(h*9+t)
        f=(.68*sin(a)+.23*sin(a*2+.8)+.21*cos(t*4+h*5))
        return ((w+depth*f)*sin(t),h+depth*.33*sin(a+1.),(d+depth*f)*cos(t)+z)
    for k,row in enumerate(rows):
        for j in range(count+1):
            a=j*tau/count
            normal=unit(cross(sub(sample(row,a+.007),sample(row,a-.007)),sub(sample(rows[min(k+1,len(rows)-1)],a),sample(rows[max(0,k-1)],a))))
            ao=.89+.11*sin(folds*a+.76*sin(3*a+row[0]*4))
            v.append(sample(row,a)+normal+(j/count*2.,row[0]*2.)+tint(col,ao))
            if j*k:
                n=len(v)-1
                i.extend([n-count-2,n-count-1,n,n-count-2,n,n-1])
def tailoring(idx,col,border,hem):
    female=idx in [1,4]
    silk='Silk' if idx in [3,4] else 'Linen'
    waist=.129 if female else .155
    shoulder=.184 if female else .213
    skirt=[]
    for u in np.linspace(0,1,21):
        skirt.append((hem+u*(1.021-hem),waist+.119*(1-u)**.74,.111+.111*(1-u)**1.17,-.006,.005+.023*(1-u)))
    drape(skirt,col)
    for t,c,d in [(0,border,.046),(.047,'c89f66',.006),(.064,border,.009)]:
        drape([(hem+t+j,skirt[0][1]+.007-.102*(t+j),.23-.109*(t+j),-.006,.028) for j in [0,d*.5,d]],c,'Silk')
    finish('Hem'+str(idx))
    rows=[(.93,waist+.016,.127,0,.008),(.98,waist,.114,0,.004),(1.04,waist+.007,.12,0,.011),(1.06,waist+.019,.139,0,.009),(1.095,waist+.015,.132,0,.011),(1.142,waist+.024,.129,0,.008),(1.17,waist+.02,.125,0,.009),(1.24,shoulder-.025,.132,.006,.006),(1.296,shoulder-.012,.128,.007,.007),(1.346,shoulder,.117,0,.004),(1.387,shoulder-.01,.103,0,.003),(1.416,shoulder-.043,.093,0,.003),(1.446,.086,.081,0,.001),(1.463,.063,.065,0,0)]
    drape(rows,col,silk)
    # Crossed placket follows the convex chest and disappears below the girdle.
    for side in [1,-1]:
        for start,end,c in [(-.012,.02,border),(.021,.03,'e5d1ac'),(-.013,-.009,'c4a06a')]:
            def point(t,d):
                h=1.451-.446*t
                x=side*(.065-.207*t-d)
                w,z,o=[np.interp(h,[r[0] for r in rows],[r[j] for r in rows]) for j in [1,2,3]]
                return (x,h,sqrt(max(.01,1-(x/w)**2))*z+o+.014+.004*side)
            for a,b in zip(np.arange(20)/20,np.arange(1,21)/20):
                if side<0 and a>.38: break
                face(point(a,start),point(a,end),point(b,end),point(b,start),c,'Silk',n=Z)
    for h,c,d in [(.948,border,.091),(.997,'8e5837',.019),(.966,'b08857',.005)]:
        drape([(h,waist+.017,.139,0,.002),(h+d,waist+.017,.137,0,.002)],c,'Silk')
    box(0,.995,.141,.064,.041,.013,'b29458','Metal')
    for side in [-1,1]:
        curl([(.085*side,.987,.126),(.11*side,.857,.166),(.139*side,.743,.172)],.006,gold,'Silk')
        ball(.14*side,.747,.172,.013,.027,.008,'86ae92','Metal')
    for h in [1.001,.976]:
        for j in range(24):
            a=(j-11.5)*.114
            ball((waist+.019)*sin(a),h,.14*cos(a),.003,.003,.003,gold,'Metal',5)
    finish('Tunic'+str(idx))
    drape([(-.328,.079,.085,0,.012),(-.284,.081,.093,0,.01),(-.239,.075,.096,0,.013),(-.16,.079,.102,0,.009),(-.094,.088,.104,0,.008),(-.026,.082,.092,0,.008),(.017,.062,.084,0,.005),(.039,.039,.056,0,.001),(.05,0,0,0,0)],col,silk,32,7)
    finish('Upper'+str(idx))
    drape([(-.258,.069,.078,.008,.004),(-.207,.084,.092,.003,.01),(-.153,.086,.112,-.016,.014),(-.12,.091,.123,-.019,.014),(-.085,.089,.118,-.015,.012),(-.046,.09,.112,-.007,.017),(.0,.085,.092,0,.01),(.037,.076,.083,0,.008),(.07,.042,.067,0,.002)],col,silk,32,7)
    drape([(-.267,.073,.082,.008,.003),(-.22,.087,.095,.006,.005)],border,'Silk',32,7)
    drape([(-.228,.087,.096,.006,.005),(-.223,.089,.097,.006,.005)],gold,'Silk',32,7)
    finish('Cuff'+str(idx))
    drape([(-.46,.065,.069,0,.004),(-.38,.073,.073,0,.009),(-.17,.087,.095,0,.008),(.0,.082,.082,0,.007)],tint(col,.73),'Linen',24,7)
    finish('Leg'+str(idx))
    drape([(-.42,.043,.049,0,.004),(-.25,.064,.07,0,.004),(-.145,.071,.073,0,.009),(-.11,.064,.063,0,.009),(-.071,.072,.076,0,.008),(.033,.065,.069,0,.006)],tint(col,.63),'Linen',24,7)
    for j in range(6):
        h=-.36+j*.032
        drape([(h,.055+j*.003,.061+j*.003,0,.002),(h+.026,.059+j*.003,.065+j*.003,0,.002)],'54483b','Linen',20,6)
    finish('Shin'+str(idx))
for i,(col,border,h,tag) in enumerate([('617681','373d41',.414,'male-young'),('985141','582d24',.126,'female-young'),('a1845d','453425',.306,'male-old'),('365453','272730',.245,'male-young'),('733a4c','3d2928',.137,'female-young')]):
    head(i,tag)
    tailoring(i,col,border,h)
ball(0,-.285,.008,.031,.068,.041,'c28a64','Palm',14)
for j in range(4):
    z=(j-1.5)*.017
    curl([(0,-.314,z),(.002,-.352,z),(-.012,-.397+abs(j-1)*.009,z)],.011,'c4865c','Palm')
curl([(-.014,-.284,.028),(-.024,-.32,.056),(-.023,-.35,.047)],.017,'c38b62','Palm')
finish('Hand')
lathe(0,0,0,[(-.08,.053,.125,.056),(-.065,.055,.132,.057),(-.035,.054,.138,.061),(-.004,.054,.102,.027),(.052,.049,.062)],'302727','Linen')
lathe(0,0,0,[(-.08,.054,.132,.056),(-.065,.057,.136,.057)],'877356','Linen')
finish('Shoe')
save('luoyang/people.glb')
