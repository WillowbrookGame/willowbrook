"""Paint the visible hemisphere and the seamless nebula in Blender.
All noise, weather, coastlines, stars and city clusters are generated here.
"""
import bpy, numpy as np
from pathlib import Path
PI=np.pi
ROOT=Path(__file__).resolve().parents[2]
rng=np.random.default_rng(271)
def rgb(s):return np.array(list(bytes.fromhex(s)),dtype='f')
def sat(x):return np.clip(x,0.,1.)
def mix(a,b,t):return a+(b-a)*sat(t)[...,None]
def ease(x):
    x=sat(x)
    return x*x*(3.-2.*x)
def noise(x,y,f):
    # Smooth, tileable, two-dimensional value noise.
    n=max(4,int(f))
    table=rng.random((n,n),dtype='f')*2-1
    u=x*n;v=y*n
    i=np.floor(u).astype('i');j=np.floor(v).astype('i')
    a=ease(u-i);b=ease(v-j)
    i%=n;j%=n; k=(i+1)%n;l=(j+1)%n
    return ((table[j,i]*(1-a)+table[j,k]*a)*(1-b)+(table[l,i]*(1-a)+table[l,k]*a)*b).astype('f')
def fbm(x,y,f,rough=.58,n=6):
    return sum(noise(x+.213*i,y+.443*i,f*2**i)*rough**i for i in range(n))
def save(name,colors):
    H,W=colors.shape[:2]
    scene=bpy.context.scene
    scene.view_settings.view_transform='Standard'
    cfg=scene.render.image_settings
    cfg.file_format='WEBP';cfg.color_mode='RGB';cfg.quality=94
    img=bpy.data.images.new(name,width=W,height=H,alpha=False,float_buffer=True)
    pixels=np.ones((H,W,4),dtype='f')
    c=sat((colors[::-1]+rng.uniform(-.7,.7,size=(H,W,1)))/255)
    pixels[:,:,:3]=np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
    img.pixels.foreach_set(pixels.ravel())
    img.save_render(str(ROOT/'game/balloon_climb/art'/f'{name}.webp'),scene=scene)
    print(name,W,H,flush=True)
def coords(w,h):
    return np.meshgrid((np.arange(w,dtype='f')+.5)/w,(np.arange(h,dtype='f')+.5)/h)
def planet():
    x,y=coords(1536,1536)
    x=x*2-1; y=y*2-1
    r=np.hypot(x,y)
    nz=np.sqrt(sat(1-r*r))
    k=np.arcsin(sat(r))/np.maximum(r,.001)
    u=.4*x*k+.8;v=.4*y*k+.32
    sun=-x*.78-y*.59+nz*.36
    d=fbm(u,v,6,n=4); e=fbm(u+.2,v+.86,9,n=4)
    uu=u+.027*d;vv=v+.029*e
    field=fbm(uu,vv,7,.56,7)+.27*noise(u,v,3)-.13
    tide=fbm(uu,vv,16,.53,5)
    sea=mix(rgb('0832a2'),rgb('0472ce'),.57+.44*tide+.14*d)
    sea=mix(sea,rgb('01b9d5'),ease(1+field*3.7))
    sea=mix(sea,rgb('6dfded'),ease(1+field*14.))
    glitter=np.exp(-((x+.41)**2/.045+(y+.33)**2/.023))
    sea+=glitter[...,None]*rgb('ffeabb')*(.6+tide[...,None]*.22)
    high=field+.43*noise(uu,vv,39)
    land=mix(rgb('54c886'),rgb('12897c'),.5+.56*d)
    land=mix(land,rgb('c3d760'),ease(.32-e*.74))
    land=mix(land,rgb('ffe792'),ease(1-field*12)*.91)
    land=mix(land,rgb('6689a7'),ease((high-.55)*1.8))
    land=mix(land,rgb('f8ffff'),ease((high-.93)*4.))
    land+=np.clip((np.roll(high,2,1)-high)*240,-45,40)[...,None]
    image=mix(sea,land,ease(field*145))
    image=mix(image,rgb('e0ffff'),ease((np.abs(y)+d*.035-.81)*9.))
    # Curved fronts with cut-outs, fine cloud streaks and a spiral eye.
    x1=uu-.605;y1=vv-.246
    radius=np.hypot(x1,y1)
    angle=2.9*np.exp(-radius*15)
    a=x1*np.cos(angle)-y1*np.sin(angle)+.36
    b=x1*np.sin(angle)+y1*np.cos(angle)+.23
    clouds=fbm(a+.024*e,b*1.7+.028*d,10,.61,6)
    clouds+=np.exp(-((radius-.041)**2)*640)*.94
    weather=ease((clouds-.32)*1.62)*ease((radius-.002)*170)
    shade=np.roll(weather,(7,5),(0,1))
    image*=1-.32*shade[...,None]
    image=mix(image,mix(rgb('a3cde6'),rgb('fff9ed'),ease(clouds*.63)),weather*.97)
    # Civilisation on the dark coasts.
    lights=(rng.random(sun.shape)>.925)*ease((.52-field)*3)*ease(field*21)*ease((e+.14)*2.8)*(1-weather)
    glow=lights.copy()
    for shift in [1,2,4]:
        glow=(glow*2+sum(np.roll(glow,h,i) for i in [0,1] for h in [shift,-shift]))/6
    night=image*rgb('172252')/255+rgb('080c2e')+(lights+.88*glow*3)[...,None]*rgb('ffc064')
    image=mix(night,image,ease((sun+.19)*2.55))
    image+=np.exp(-(sun+.035)**2*48)[...,None]*rgb('853138')
    image=mix(image,rgb('279dff'),.56*r**6)
    image=mix(image,rgb('77edff'),.82*r**22)
    image=mix(image,rgb('fff9da'),ease((r-.987)*105))
    save('blue_hour',image)
def galaxy():
    x,y=coords(1536,768)
    dust=fbm(x,2*y,6,n=7)
    fold=.41+.18*np.sin(x*PI*2+.4)+dust*.042
    size=np.abs(y-fold)
    cloud=fbm(x+.03*dust,y,12,n=6)
    sky=mix(rgb('030a27'),rgb('27144c'),.5+dust*.39)
    sky=mix(sky,mix(rgb('2062ab'),rgb('7f46c6'),.5+.62*cloud),np.exp(-size*9)*(.95+.38*dust))
    sky+=np.exp(-size*31)[...,None]*mix(rgb('28b9ff'),rgb('fe6893'),dust*.7+.4)
    sky+=np.exp(-np.abs(y-fold+.027)*68)[...,None]*rgb('ffb4ac')*.55
    sky=mix(sky,rgb('040826'),ease((np.abs(y-.5)-.36)*8))
    for i in range(3800):
        a=rng.integers(10,1526);b=rng.integers(50,718)
        light=rgb(rng.choice(['d6e6ff','ace4ff','f5fcff','ffcaaa']))
        sky[b,a]+=light*rng.uniform(.4,1.35)
        if i%17: continue
        dx=x[b-8:b+9,a-8:a+9]*1536-a-.5
        dy=y[b-8:b+9,a-8:a+9]*768-b-.5
        sky[b-8:b+9,a-8:a+9]+=light[..., :]*(np.exp(-(dx**2+dy**2)*.09)*.45+np.exp(-np.abs(dx*dy)*2-np.hypot(dx,dy)*.49)*.95)[...,None]
    save('velvet',sky)
planet()
galaxy()
