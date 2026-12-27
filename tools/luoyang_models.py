"""Generate architectural modules from the project root."""
from han_mesh import *
def lantern(x,y,z,r=.235):
    rod((x,y,z),(x,y+.55,z),.012,ebony)
    h=r*1.38
    lathe(x,y,z,[(h*a,b*r,b*r) for a,b in [(-1,.56),(-.85,.88),(-.48,.98),(0,1),(.48,.98),(.85,.88),(1,.56)]],'ff922e','light',24)
    for j in [-1,1]:
        for a,b,c in [(1,.67,ebony),(.84,.91,red),(.92,.81,gold)]:
            rod((x,y+h*j*a-.013,z),(x,y+h*j*a+.013,z),r*b,c,'plain',20)
    for j in range(12):
        a=tau*j/12
        rod((x+r*.97*sin(a),y-h*.62,z+r*.97*cos(a)),(x+r*.97*sin(a),y+h*.62,z+r*.97*cos(a)),.005,red,'plain',4)
    rod((x,y-h-.32,z),(x,y-h,z),.032,red,'plain',7,.013)
    ball(x,y-h-.09,z,.038,.053,.038,gold)
def rail(w,y,z):
    for k in range(int(w/.34)+1):
        x=(k/int(w/.34)-.5)*w
        box(x,y+.43,z,.061,.86,.061,red)
        if k%4==0:
            box(x,y+.48,z,.105,.96,.105,lacquer)
            ball(x,y+1,z,.068,.09,.068,gold)
    for a in [.12,.53,.82]: box(0,y+a,z,w,.078,.105,red)
def bracket(x,y,z):
    for j in range(3):
        b=y+.145*j
        box(x,b,z+.1*j,.32,.15,.36,jade)
        box(x,b+.072,z+.1*j,.65+.31*j,.082,.195,red)
        box(x,b+.072,z+.22*j,.15,.11,.63+.29*j,lacquer)
        for side in [-1,1]: box(x+side*(.27+.14*j),b+.135,z+.1*j,.15,.108,.22,gold if j==2 else jade)
    for side in [-1,1]: beam((x,y-.42,z),(x+side*.65,y+.19,z),.106,red)
    beam((x,y-.44,z),(x,y+.38,z+1.1),.16,red)
def roof(w,z,y,depth,h,hip=.2,up=.48,back=True):
    # Swept eaves, roll tiles, crest and paired ridge tips.
    for side in ([1,-1] if back else [1]):
        def point(i,j):
            return ((w/2-hip*j)*i,y+h*(.32*j+.68*j*j)+up*abs(i)**5*(1-.65*j),z-side*depth*j+(0 if side>0 else -2*depth))
        N=int(w/.195)
        for k in range(N):
            a,b=2*k/N-1,2*(k+1)/N-1
            color=tint(tile,rand(.8,1.14))
            for l in range(5):
                s,t=l/5,(l+1)/5
                A,B,C,D=point(a,s),point(b,s),point(b,t),point(a,t)
                face(A,B,C,D,color,'tile',[(k/10,s*2),((k+1)/10,s*2),((k+1)/10,t*2),(k/10,t*2)],unit(mul(cross(sub(B,A),sub(D,A)),side)))
                if side==1: rod(A,D,.044,tint(color,1.15),'plain',5)
                if k in (0,N-1): beam(A if not k else B,D if not k else C,.16,tile)
            A,B=point(a,0),point(b,0)
            for dy,r,col in [(-.068,.158,tile),(-.19,.113,ebony),(-.26,.055,red)]:
                beam(add(A,(0,dy,0)),add(B,(0,dy,0)),r,col)
            if side==1:
                rod(add(A,(0,0,-.08)),add(A,(0,0,.065)),.061,'777874','plain',9)
                rod(add(A,(0,0,.063)),add(A,(0,0,.074)),.038,tile,'plain',7)
                beam(add(A,(0,-.31,-.86)),add(A,(0,-.3,.034)),.075,oak)
        if back:
            for j in [-1,1]: beam(point(j,0),add(point(j,0),(.18*j,.31,.09*side)),.115,tile)
    if back:
        r=w/2-hip
        box(0,y+h+.08,z-depth,2*r,.32,.28,tile)
        for j in [-1,1]:
            beam(((r-.53)*j,y+h+.1,z-depth),((r+.2)*j,y+h+.48,z-depth),.24,tile)
            beam(((r-.05)*j,y+h+.28,z-depth),((r+.21)*j,y+h+.83,z-depth),.19,tile)
def window(x,y,z,w,h):
    box(x,y,z,w,.99*h,.055,choice(['eb9d5e','dc7f43','9c5534','663726']),'paper')
    for i in range(13): box(x+w*(i/12-.5),y,z+.05,.031 if i%3 else .06,h,.061,ebony)
    for f in [-.5,-.39,-.32,0,.32,.39,.5]: box(x,y+h*f,z+.06,w,.04,.05,oak)
def awning(w,y,c):
    for k in range(24):
        def p(i,t): return ((i/24-.5)*w,y-.62*t-.21*sin(pi*t)+.027*cos(i*1.2),.24+2.28*t)
        for s in range(5):
            face(p(k,s/5),p(k,(s+1)/5),p(k+1,(s+1)/5),p(k+1,s/5),tint(c,rand(.94,1)),'cloth')
        a,b=p(k,1),p(k+1,1)
        for top,bottom,col in [(0,.22,c),(.22,.25,gold),(.25,.32,c)]:
            face(add(a,(0,-bottom,0)),add(b,(0,-bottom,0)),add(b,(0,-top,0)),add(a,(0,-top,0)),col,'cloth')
    for x in [w/2,-w/2]:
        rod((x,0,2.46),(x,y-.48,2.46),.048,wood)
        beam((x,y-1.3,2.46),(x,y-.38,1.46),.055,oak)
    rod((-w/2-.16,y-.66,2.48),(w/2+.16,y-.66,2.48),.048,oak)
def shop(style):
    tall=style!=2
    box(0,.135,-1.3,8,.27,5.7,stone,'brick')
    for k in range(2): box(0,.065+.1*k,1.95-.27*k,4.85,.13,.44,'837d75','brick')
    box(0,1.91,-2.9,7.93,3.36,5.7,'b79b7e','plaster')
    if tall:
        box(0,5.19,-2.86,7.72,3.22,5.68,choice(['e7ccaa','bd997a']),'plaster')
        rail(7.68,3.86,.85)
        box(0,3.77,.5,7.9,.23,1.18,oak)
        for x in [-2.55,0,2.55]: window(x,5.44,.02,2.13,1.73)
        for x in [-3.8,-1.28,1.28,3.8]:
            rod((x,3.87,.79),(x,6.57,.79),.108,red)
            bracket(x,6.06,.8)
        box(0,6.33,.75,7.9,.3,.25,lacquer)
        roof(8.16,2.07,6.85,4.3,2.15,.58,.46)
        roof(8.08,2,3.56,2.25,.79,.02,.19,False)
    else: roof(8.17,2.04,3.7,4.34,2.04,.36,.45)
    for x in [-3.8,-1.34,1.34,3.8]:
        rod((x,.28,.72),(x,3.42,.72),.137,red if style==0 else oak,'wood',12)
        for y,r,h,c in [(.32,.21,.12,stone),(.45,.17,.15,ebony),(.58,.143,.04,gold),(2.69,.144,.045,gold)]:
            rod((x,y,.72),(x,y+h,.72),r,c,'plain',12)
        bracket(x,2.83,.72)
    box(0,3.06,.72,7.94,.27,.31,oak)
    box(0,3.2,.72,7.94,.07,.33,jade)
    for x in [-2.55,0,2.55]:
        if not x:
            for j in [-1,1]:
                for k in range(6):
                    box(j*(.09+k*.188),1.495,.077,.182,2.47,.156,tint(oak,rand(.86,1.13)))
                for y in [.41,1.095,2.51]: box(j*.586,y,.174,1.12,.103,.09,ebony)
                box(j*.045,1.44,.174,.083,2.38,.104,lacquer)
                for k in range(12):
                    a=k*tau/12
                    beam((j*.15+.061*cos(a),1.39+.075*sin(a),.258),(j*.15+.061*cos(a+tau/12),1.39+.075*sin(a+tau/12),.258),.014,gold)
                ball(j*.15,1.47,.222,.044,.044,.043,gold)
            continue
        window(x,1.88,.08,2.28,1.49)
        for i in range(8): box(x-1.01+i*.29,.7,.083,.28,.86,.14,tint(oak,rand(.8,1.24)))
        for y in [.35,1.04,2.68]: box(x,y,.15,2.36,.094,.13,ebony)
    for x in [-2.93,2.93]:
        lantern(x,2.42,1.42)
        if tall: lantern(x,5.69,1.48,.18)
    if style in [0,2]: awning(4.75,3.08,['8b3324',jade,'30515d'][style])
    if style==1:
        for i in range(6):
            x=-1+i*.4
            box(x,2.29,.95,.394,.91,.023,'883325','cloth')
            box(x,1.89,.97,.394,.027,.014,gold)
    for j in [-1,1]:
        for k in range(4):
            box(j*3.93,1.83,-k*1.56,.21,3.62,.203,oak)
            if tall: box(j*3.89,5.23,-k*1.56,.16,3.22,.182,oak)
        for y in [.43,2.89,3.48]+([4.02,6.36] if tall else []):
            box(j*3.936,y,-2.6,.23,.138,5.62,oak)
        for k in range(3):
            jar(j*(2.74+k*.334),.27,rand(.82,1.33),rand(.13,.185),rand(.27,.54),choice([jade,oak,wood]),k==1)
    if tall:
        for x in [-2.14,1.86]:
            for j in range(4):
                for dx in [-.31,.31]: rod((x+dx,4.0+j*.21,.89),(x+dx+.05,4.2+j*.21,1.07),.021,wood)
            box(x,4.51,.99,.77,.98,.064,'672b1e' if style else '37515a','cloth')
            for y in [4.089,4.17,4.91]: box(x,y,1.029,.77,.023,.012,gold)
    finish('Shop'+str(style))
for s in range(3): shop(s)
def tower():
    for side in [-1,1]:
        box(13.55*side,2.7,0,21,5.4,5.9,'8b837d','brick')
        box(13.55*side,5.36,0,21,.27,6.36,tile)
        for j in range(18): box((j*1.17+3.5)*side,5.86,2.67,.83,.91,.7,'807d79','brick')
        for x in [3.08,4.98,7.01]:
            rod((x*side,0,3.26),(x*side,5.35,3.26),.245,red)
            bracket(x*side,4.9,3.28)
        for y in [1.1,1.3,3.9]: box(3.07*side,y,3.26,.52,.086,.55,gold)
        lantern(2.43*side,4.02,3.48,.39)
    box(0,4.98,0,6.19,1.23,6.32,lacquer)
    box(0,4.41,3.03,14.5,.25,.67,red)
    box(0,5.15,3.03,14.6,.18,.77,jade)
    for level in [0,1]:
        y=5.54+level*4.21
        w=14-level*4
        box(0,y+1.73,0,w,3.54,5.92,red)
        for i in range(6):
            x=w*(i/5-.5)
            rod((x,y,3.26),(x,y+3.46,3.26),.162,red)
            bracket(x,y+2.9,3.29)
            if i!=5: window(x+w/10,y+1.72,2.99,w/5-.38,2.22)
            if i%2==0 or i==5: lantern(x,y+2.52,4.14,.26)
        box(0,y+3.19,3.27,w+.5,.35,.46,jade)
        rail(w,y,3.51)
        roof(w+4.4,5.15,y+3.72,5.15,2.76,3.05,1.04)
        box(0,y+3.31,3.54,w+1.21,.19,.36,red)
        for j in range(25):
            box((j/24-.5)*w,y+3.23,3.79,.21,.106,.081,gold)
    finish('Gate')
tower()
def counter(style):
    for x in [-1.48,1.48]:
        for z in [-.37,.37]: box(x,.43,z,.108,.86,.108,oak)
    for i in range(5): box(0,.844,i*.204-.408,3.52,.099,.2,tint(wood,rand(.78,1.1)))
    for y in [.18,.67]: box(0,y,0,3.32,.112,.83,oak)
    for i in range(5):
        x=(i-2)*.67
        if style==0:
            jar(x,.863,0,.339,.22,'cb904c',True)
            col=choice(['c03c1b','d98521','c1973f','9aab47','925231'])
            for l in range(3):
                for j in range(11-4*l):
                    a=j*tau/(11-4*l)+l*.25
                    r=.234-.085*l
                    ball(x+r*sin(a),1.09+.079*l,r*cos(a),.074,.073,.072,tint(col,rand(.73,1.17)),'pot',7)
        elif style==1:
            for j in range(3): jar(x+rand(-.1,.1),.893,j*.31-.31,rand(.11,.169),rand(.28,.51),choice(['63756b','a85e3c','5a4231','42332b']))
        else:
            for j in range(4):
                z=-.29+j*.19
                rod((x-.26,.98,z),(x+.26,.98,z),.098,choice([red,jade,gold,'d8b57a','72516f']),'cloth',12)
                rod((x-.31,.98,z),(x+.31,.98,z),.041,wood)
    for x in [-1.95,1.95]:
        jar(x,0,0,.298,.63,choice([oak,'924736',jade]),style==0)
    finish('Stall'+str(style))
for s in range(3): counter(s)
# Wooden cart, two spoked wheels, ropes and cargo.
for i in range(6): box(i*.228-.57,.735,0,.22,.096,2.16,wood)
for j in [-1,1]:
    x=j*.8
    rod((0,.64,0),(j*.98,.64,0),.11,oak)
    for k in range(20):
        def rim(t): return x,.647+.6*cos(t*pi/10),.6*sin(t*pi/10)
        beam(rim(k),rim(k+1),.112,oak)
        if k%2==0: rod((x,.64,0),rim(k),.032,wood)
    beam((j*.51,.63,-1.1),(j*.51,.11,3.32),.105,wood)
    for y in [.88,1.106]: box(j*.676,y,0,.064,.183,2.18,oak)
    for z in [-.97,0,.97]: box(j*.687,1.04,z,.094,.63,.083,wood)
    for z in [-.51,.13,.77]: jar(j*.317,.78,z,.307,rand(.69,.93),choice(['866046','4e362b','93502b']),z<0)
for y in [.88,1.106]:
    box(0,y,1.086,1.45,.167,.066,wood)
    for k in range(8): ball((k-3.5)*.18,y,1.129,.018,.018,.013,ebony)
for j in [-1,1]:
    for k in range(6):
        rod((.51*j,.292-.011*k,2.52+.048*k),(.51*j,.292-.011*k,2.544+.048*k),.081,'b79262')
    for k in range(14):
        beam((j*.66,1.193,-1+k*.149),(j*.538,1.26,-.99+k*.149),.017,'b18452')
finish('Cart')
# Street flags and shop ornaments.
for i,c in enumerate([red,'294a56','c99550']):
    rod((0,0,0),(0,4.88,0),.047,oak)
    rod((-.13,4.66,0),(1.06,4.66,0),.041,wood)
    ball(1.08,4.66,0,.061,.062,.065,gold)
    for x in [.14,.84]:
        rod((x,4.4,0),(x,4.67,0),.021,gold)
    for x,w,h,y,col in [(.485,.88,1.94,3.5,c),(.097,.024,1.79,3.5,gold),(.874,.024,1.79,3.5,gold),(.487,.8,.024,4.39,gold),(.487,.8,.024,2.63,gold)]:
        box(x,y,.0 if col==c else .014,w,h,.019,col,'cloth')
    for j in range(10):
        x=.09+j*.087
        box(x,2.441,0,.071,.19,.017,c,'cloth')
        box(x,2.382,.01,.076,.027,.022,gold)
    for j in range(4):
        x=.201+.19*j
        for d in [-1,1]:
            beam((x,4.253,.021),(x+.083*d,4.169,.021),.019,gold)
            beam((x,4.085,.021),(x+.083*d,4.169,.021),.019,gold)
    finish('Flag'+str(i))
for j in range(245):
    x=choice([-1,1])*rand(.92,4.56)
    z=rand(-4,4)
    a=rand(0,6.28); u,v=(sin(a),0,cos(a)),(cos(a),0,-sin(a))
    r=rand(.034,.11)
    p=(x,.008,z)
    col=choice(['b56e28','ecaf36','ce943c','b2391a','e9ac2d'])
    for d in [-1,1]:
        face(add(p,mul(u,r)),add(p,add(mul(v,.54*r*d),(0,.015,0))),add(p,mul(u,-r)),p,col,'plain',n=Y)
finish('Litter')
# Branches with small wind-swept clusters.
def branch(a,vec,r,depth):
    p=add(a,vec)
    rod(a,p,r,'63553c','bark',7,r*.64)
    if depth:
        for j in range(3):
            an=rand(0,tau)
            branch(p,add(mul(vec,.37),mul((sin(an),rand(-.18,.78),cos(an)),depth*.44)),r*.61,depth-1)
    else:
        for _ in range(7):
            q=add(p,(rand(-.55,.55),rand(-.35,.45),rand(-.55,.55)))
            a=rand(0,tau); u=mul((cos(a),0,sin(a)),rand(.43,.95))
            v=mul((-sin(a),rand(-1.35,1.35),cos(a)),.58)
            face(sub(sub(q,u),v),sub(add(q,u),v),add(add(q,u),v),add(sub(q,u),v),tint(choice(['9c9e49','708251','daa448','787944']),rand(.72,1.26)),'leaf',[(0,0),(1,0),(1,1),(0,1)])
branch((0,0,0),(.32,2.94,.16),.275,4)
finish('Tree')

# The open lots have low fences, store jars, split rails and exposed end rafters.
for style in range(3):
    a=style==0
    wall='a78761' if a else ('c3b99d' if style==1 else 'b4936b')
    box(0,.16,-1.96,6.69,.32,5.35,stone,'brick')
    box(0,1.46,-2.2,6.46,2.45,4.4,wall,'plaster')
    for j in [-1,1]:
        window(j*2.017,1.68,.051,1.33,.87)
        for k in range(4):
            box(j*3.239,1.43,-k*1.46,.165,2.57,.16,oak)
        box(j*3.22,2.47,-2.18,.215,.12,4.69,oak)
        for k in range(4): box(j*(.083+k*.183),1.31,.054,.176,2.01,.159,tint(wood,rand(.75,1.1)))
        for y in [.51,1.37,2.17]: box(j*.36,y,.137,.71,.085,.084,oak)
        for k in range(3): jar(j*(1.68+.49*k),.32,.43,.224,rand(.39,.61),choice([wood,oak,jade]),k==1)
    for x in [-3.22,-1.19,1.19,3.22]:
        rod((x,.24,.57),(x,2.79,.57),.087,oak)
        beam((x,2.24,.57),(x+.41,2.65,.57),.079,wood)
        beam((x,2.24,.57),(x-.41,2.65,.57),.079,wood)
    for h in [.48,2.58]: box(0,h,.045,6.46,.105,.116,oak)
    box(0,2.61,.624,6.92,.17,.18,oak)
    for i in range(2): box(0,.082+i*.146,1.19-i*.31,1.95,.167,.385,stone,'brick')
    if a:
        for j in [-1,1]:
            for k in range(29):
                x=(k-14)*.275
                beam((x,2.68,-2.21+j*3.55),(x,4.12,-2.21),.17,wood)
                for l in range(3):
                    def line(t): return (x,2.742+1.45*t+l*.085,-2.21+j*(3.67-3.67*t))
                    beam(line(rand(-.02,.028)+l*.048),line(1.04),.352,tint('b6975a',rand(.77,1.12)),.28,'thatch')
            for t in [.12,.68]:
                z=-2.21+j*3.67*(1-t)
                rod((-4,3.19+1.45*t,z),(4,3.19+1.45*t,z),.044,oak)
        rod((-4.13,4.518,-2.21),(4.13,4.518,-2.21),.179,wood)
    else: roof(7.9,1.37,2.91,3.58,1.62,.86,.186)
    if style==2: awning(3.25,2.78,'9d774a')
    lantern(-1.23,2.09,.952,.15)
    finish('House'+str(style))
for j in [-1,1]:
    for k in range(9):
        x=j*(1.6+.264*k)
        rod((x,.02,0),(x+rand(-.075,.075),rand(.67,1.06),0),rand(.029,.046),tint(wood,rand(.79,1.23)))
    for y in [.21,.56]: rod((j*1.46,y,0),(j*3.99,y,.02),.047,oak)
    for k in range(45):
        x=j*rand(1.7,3.95)
        z=rand(-.28,.14)
        blade=rand(.12,.51)
        face((x-.027,0,z),(x+.03,0,z),(x+.083,blade*.69,z),(x+.15,blade,z+.1),choice(['967d37','676934','a79048']),'plain')
finish('Fence')
for s in [-1,1]:
    for k in range(4):
        rod((s*(2.81+k*.068),0,0),(s*(2.81+k*.068),3.94,0),.145,oak)
    beam((s*2.91,2.22,0),(s*1.68,3.53,0),.159,wood)
    lantern(s*2.23,2.74,.114,.215)
box(0,3.37,0,7.4,.27,.36,lacquer)
box(0,3.88,0,7.15,.79,.31,oak)
roof(8.52,1.56,4.46,1.56,1.01,.54,.36)
finish('Arch')
# Single storey guard tower for county roads
for j in [-1,1]:
    box(j*11.48,2.18,0,17.27,4.36,5.3,'9a8674','brick')
    box(j*11.48,4.35,0,17.54,.25,5.56,tile)
    for i in range(13):
        box(j*(3.31+1.38*i),4.87,2.35,.91,.86,.76,stone,'brick')
    lantern(j*2.53,3.58,2.81,.282)
box(0,4.16,0,6.11,.89,5.34,red)
box(0,6.04,0,9.24,3.19,4.41,oak)
for i in range(4): window((i-1.5)*2.22,6.13,2.251,1.88,1.73)
for i in range(5):
    x=(i-2)*2.28
    rod((x,4.26,2.64),(x,7.79,2.64),.138,red)
    bracket(x,7.18,2.61)
rail(9.31,4.48,2.76)
roof(12.37,4.01,7.99,3.92,2.22,1.7,.749)
finish('Watch')
# Irregular distant ridges and a continuous belt of fields.
for row in range(3):
    prev=None
    for i in range(321):
        a=tau*i/320
        r=76.+row*44.+7*sin(11*a+row)
        h=9+row*7+3.7*sin(6*a+row*4)+3.6*sin(13*a)+2.7*sin(31*a+row)+rand(-1.,2.)
        p=(r*sin(a),h,r*cos(a))
        floor=(p[0],-2,p[2])
        if prev: face(prev[0],floor,p,prev[1],'777464','ridge')
        prev=floor,p
finish('Ridges')
lantern(0,0,0,.169)
finish('Lantern')
bracket(0,0,0)
finish('Brackets')
save()
