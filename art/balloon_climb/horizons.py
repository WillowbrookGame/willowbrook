"""Paint the 360-degree sky textures in Blender. No source imagery or add-ons.
Run in background from the Godot project, optional region numbers after --.
"""
import sys
from pathlib import Path

import bpy
import numpy as np
from math import pi, radians

OUT = Path(__file__).resolve().parent / 'skies'
OUT.mkdir(exist_ok=True)
W, H = 2048, 1024
TAU = pi * 2
x = (np.arange(W, dtype='f')[None, :] + .5) / W - .5
y = ((np.arange(H, dtype='f')[:, None] + .5) / H - .5) * 180
# Concentrate texels in the forward view. The dome uses the same mapping.
x = x*(.43+2.28*x*x)
y = y*(.65+.35*(y/90)**2)
longitude = x * 360
# Four swatches from zenith to low cloud sea, a light source and a shadow.
RAMPS = [
    '0871dc 49cdf7 fff7ce 36b5cc fff8af 79a6db',
    '2976e2 78dbfe fff1ab 6db4e4 fff0a8 7798d7',
    '3854c6 64cfff ffd9c7 7599df fff2ab 8f86ce',
    '007bbd 4bdeeb fff1b8 439fbd fff09c 72acd0',
    '6845be ee8eac ffc390 b16096 ffd379 ab6197',
    '1547b8 329af4 92fbff 346dde fffff0 558cd5',
    '904591 fc8373 ffdd79 cc6396 ffee87 c36291',
    '0c259b 1469df 83fbff 4249ac e0fcff 405abb',
    '120a47 4032a3 a987ed 211a55 e883fb 302265',
    '270a66 9a397a ff9551 42216c ffd274 5f266a',
    '050b33 14255c 15bfa8 111944 81ffee 15306c',
    '080721 141657 7359cb 072c67 47baff 434ba0',
    '090a29 24114b 743295 065289 ec7ab5 69488a',
    '050521 371550 d1564f 301867 ff923d 3e3397',
    '02051e 181055 3f4caa 1144ac 63cef4 493e9b',
]

def color(hexcode):
    return np.array(list(bytes.fromhex(hexcode)), dtype='f')

def sat(v):
    return np.clip(v, 0, 1)

def mix(a, b, t):
    return a + (b - a) * sat(t)[..., None]

def smooth(t):
    a = sat(t)
    return a * a * (3 - 2 * a)

def noise(nx, ny, offset=0):
    """Interpolated random lattice. Longitude wraps exactly at the back seam."""
    grid = rng.uniform(-1, 1, (ny + 1, nx)).astype('f')
    u = (x + .5) * nx + offset
    v = (y + 90) * (ny / 180)
    i, j = np.floor(u).astype('i'), v.astype('i')
    a, b = smooth(u - i), smooth(v - j)
    p = grid[j, i % nx] * (1-a) + grid[j, (i+1) % nx] * a
    q = grid[j+1, i % nx] * (1-a) + grid[j+1, (i+1) % nx] * a
    return p*(1-b) + q*b

def ridge(n):
    t = (x + .5)*n
    a = t.astype('i')
    v = rng.uniform(-1, 1, n).astype('f')
    return v[a]*(1-(t-a)) + v[(a+1)%n]*(t-a)

def stars(img, count):
    for k in range(count):
        u, v = rng.integers(10,W-10), rng.integers(260,865)
        r = rng.uniform(.36,1.1) if k%23 else rng.uniform(1.3,2)
        size = int(r*4+1)
        d = np.arange(-size,size+1,dtype='f')
        dx, dy = d[None,:], d[:,None]
        l = (dx**2+dy**2)/r**2
        fall = np.exp(-l*1.8) + .13*np.exp(-l*.12)
        if r>1.2:
            fall += .65 * (np.exp(-dx**2-dy**2*.09) + np.exp(-dy**2-dx**2*.14))
        img[v-size:v+size+1,u-size:u+size+1] += fall[...,None]*rng.uniform(.35,1.15)*color(['b4eaff','ffe0ac','fcf3ff'][k%3])

def space(img, n, hue, shade):
    path = 14*np.sin(x*TAU*3+.65*n)+5
    cloud = noise(9,9)+.53*noise(24,15)+.23*noise(64,30)+.09*noise(185,96)
    dust = np.exp(-((y-path+cloud*5)/13)**2)*sat(.43+.4*cloud)
    img += dust[...,None]*(hue*.54)
    img += (sat(.17-cloud*.27)*np.exp(-((y+path)/14)**2))[...,None]*color('47278c')
    stars(img, 2600 if n!=10 else 1300)
    # Trails of the meteor shower. The ribbons taper away from a white core.
    if n==11:
        for a,b,length in [(-39,-7,20),(-34,-12,8),(24,1,18),(47,-16,27),(34,-9,13),(-95,-4,14),(142,0,31)]:
            u = longitude-a
            v = y-b-u*.51
            trail = sat(1-u/length)*sat(1+u*4)
            light = np.exp(-(v/.2)**2)*trail + np.exp(-(v/.85)**2)*trail*.38 + np.exp(-u*u-v*v)*.85
            img += light[...,None]*color('8cfcff')
    if n==10:
        for k in range(3):
            wave = 5*np.sin(x*TAU*6+k*1.45)+3*np.sin(x*TAU*11+1.5*k)
            v = y+10-7*k-wave
            lines = (.73+.11*np.sin(x*TAU*40)+.09*np.sin(x*TAU*181)+.045*np.sin(x*TAU*480))
            mask = (sat((v+.48)*1.7)*np.exp(-np.maximum(v,0)/10)*lines)
            tint = mix(color(['2afbbf','1ba8b4','9476ef'][k]), color('c641ff'), v/23)
            img += mask[...,None]*tint
        return img
    # A second world hanging over the limb, with self-shadowed ice rings.
    cx, cy, r = {11:(-28,2,5),12:(33,-4,10),13:(-37,3,6),14:(-27,-3,10)}[n]
    u,v = (longitude-cx)/r,(y-cy)/r
    rr = u**2+v**2
    z = np.sqrt(sat(1-rr))
    h = v*.94+u*.342
    daylight = sat((-.68*u+.56*v+.41*z+.22)*1.35)
    albedo = ['b8cdff','ed82b4','6c62a2','ffae7a'][n-11]
    bands = .9+.055*np.sin(h*17+z)+.04*np.sin(h*29)+.035*np.sin(h*96)
    lit = mix(color('21194e'), color(albedo), daylight*bands)
    lit += (daylight*sat((rr-.72)*3.5))[...,None]*color('ffe896')
    img += np.exp(-abs(rr-1)*2.9)[...,None]*color('533882')
    img = mix(img,lit,(1-rr)*90)
    if n in [12,14]:
        rad = np.sqrt((u*.94-v*.342)**2+(h*4.6)**2)
        gap = ((rad>1.34)&(rad<1.71))|((rad>1.76)&(rad<1.87))|(abs(rad-2)<.025)
        mask = gap&((rr>=1)|(h<0))
        ring = mix(color('fb9489'),color('fff3c1'),.45+.34*np.cos(rad*48)+.21*np.sin(rad*115))
        img = mix(img,ring*sat(.88-u[...,None]*.21),mask.astype('f'))
    return img

def earth(img,n):
    d = y + [28,23,17,20][n-11] + 14*(1-np.cos(x*TAU*2+.39*(n-12)))
    night = n==13
    sunrise = np.exp(-((longitude-24)/18)**2) if night else 0.
    air = color('6976ff') if night else color('48cbff')
    img += np.exp(-abs(d/3.2))[...,None]*air*.81
    img += np.exp(-abs(d/.53))[...,None]*color('edffff')
    img += (sunrise*np.exp(-abs(d/5.5)))[...,None]*color('fff391')
    mask = sat((-d-1)/35)
    ocean = mix(color('334999' if night else '3ce3ff'),color('091034' if night else '083276'),mask**.57)
    coast = noise(20,25)+.43*noise(55,69)+.18*noise(155,167)+.1*noise(389,488)
    land = mix(color('3265af' if night else '5affea'),color('161943' if night else '276592'),mask)
    sea = mix(ocean,land,sat((coast-.33)*90)*.84)
    if night:
        lights = sat(1.2-abs(coast-.48)*5)*sat(noise(90,110)*2+.4)*sat(noise(820,390)*1.5)
        sea += lights[...,None]*color('ffbc52')
        sea += (sunrise*np.exp(-abs(d/11)))[...,None]*color('e66448')
    else:
        wisps = noise(38,111)+.6*noise(87,250)+.32*noise(250,530)+.2*noise(440,590)
        sea = mix(sea,color('c2f6ff'),sat(wisps*1.36-.25)*(.92-.57*mask))
    sea = mix(sea,color('ffdbc3' if night else 'e8fffe'),sat(1+(d+1)/3)**3)
    return mix(img,sea,sat(-d-.8))

def cumulus(img,n,rim,shade,sun):
    """Layer lit billows. Evaluate normals once here, at bake time."""
    warm = n in (4,6,9)
    deep = n in (8,9,10)
    high = color('fff6d9' if warm else 'f5ffff')
    edge = color('fff5ce' if warm else 'fffefe')
    if deep:
        high = [color('b899ec'),color('fc9c78'),color('5383b6')][n-8]
        edge = [color('f5c1ef'),color('ffdc9e'),color('64eccf')][n-8]
    amp = noise(34,35)+.5*noise(89,86)+.18*noise(175,192)+.09*noise(350,368)
    mist = noise(170,390)+.55*noise(40,190)
    img += (np.exp(-((y+8)/6)**2)*sat(mist-.16))[...,None]*color('ffeecb')*.12
    for layer in range(4):
        height = -13-layer*9.5 - (3 if deep else 0)
        mass=np.full((H,W),-8,dtype='f')
        light=np.zeros_like(mass)
        base=rng.uniform(0,36)
        for j in range(14):
            u=base+j*26-180+rng.uniform(-4,4)
            h=height+rng.uniform(-2,2)
            scale=rng.uniform(.55,1.27)*(.91+layer*.12)
            if abs(u)<18:scale*=.62
            for k in range(-4,5):
                r=scale*(8-abs(k)*1.27)*rng.uniform(.68,1.29)
                cx=u+k*scale*3.56
                cy=h+scale*(2-abs(k))*.93+rng.uniform(-1,1)
                ix=np.where(abs(longitude[0]-cx)<r*1.66+2)[0]
                iy=np.where(abs(y[:,0]-cy)<r*1.3+3)[0]
                if not ix.size or not iy.size:continue
                region=np.s_[iy[0]:iy[-1]+1,ix[0]:ix[-1]+1]
                pu=(longitude[:,region[1]]-cx+.55*amp[region])/(r*1.36)
                pv=(y[region[0]]-cy+.62*amp[region])/r
                depth=1-(pu*pu+pv*pv)
                value=depth*r
                pick=value>mass[region]
                l=sat(.41+pv*.47+pu*.24+.12*amp[region])
                light[region]=np.where(pick,l,light[region])
                mass[region]=np.maximum(mass[region],value)
        # Rim light and multiple scattering in the shadowed folds.
        ink=mix(shade,high,light**1.2)
        ink=mix(ink,edge,sat(1.15-mass*1.35)*sat(light*1.7-.46)*.94)
        ink=mix(ink,rim,.09+.085*(3-layer))
        img=mix(img,ink,sat(mass*2.4)*sat((y-height+8)/6)*.91)
    sun_x=[27,-25,34,-34,22,-27,32,22,-35,27,25][n]
    angle=np.arctan2(longitude-sun_x,9-y)
    streak=sat(.36+.4*np.sin(angle*36)+.31*np.sin(angle*14)+.18*np.sin(angle*57))
    img+=((streak**2)*np.exp(-((longitude-sun_x)*.023)**2)*sat((-y+3)/20)*sat((52+y)/23))[...,None]*sun*.11
    return img

def paint(n):
    global rng
    rng = np.random.default_rng(777+n)
    zen,upper,rim,low,sun,shadow = map(color,RAMPS[n].split())
    height = [-6,-4,-6,-6,-5,-9,-6,-9,-11,-10,-17,-20,-21,-19,-18][n]
    a = y-height
    img = mix(upper,zen,1-np.exp(-np.maximum(a-12,0)/18))
    img = mix(rim,img,1-np.exp(-np.maximum(a,0)/8.5))
    img = mix(img,low,1-np.exp(-np.maximum(-a,0)/12))
    img = np.repeat(img,W,axis=1)
    if n>=10:
        img = space(img,n,sun,shadow)
        if n>10:
            return earth(img,n)
    else:
        if n in (8,9): stars(img,950)
        sun_x = [27,-25,34,-34,22,-27,32,22,-35,27][n]
        sun_y = [4,6,3,4,0,6,-1,5,-3,-5][n]
        r = np.hypot(longitude-sun_x,y-sun_y)
        radius = [4,5,5,5,7,4,7,4,6,10][n]
        img += np.exp(-r[...,None]**2/280)*sun*.44
        img = mix(img,color('fffddf' if n!=8 else 'fff5ff'),(radius-r)*5)
        # Strata of curled, flat-bottomed cumulus with sunlit lips.
        for k in range(3):
            width=19+7*k
            base=height+10-k*7+ridge(width-4)*5
            q = noise(width,8) + .4*noise(width*3,18)+.16*noise(105,48)
            z = y-base
            form = q + .07 - np.maximum(z/9,-z/1.65)**1.6
            top = mix(shadow, color('fff8e8') if n<8 else rim,sat(.56+.055*z+.17*k-.17*(n==8)))
            cream = mix(top, color('ffffec') if n<8 else sun,sat(.95-form*6)*sat(z+.03)*.89)
            img = mix(img,cream,sat(form*15)*(.34+.12*k))
    if n in (0,1,2,3,8,10):
        # Distant paper mountain ranges. Their reflections give the horizon depth.
        for j in range(3):
            level = height-3-5*j
            peaks = 8*ridge(29+j*7)+4*ridge(88)+1.25*ridge(196)
            top = level+peaks
            tint = color(('2569a2','485da0','575eba','157f97','2e205d','081f4a')[(0,1,2,3,8,10).index(n)])
            v = mix(tint,rim,sat(.6-j*.17+(level-y)*.028))
            if n in (1,2,10):
                v = mix(v,color('dcfcff') if n!=10 else color('46bcbf'),sat((y-level-3-ridge(99)*2)*6)*.55)
            img = mix(img,v,sat((top-y)*6))
    return cumulus(img,n,rim,shadow,sun)

scene=bpy.context.scene
scene.view_settings.view_transform='Standard'
scene.render.image_settings.file_format='WEBP'
scene.render.image_settings.color_mode='RGB'
scene.render.image_settings.quality=90
scene.render.dither_intensity=0
im=bpy.data.images.new('Painted horizon',width=W,height=H,alpha=False,float_buffer=True)
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
for n in map(int,args) if args else range(15):
    pixels=np.ones((H,W,4),dtype='f')
    rgb=paint(n)
    # The poles converge to a single colour in every direction.
    rgb=mix(rgb,color(RAMPS[n].split()[0 if n>10 else 3]),sat((abs(y)-63)/24))
    rgb=sat((rgb+rng.uniform(-.58,.58,size=(H,W,1)))/255.)
    pixels[:,:,:3]=np.where(rgb<=.04045,rgb/12.92,((rgb+.055)/1.055)**2.4)
    im.pixels.foreach_set(pixels.ravel())
    im.save_render(str(OUT/f'horizon_{n:02}.webp'),scene=scene)
    print('Sky',n,flush=True)
