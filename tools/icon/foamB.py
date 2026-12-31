from tex import *
p=path(330,S*.40); f=np.zeros((S,S))
n1,n2=fbm(22),fbm(7); r1=1-np.abs(fbm(20)-.5)*2; r2=1-np.abs(fbm(11)-.5)*2; lace=np.clip((np.maximum(r1,r2)-.90)*16,0,1); hole=np.clip((fbm(9,4)-.60)*9,0,1)
for i in range(8,-1,-1):
    age=(8-i)/8; d=D(lines(p[i:i+2],3)<.5)
    if i==8: # clip the last leg to the stretch already run, behind the stern
        yy=np.mgrid[0:S,0:S][0]; d=np.where(yy<S*.62,9e3,d)
    w=43+5*age
    core=np.clip((w-d+(n1-.5)*(40+20*age))/7,0,1)*(1-.13*age)*(1-hole*(.25+.45*age)*np.clip(d/26,.25,1))*(.86+.14*n2*1.3)
    skirt=np.clip(1.5-d/(50+16*age)+(n1-.5)*1.3,0,1)*lace*.55
    f=np.maximum(f,np.maximum(core,skirt))
# wash round the hull: boat centre at bearing 150, 2.05 units; bow points back to the middle
cx,cy=P(150,S*.205); yy,xx=np.mgrid[0:S,0:S]; a=math.radians(330); fx,fy=math.sin(a),-math.cos(a)
u=((xx-cx)*fx+(yy-cy)*fy)/(S/10)/4.4; v=np.abs((xx-cx)*-fy+(yy-cy)*fx)/(S/10)/4.4   # boat units, bow +u
hw=.128*np.clip(1-np.clip((u-.06)/.46,0,1)**2.4,0,1)**.62; inside=(u>-.47)&(u<.53)
off=v-hw-(.50-u)*.02+(n1-.5)*.07; wash=np.clip((.022-np.abs(off-.010))/.012,0,1)*inside*np.clip((.52-u)*9,0,1)*np.clip((u+.47)*5,0,1)
sk=np.clip((.06-off)/.06,0,1)*(off>0)*lace*inside*.5
q=np.hypot((u+.455)/.12,v/.105)+(n1-.5)*.9+(n2-.5)*.3; stern=np.clip((1-q)/.12,0,1)*(1-hole*.4)
f=np.maximum(f,np.maximum(np.maximum(wash*.95,sk),stern))
Image.fromarray((np.clip(G(f,.9),0,1)*255).astype('u1')).save('foam.png')
