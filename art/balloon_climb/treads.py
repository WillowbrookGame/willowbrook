"""Bake 15 play surfaces to one UV sheet in Blender, with bleed under mipmaps."""
from pathlib import Path
from math import pi
import bpy
import numpy as np

OUT=Path(__file__).resolve().parents[2]/'game/balloon_climb/art'
N=512
P=10
TAU=pi*2
axis=(np.arange(N-2*P,dtype='f')+.5)/(N-2*P)*2-1
x,y=np.meshgrid(axis,axis)
rad=np.hypot(x,y)
a=np.arctan2(y,x)
edge=np.maximum(abs(x),abs(y))
panel=np.empty((*x.shape,3),dtype='f')

def color(hexcode):
    return np.array(list(bytes.fromhex(hexcode)),dtype='f') if isinstance(hexcode,str) else hexcode

def lay(c,strength=1):
    panel[:]+=np.clip(np.asarray(strength,dtype='f'),0,1)[...,None]*(color(c)-panel)

def line(c,x,y,u,v,r,alpha=1):
    t=np.clip(((globals()['x']-x)*(u-x)+(globals()['y']-y)*(v-y))/((u-x)**2+(v-y)**2+.0000001),0,1)
    d=np.hypot(globals()['x']-x-(u-x)*t,globals()['y']-y-(v-y)*t)
    lay(c,((r-d)*230+.5).clip(0,1)*alpha)

def disc(cx,cy,r,c):
    lay(c,((r-np.hypot(x-cx,y-cy))*235).clip(0,1))

def bolt(u,v,c='fff0ae',r=.027):
    disc(u,v+.005,r*1.41,'442344')
    disc(u,v,r*1.12,'a86943')
    disc(u,v-.004,r,c)
    disc(u-.003,v-.007,r*.57,'fffde1')
    line('ab6f48',u-.47*r,v+.28*r,u+.47*r,v-.28*r,.004)

def fleck(cx,cy,r,c):
    lay(c,(np.sqrt(abs(x-cx)) + np.sqrt(abs(y-cy)) < r**.5))

def wood(n):
    length,width=(y,x) if n!=4 else (x,y)
    t=(width+1)*[3.5,4,5,3,4.5][n]
    groove=t%1
    k=np.floor(t)
    s=groove+.08*np.sin(length*3+k*4)+.013*np.cos(17*length+k)
    lay(['e89d52','e5ac64','bd7347','e7aa62','b3643e'][n])
    panel[:]+=((groove-.44)*9+np.sin(k*7.4)*12+np.sin(47*s)*3+
               np.cos(105*s+length*7)*2+np.sin(7*s)*7)[...,None]
    lay('77402e',.37*np.exp(-groove*17))
    lay('613449',groove<.031)
    lay('ffdc8d',.79*((groove>.031)&(groove<.075)))
    lay('ffcd6b',.65*((groove>.966)))
    for j in range(7 if n==0 else 9):
        px,py=rng.uniform(-.76,.76,2)
        q=np.hypot((width-px)*2.33,length-py)
        lay('6e3032',.28*((q<.042)|(abs(q-.06)<.005)|(abs(q-.097)<.004)))
    for h in (-1,1):
        lay('603233',abs(length-.85*h)<.035)
        lay('d19451',abs(length-.85*h)<.022)
        if n==4:
            for f in np.linspace(-.72,.72,7):
                bolt(.85*h,f,r=.018)
    if n==0:
        # Air mail tape and a double cancellation stamp.
        lay('fff1cc',edge>.86)
        d=np.where(abs(x)>abs(y),y+x*.52,x-y*.52)
        lay('f04548',(edge>.87)&((d*5%1)<.35))
        lay('147987',(edge>.87)&((d*5%1)>.66))
        lay('006460',.83*(abs(edge-.815)<.015))
        q=np.hypot(x-.52,y+.51)
        lay('824130',.64*((abs(q-.193)<.009)|(abs(q-.155)<.006)))
        for j in range(3):
            lay('723451',.43*((abs(y+.48-.04*np.sin(x*19)-j*.039)<.008)&(x>.03)&(x<.68)))
    if n==4:
        # Laid rope and caulk.
        lay('462641',edge>.904)
        lay('edbc69',abs(edge-.947)<.039)
        lay('864626',((abs(edge-.947)<.039)&(((x+y*1.35)*16%1)<.3)))
        lay('fddd97',abs(rad-.63)<.009)

def grass():
    lay('86c748')
    field=12*np.sin(x*7+np.sin(y*11))+6*np.sin(y*25+x*9)
    panel[:]+=field[...,None]
    lay('528838',np.clip((edge-.81)*4,0,1))
    for _ in range(95):
        u,v=rng.uniform(-1,1,2)
        d=rng.uniform(.009,.026)
        k=rng.choice(['59963c','c2df4c','b4e561'])
        line(k,u-d,v-d,u,v+d,.007,.92)
        line(k,u,v+d,u+d,v-.01,.008,.8)
    for u,v,r in [(-.51,-.52,.25),(.26,-.56,.31),(-.21,.04,.34),(.5,.23,.23),(-.11,.68,.19)]:
        angle=np.arctan2(y-v,x-u)
        d=np.hypot(y-v,x-u)
        rim=r*(.86+.14*np.cos(5*angle+.2))
        lay('458f30',.67*(d<rim+.021))
        lay('b6cc69',d<rim)
        lay('d3e486',(d<rim-.023)&(np.sin(angle)<0))
    for u,v in [(-.77,.72),(-.63,.79),(.69,-.74),(.77,.58),(-.78,-.48),(.22,.83)]:
        for j in range(6):
            disc(u+.046*np.sin(TAU*j/6),v+.046*np.cos(TAU*j/6),.031,'fffdd9')
        disc(u,v,.036,'ff9c14')

def silk():
    lay('12bbaa')
    u,v=abs(x),abs(y)
    lay('71dfc0',u>v)
    lay('048789',u+v>.95)
    lay('ef6453',(u+v>1.12)&(x*y>0))
    lay('ffbd36',(u+v>1.12)&(x*y<0))
    lay('fff3bc',(abs(u+v-1.1)<.021)|(abs(u+v-.81)<.008))
    lay('ffd886',(abs(u-v)<.028))
    lay('87534e',.5*((abs(u-v)<.013)&((u*13%1)>.5)))
    lay('fff8d2',.65*((abs(edge-.94)<.013)&(((x+y)*11%1)>.44)))
    panel[:]+=(np.sin(x*296)*3+np.sin(y*367)*2)[...,None]

def honey():
    lay('cc5517')
    def cells(shift):
        u=(x-shift+.25)%.5-.25
        v=(y-shift*1.732+.433)%.866-.433
        return np.maximum(abs(u),abs(u)*.5+abs(v)*.866),v
    d1,v1=cells(0)
    d2,v2=cells(.25)
    d=np.minimum(d1,d2)
    v=np.where(d1<d2,v1,v2)
    lay('ff8617',d<.237)
    lay('ffbf21',np.clip(.6+v*3.4,0,1)*(d<.231))
    lay('eb6716',.62*(d>.166))
    lay('ffe76a',d>.193)
    lay('fff2a0',(d>.211)&(v<0))
    lay('cc5c25',d>.239)
    lay('fff7b4',.59*((v<-.064)&(abs(d-.145)<.009)))

def skyfoam():
    lay('68bde9')
    for j in range(5):
        wave=(y+j*.43-.82)+.11*np.cos(5*x+1.6*j)+.065*np.sin(14*x)
        lay('8adfed',wave<0)
        lay('abecf6',wave<-.07)
        lay('edffff',abs(wave)<.021)
        lay('2a9dc9',.53*((wave>.011)&(wave<.092)))
    for j in range(20):
        u,v=rng.uniform(-.85,.85,2)
        fleck(u,v,rng.uniform(.036,.136),'fffedb')
    lay('499fc7',abs(edge-.94)<.016)

def ice(n):
    c,hi,lo={8:('5556a4','9acbff','211950'),10:('60dee1','f0fff4','0081a6'),
             11:('7853bf','ffbceb','302362')}[n]
    lay(c)
    # Fractured, shaded crystal facets.
    first=np.full_like(x,7)
    second=first.copy()
    for j in range(21):
        u,v=rng.uniform(-1.1,1.1,2)
        d=(x-u)**2+(y-v)**2
        pick=d<first
        second=np.where(pick,first,np.minimum(second,d))
        first=np.minimum(first,d)
        panel[pick]=color(c)+np.array(rng.uniform(-25,21,3))
    lay(lo,.35*np.clip(first*2.8,0,1))
    lay(hi,.46*((second-first)<.015))
    lay(hi,.63*((second-first)<.004))
    if n==8:
        for k in [-1,1]:
            path=[(k*.81,-1),(k*.59,-.39),(k*.79,-.42),(k*.45,.12),(k*.66,.06),(k*.42,.87)]
            for p,q in zip(path,path[1:]):
                line('7c6cff',*p,*q,.066,.48)
                line('deffff',*p,*q,.016)
    if n==10:
        for j in range(6):
            t=TAU*j/6
            u,v=np.cos(t),np.sin(t)
            line(hi,0,0,.82*u,.82*v,.013,.95)
            for k in (-1,1):
                line(hi,.42*u,.42*v,.61*u-k*.18*v,.61*v+k*.18*u,.016)
    if n==11:
        for j in range(30):
            fleck(*rng.uniform(-.94,.94,2),rng.uniform(.028,.14),'ffebca')
    lay(hi,(abs(edge-.923)<.021))

def metal(n):
    dark,col,trim={2:('173554','28668a','ffc454'),7:('2c435f','6282a2','ffdf66'),
        12:('47205e','985add','fc8cc4'),13:('0e1c4c','2f4cab','ffba3c'),
        14:('102a49','41719c','64fff3')}[n]
    lay(col)
    grid=(abs(x)%.48<.015)|(abs(y)%.48<.017)
    if n==13:
        grid=(abs(x)%.32<.017)|(abs(y)%.48<.024)
        lay('3b6df5',(.38+.31*np.sin(x*17-y*4)))
        lay('abcfff',.55*((x*30%1)<.05))
        lay('92d1ff',grid)
        lay('ffaf2f',edge>.88)
        lay('fed982',abs(edge-.914)<.023)
    elif n==2:
        wood(n)
        for j in (-1,1):
            lay(dark,abs(x-.56*j)<.098)
            lay('9ab0b2',abs(x-.56*j)<.066)
            lay('edfdef',abs(x-.53*j)<.026)
            for t in [-.72,-.23,.23,.72]:
                bolt(.44*j,t,r=.024)
    elif n==7:
        lay('477396',.67*(abs(x)>.54))
        lay('d3e3e9',.24*grid)
        lay('ffd650',abs(abs(x)-.71)<.027)
        lay('fff5d3',(abs(x)<.031)&((y*2%1)<.62))
        lay('fa473d',edge>.873)
        lay('fff6d3',(edge>.873)&((5*x+3*y)%1>.45))
    else:
        lay('cadddb' if n==14 else 'cf9bf9',edge<.738)
        lay(dark,.35*grid)
        lay(dark,(abs(x)+abs(y)>1.37)|(edge>.851))
        lay(trim,((abs(x)+abs(y)>1.43)&(abs(x)+abs(y)<1.49))|(abs(edge-.795)<.015))
        lay('f5fff5',((abs(x)+abs(y)>1.79)&(abs(x)+abs(y)<1.89)))
        lay(dark,(abs(rad-.54)<.018)|(abs(rad-.65)<.009))
        lay(trim,(abs(rad-.59)<.027)&((a*6/pi%1)>.24))
    for i in (-1,1):
        for v in np.linspace(-.71,.71,5):
            bolt(.939*i,v,trim,.022)
    panel[:]+=((.42-y)*11+np.sin(x*12+y*6)*4)[...,None]

def lacquer():
    lay('a03533')
    t=(y*4+.5)%1
    panel[:]+=(9*t+np.sin(120*t+np.sin(7*x))*4)[...,None]
    lay('421e37',t<.042)
    lay('ed763b',(t>.055)&(t<.088))
    # Fish-scale brocade.
    u=(x+np.floor(y*5)*.189+.19)%.38-.19
    v=y%.2
    q=np.hypot(u,v)
    lay('ffad51',.47*((abs(q-.184)<.01)|(abs(q-.143)<.006)))
    lay('4d2842',edge>.832)
    lay('ffc958',(abs(edge-.9)<.023)|(abs(edge-.789)<.012))
    for i in (-1,1):
        for j in (-1,1):
            fleck(.84*i,.84*j,.17,'fff592')

sheet=np.zeros((N*4,N*4,4),dtype='f')
sheet[:]=1
for k in range(15):
    rng=np.random.default_rng(2576+k)
    panel[:]=0
    if k in [0,4]: wood(k)
    elif k==1: grass()
    elif k==3: silk()
    elif k==5: skyfoam()
    elif k==6: honey()
    elif k in [2,7,12,13,14]: metal(k)
    elif k in [8,10,11]: ice(k)
    else: lacquer()
    # Rolled bevel, highlights and subtle grain on each tread.
    panel[:]+=(rng.normal(0,1.45,x.shape)+4*np.cos(4*x+y)-5*y)[...,None]
    lay('250e34',.22*np.clip((edge-.915)*11,0,1))
    lay('fffbee',.51*((abs(edge-.973)<.011)&(x+y<0)))
    j,i=divmod(k,4)
    sheet[j*N:j*N+N,i*N:i*N+N,:3]=np.pad(np.clip(panel/255,0,1),((P,P),(P,P),(0,0)),mode='edge')

scene=bpy.context.scene
scene.view_settings.view_transform='Standard'
scene.render.image_settings.file_format='WEBP'
scene.render.image_settings.color_mode='RGB'
scene.render.image_settings.quality=95
im=bpy.data.images.new('Treads',width=N*4,height=N*4,alpha=False,float_buffer=True)
im.pixels.foreach_set(np.ascontiguousarray(np.where(sheet[::-1]<=.04045,sheet[::-1]/12.92,((sheet[::-1]+.055)/1.055)**2.4)).ravel())
im.save_render(str(OUT/'treads.webp'),scene=scene)
print('Baked 15 regions, 2048 x 2048')
