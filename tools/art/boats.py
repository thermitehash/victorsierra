from lib import *
def collect(fn):
    a=set(bpy.data.objects);fn();return [o for o in bpy.data.objects if o not in a]
def loft(secs,m,cap=True,bev=0,smooth=True,close=True):
    n=len(secs[0]);v=[p for s in secs for p in s];f=[]
    for i in range(len(secs)-1):
        for j in range(n if close else n-1):f.append((i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j))
    if cap:f+=[tuple(range(n-1,-1,-1)),tuple((len(secs)-1)*n+k for k in range(n))]
    o=mesh(v,f,m,smooth)
    if bev:b=o.modifiers.new('b','BEVEL');b.width=bev;b.segments=3;b.limit_method='ANGLE'
    if smooth:
        w=o.modifiers.new('w','WEIGHTED_NORMAL') if bev else None
    return o
def bx(x,y,z,sx,sy,sz,m,b=.006,rx=0,rz=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,z),rotation=(rx,0,rz));o=bpy.context.object;o.scale=(sx,sy,sz);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if b:
        q=o.modifiers.new('b','BEVEL');q.width=b;q.segments=3
        for p in o.data.polygons:p.use_smooth=True
        o.modifiers.new('w','WEIGHTED_NORMAL')
    o.data.materials.append(m);return o
def cy(x,y,z,r,h,m,b=.003,r2=None,v=32,rot=(0,0,0)):
    bpy.ops.mesh.primitive_cone_add(radius1=r,radius2=r if r2 is None else r2,depth=h,vertices=v,location=(x,y,z),rotation=rot);o=bpy.context.object
    for p in o.data.polygons:p.use_smooth=len(p.vertices)==4
    if b:q=o.modifiers.new('b','BEVEL');q.width=b;q.segments=2;q.limit_method='ANGLE'
    o.data.materials.append(m);return o
def hullw(t):  # t 0 stern..1 bow, half width
    return .125*(1-max(0,(t-.45)/.55)**2.6)**.62*(.94+.06*min(1,t*4))
def sheer(t):return .105+.045*max(0,t-.35)**1.6/.5
def txt(s,x,y,z,size,m,font='SairaCX.ttf',rz=0,ext=.0015):
    c=bpy.data.curves.new('t','FONT');c.body=s;c.font=bpy.data.fonts.load(F+font,check_existing=True);c.size=size;c.extrude=ext;c.align_x='CENTER';c.align_y='CENTER';o=bpy.data.objects.new('t',c);o.location=(x,y,z);o.rotation_euler[2]=rz;return link(o,m)
def detailed(night=False):
    al=mat('#aeb6ba',.34,.85,bump=.08,bscale=140);org=mat('#f2520f',.5,coat=.15,emit=.18 if night else 0);dark=mat('#1a1d20',.5);deck=mat('#59636a',.85,bump=.5,bscale=260);wh=mat('#f3f2ec',.32,coat=.4,emit=.10 if night else 0,emcol='#ffd9b0');gl=mat('#0c1a24',.05,coat=1,emit=.35 if night else 0,emcol='#ffb060');st=mat('#d5d9db',.2,1);cowl=mat('#23272b',.28,coat=.7);blue=mat('#2c6dff',.3,emit=9 if night else .6);lamp=mat('#fff2d0',.3,emit=22 if night else .5);redl=mat('#ff2a1a',.3,emit=8 if night else .3);grn=mat('#19d46a',.3,emit=8 if night else .3)
    L0,L1=-.40,.46;Y_=lambda t:L0+(L1-L0)*t
    def b():
        N=26;secs=[]
        for i in range(N+1):
            t=i/N*.995;w=hullw(t);y=Y_(t);h=sheer(t);secs.append([(-w,y,h),(-w*.86,y,.03),(-w*.3,y,.0+.03*max(0,t-.7)),(w*.3,y,.0+.03*max(0,t-.7)),(w*.86,y,.03),(w,y,h)])
        loft(secs,al)
        # recessed deck
        d=[];
        for i in range(N+1):
            t=.015+i/N*.94;w=hullw(t)-.026;d.append([(-max(w,.004),Y_(t),sheer(t)+.002),(max(w,.004),Y_(t),sheer(t)+.002)])
        loft(d,deck,cap=False,close=False)
        # collar, two overlapped tubes each side, joined at the bow
        pts=[(-hullw(t)*1.02,Y_(t),sheer(t)+.004) for t in[i/30 for i in range(0,30)]]
        path=pts+[(-.03,Y_(.988),sheer(1)+.006),(0,Y_(1.0),sheer(1)+.008),(.03,Y_(.988),sheer(1)+.006)]+[(-x,y,z) for x,y,z in pts[::-1]]
        tube(path,.027,org);tube([(x*1.17,y+(.006 if y>.3 else 0),z-.006) for x,y,z in path],.0075,dark)
        for t in(.0,.14,.28,.42,.56,.70):
            w=hullw(t)*1.02
            for s in(-1,1):
                bpy.ops.mesh.primitive_torus_add(major_radius=.0275,minor_radius=.0022,major_segments=24,minor_segments=6,location=(s*w,Y_(t)+.003,sheer(t)+.004),rotation=(math.pi/2,0,0));bpy.context.object.data.materials.append(dark)
        # cabin: chamfered plan, raked windscreen
        def plan(sx,y0,y1,ch):return [(-sx,y0),(-sx,y1-ch),(-sx+ch*.8,y1),(sx-ch*.8,y1),(sx,y1-ch),(sx,y0)]
        z0=.112
        def ring(p,z):return [(x,y,z) for x,y in p]
        A=plan(.078,-.135,.135,.05);B=plan(.074,-.133,.118,.048);Cc=plan(.066,-.128,.082,.042)
        loft([ring(A,z0),ring(B,z0+.045)],wh,bev=.004);loft([ring(plan(.0745,-.130,.118,.048),z0+.045),ring(Cc,z0+.098)],gl,smooth=False)
        # pillars over the glass
        for i in range(6):
            a=B[i];c=Cc[i];tube([(a[0]*1.01,a[1]*1.005,z0+.045),(c[0]*1.01,c[1]*1.005,z0+.099)],.0042,wh,smooth=False)
        for s in(-1,1):
            tube([(s*.0745,-.03,z0+.045),(s*.0665,-.03,z0+.099)],.0042,wh,smooth=False)
        tube([(0,.1185,z0+.045),(0,.0825,z0+.099)],.0035,wh,smooth=False)
        R0=plan(.076,-.145,.098,.045);loft([ring(R0,z0+.098),ring(R0,z0+.112)],wh,bev=.005)
        zr=z0+.113
        txt('29',0,-.005,zr,.075,org if not night else mat('#f2520f',.5,emit=1.2))
        bx(0,.074,zr+.006,.085,.014,.012,dark,.003)
        for s in(-1,1):bx(s*.028,.074,zr+.010,.022,.012,.013,blue,.003)
        # radar arch aft of roof
        for s in(-1,1):tube([(s*.062,-.135,z0+.02),(s*.058,-.120,zr+.03),(s*.03,-.105,zr+.052)],.006,st,smooth=True)
        bx(0,-.105,zr+.052,.07,.026,.008,st,.003);cy(0,-.105,zr+.070,.030,.024,wh,.006)
        bx(-.036,-.105,zr+.066,.012,.012,.02,dark,.002)
        for s,l in((-1,.17),(1,.13)):tube([(s*.066,-.118,zr),(s*.073,-.15,zr+l)],.0016,dark,smooth=False)
        cy(0,.092,zr+.012,.009,.014,lamp,.002);bx(-.070,.03,zr-.004,.008,.012,.008,redl,.001);bx(.070,.03,zr-.004,.008,.012,.008,grn,.001)
        # foredeck
        bx(0,.215,sheer(.72)+.008,.062,.062,.012,al,.006);cy(0,.215,sheer(.72)+.016,.010,.006,dark,.001);cy(0,.345,sheer(.88)+.018,.009,.035,st,.003);bx(0,.345,sheer(.88)+.03,.036,.006,.006,st,.002)
        for s in(-1,1):tube([(s*.088,.10,.115),(s*.086,.10,.165),(s*.066,.25,.178),(s*.024,.375,.182),(0,.392,.182)],.0032,st);
        for s in(-1,1):
            for y,x in((.175,.079),(.25,.066),(.32,.043)):tube([(s*x,y,.12),(s*x,y,.176)],.0026,st,smooth=False)
        # aft deck: hatches, tow post, coiled line, orange life ring
        for s in(-1,1):bx(s*.048,-.20,.120,.066,.075,.012,al,.004)
        cy(0,-.262,.135,.007,.05,st,.002);bx(0,-.262,.155,.05,.007,.007,st,.002)
        bpy.ops.mesh.primitive_torus_add(major_radius=.022,minor_radius=.0065,location=(.056,-.265,.122));bpy.context.object.data.materials.append(wh)
        for s in(-1,1):tube([(s*.093,-.15,.12),(s*.093,-.15,.165),(s*.093,-.33,.165),(s*.093,-.33,.12)],.003,st,smooth=False)
        # twin outboards
        for s in(-1,1):
            x=s*.044;S=[]
            for k,(hw,y0,y1,z) in enumerate(((.022,-.455,-.385,.055),(.029,-.478,-.380,.10),(.030,-.482,-.382,.15),(.026,-.474,-.388,.175),(.016,-.458,-.402,.183))):
                q=[]
                for a in range(16):
                    t=a*math.pi/8;c,ss=math.cos(t),math.sin(t);q.append((x+hw*abs(c)**.6*(1 if c>0 else -1),(y0+y1)/2+(y1-y0)/2*abs(ss)**.6*(1 if ss>0 else -1),z))
                S.append(q)
            loft(S,cowl);bx(x,-.43,.186,.008,.05,.002,wh,0);bx(x,-.385,.09,.04,.03,.05,dark,.004)
    return collect(b)
def model(night=False):
    """matte cast game piece on a clear heading disc"""
    wh=mat('#f6f2e8',.62,emit=.10 if night else 0,emcol='#ffd2a0');org=mat('#ff5a14',.58,emit=.30 if night else 0);dk=mat('#1d2a36',.55);disc=mat('#12283c',.25,coat=.8);ln=mat('#ffffff',.5,emit=.7 if night else 0)
    def b():
        def ring_(R,r,m,z):
            bpy.ops.mesh.primitive_torus_add(major_radius=R,minor_radius=r,major_segments=96,location=(0,0,z));bpy.context.object.data.materials.append(m)
        ring_(.50,.013,disc,.012)
        for i in range(24):
            q=i*math.pi/12;l=.05 if i%6==0 else .026;bx(math.sin(q)*(.49-l/2),math.cos(q)*(.49-l/2),.012,.010,l,.012,disc,0,rz=-q)
        def slab(k,z0,z1,m,top=1):
            S=[]
            for z,sc in((z0,.93),(z0+(z1-z0)*.4,1),(z1,top)):
                L=[];R=[]
                for i in range(15):
                    t=i/14*.995;w=hullw(t)*1.12*k*sc;y=(-.36+.76*t)*(.5+.5*k)*(.98+.02*sc);L.append((-w,y,z));R.append((w,y,z))
                S.append(L+R[::-1])
            return loft(S,m,bev=.010)
        slab(1.0,.024,.10,org,.97);slab(.74,.098,.118,wh,.98)
        def plan(sx,y0,y1,ch,z):return [(x,y,z) for x,y in((-sx,y0),(-sx,y1-ch),(-sx+ch*.8,y1),(sx-ch*.8,y1),(sx,y1-ch),(sx,y0))]
        loft([plan(.073,-.14,.12,.05,.117),plan(.071,-.138,.112,.05,.152)],wh,bev=.008);loft([plan(.070,-.137,.110,.05,.150),plan(.060,-.13,.075,.04,.188)],dk,smooth=False);loft([plan(.070,-.142,.09,.045,.187),plan(.067,-.140,.085,.045,.208)],wh,bev=.008)
        txt('29',0,-.03,.209,.095,org,ext=.004)
        for s in(-1,1):bx(s*.046,-.355,.10,.058,.085,.12,dk,.018)
        # bow pointer on the disc
        mesh([(-.045,.47,.03),(.045,.47,.03),(0,.60,.03)],[(0,1,2)],org)
    return collect(b)
def poly(pts,z,h,m,bev=.004,smooth=False):
    c=bpy.data.curves.new('p','CURVE');c.dimensions='2D';c.fill_mode='BOTH';c.extrude=h/2;c.bevel_depth=bev;c.bevel_resolution=3;s=c.splines.new('POLY');s.points.add(len(pts)-1)
    for i,p in enumerate(pts):s.points[i].co=(p[0],p[1],0,1)
    s.use_cyclic_u=True;o=bpy.data.objects.new('p',c);o.location=(0,0,z);return link(o,m)
def outline(k,y0,y1,n=22):
    L=[(-hullw(i/n*.995)*k,y0+(y1-y0)*i/n) for i in range(n+1)];return L+[(-x,y) for x,y in L[::-1]]
def pin(night=False,gold=False):
    """die-struck enamel pin, seen from above"""
    met=mat('#e8e9ea',.16,1);e=.22 if night else 0
    org=mat('#ff4d0d',.08,coat=1,emit=e);wh=mat('#fbf8ef',.08,coat=1,emit=e*.6);nv=mat('#0e2f55',.08,coat=1,emit=e*.5);sk=mat('#59b7e8',.05,coat=1,emit=e*2);gr=mat('#8b98a3',.1,coat=1)
    def b():
        for s in(-1,1):poly([(s*.046+x,y) for x,y in((-.036,-.49),(.036,-.49),(.036,-.36),(-.036,-.36))],.03,.05,met,.006);poly([(s*.046+x,y) for x,y in((-.025,-.478),(.025,-.478),(.025,-.40),(-.025,-.40))],.056,.010,nv,.002)
        poly(outline(1.32,-.415,.50),.03,.05,met,.007)
        poly(outline(1.17,-.402,.478),.061,.010,org,.003)
        poly(outline(.86,-.385,.41),.067,.012,met,.004);poly(outline(.76,-.372,.392),.075,.010,wh,.002)
        q=lambda sx,y0,y1,c:[(-sx,y0),(-sx,y1-c),(-sx+c,y1),(sx-c,y1),(sx,y1-c),(sx,y0)]
        poly(q(.084,-.21,.155,.045),.085,.014,met,.004);poly(q(.074,-.105,.085,.012),.094,.010,nv,.002)
        poly([(-.064,.100),(-.037,.144),(-.005,.144),(-.005,.100)],.094,.010,sk,.002);poly([(.064,.100),(.037,.144),(.005,.144),(.005,.100)],.094,.010,sk,.002)
        poly(q(.074,-.20,-.12,.006),.094,.010,org,.002);txt('29',0,-.012,.102,.115,wh,ext=.003)
        poly([(-.045,-.35),(.045,-.35),(.045,-.255),(-.045,-.255)],.081,.008,gr,.002)
        poly([(-.032,.235),(.032,.235),(0,.33)],.081,.008,org,.002)
    return collect(b)
def kayak2(kind,night=False):
    if kind=='pin':
        met=mat('#e8e9ea',.16,1);ye=mat('#ffbe0a',.08,coat=1,emit=.22 if night else 0);nv=mat('#0e2f55',.08,coat=1)
        w=lambda t,k:k*(1-abs(t)**2.1);n=20
        def sh(k,L):
            a=[(-w(i/n*2-1,k),(i/n*2-1)*L) for i in range(n+1)];return a+[(-x,y) for x,y in a[::-1][1:-1]]
        return collect(lambda:(poly(sh(.078,.40),.03,.05,met,.006),poly(sh(.060,.375),.060,.010,ye,.002),poly(sh(.030,.12),.068,.010,met,.003),poly(sh(.021,.10),.075,.010,nv,.002)))
    ye=mat('#ffb400',.35 if kind=='real' else .6,coat=.5 if kind=='real' else 0,emit=.18 if night else 0);dk=mat('#1b1d20',.6)
    def b():
        S=[];n=30
        for i in range(n+1):
            t=i/n*2-1;w=.062*(1-abs(t)**2.3)+.0015;z=.05*(abs(t)**3.2);h=.052*(1-abs(t)**2*.45);S.append([(w*math.cos(a*math.pi/7),t*.42,.03+z+h*.5*(1+math.sin(a*math.pi/7)*(1.15 if a<7 else .8))) for a in range(14)])
        loft(S,ye);
        bpy.ops.mesh.primitive_torus_add(major_radius=.034,minor_radius=.0055,location=(0,-.03,.088));o=bpy.context.object;o.scale=(1,2.1,1);o.data.materials.append(dk);cy(0,-.03,.086,.033,.006,mat('#0a0b0c',.9),0).scale=(1,2.1,1)
        if kind=='real':
            for y in(.16,.20,.24):
                for s in(-1,1):tube([(-.036*s,y-.015,.083),(.036*s,y+.015,.083)],.0022,dk,smooth=False)
            cy(0,-.25,.085,.022,.006,dk,.002)
    return collect(b)
def place(objs,x,y,hdg,scale,z=.02):return group(objs,(X(x),Y(y),z),-math.radians(hdg),scale)
