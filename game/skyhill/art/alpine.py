"""Static alpine scenery for Skyhill. Called by build_skyhill_art.py, never at runtime."""
from bisect import bisect_right
from math import cos, sin, tau, hypot
from random import Random

UP = (0, 1, 0)
CREAM = "fff1ba"
TEAL = "18777b"
RED = "da4736"


def band(mesh, x, z, low, high, colors):
    """Join two contours, with the outward normal relative to their center."""
    for i, a in enumerate(low):
        j = (i + 1) % len(low)
        mesh.quad(a, low[j], high[j], high[i], colors[i % len(colors)], (a[0]-x, 0, a[2]-z))


def oval(x, y, z, rx, rz, n=8, angle=0):
    return [(x+rx*cos(i*tau/n+angle), y, z+rz*sin(i*tau/n+angle)) for i in range(n)]


def fan(mesh, rim, peak, colors):
    for i, point in enumerate(rim):
        mesh.tri(point, rim[(i+1) % len(rim)], peak, colors[i % len(colors)], UP)


def peaks(m, rng):
    # A continuous skirt behind the playable boundary. The ridgeline alternates
    # between foreground spurs and high glaciated summits in all four directions.
    count = 62
    for layer in range(2):
        lower = []
        middle = []
        snow = []
        crest = []
        for i in range(count):
            a = i*tau/count
            dx, dz = cos(a), sin(a)
            reach = min(248/max(abs(dx), .01), 215/max(abs(dz), .01))
            r = reach + layer*58
            h = (rng.uniform(36, 60) if i%4 else rng.uniform(65, 94)) + layer*28
            def point(distance, y, shift):
                return (46+distance*dx-shift*dz, y, -75+distance*dz+shift*dx)
            lower.append(point(r-9, -14, 0))
            middle.append(point(r+21, h*.42, rng.uniform(-7, 7)))
            snow.append(point(r+46, h*(.82 if i%4 else .67), rng.uniform(-5, 5)))
            crest.append(point(r+60, h, rng.uniform(-5, 5)))
        colors = [("377672","428675","55896f","3f7771"),
                  ("456f7e","487b86","6c9694","56828e"),
                  ("bbe1eb","fff9df","e1f5ef","94c0d5")]
        for k, (low, high) in enumerate(zip((lower,middle,snow),(middle,snow,crest))):
            for i, a in enumerate(low):
                j = (i+1) % count
                pal = colors[1] if k==2 and max(high[i][1],high[j][1])<74 else colors[k]
                m.quad(a,low[j],high[j],high[i],rng.choice(pal),(46-a[0],0,-75-a[2]),rng.choice(pal))
    # Soft-edged banks of warm ivory clouds carved from a few broad facets.
    for i in range(14):
        a = tau*(i+.3)/14
        x, y, z = 46+326*cos(a), rng.uniform(91,131), -75+308*sin(a)
        for dx, dy, scale in [(-11,0,9),(0,4,14),(13,1,10),(22,-1,6)]:
            cx, cz = x+dx*sin(a),z-dx*cos(a)
            lo = oval(cx,y-5,cz,scale*.77,scale*.77,7)
            mid = oval(cx,y+dy,cz,scale,scale,7)
            band(m,cx,cz,lo,mid,["c4e1ec","d3e6eb"])
            fan(m,mid,(cx,y+dy+scale*.68,cz),["fffdf1","f2fcfa"])
            for k,p in enumerate(lo):
                m.tri(p,lo[(k+1)%7],(cx,y-5.7,cz),"c9e2ea",(0,-1,0))


def balloon(m, box, x, y, z, color, accent):
    # Keep the floating silhouettes beyond the flying area.
    def hoop(dy,r):
        return oval(x,y+dy,z,r,r,12)
    rows = [hoop(h,r) for h,r in [(3,1.5),(8,5.6),(12,7),(16,6),(19,3),(19.6,.4)]]
    for j,(a,b) in enumerate(zip(rows,rows[1:])):
        band(m,x,z,a,b,[color,CREAM,color] if j!=2 else [accent,color,accent])
    fan(m,rows[-1],(x,y+19.7,z),[color])
    box(m,x,y,z,2.4,1.7,2.4,"965533")
    box(m,x,y+.85,z,2.6,.3,2.6,"6a402d")
    for side in [-1,1]:
        box(m,x+side,y+2,z,.12,2.5,.12,"805339")


def field(m, rng):
    # The painted stripes follow the actual runway. Share edges with the turf
    # rather than stacking translucent decals or flickering coplanar patches.
    y = .35
    xs = [-47,-32,-18,-10,-4,-3.6,3.6,4,10,18,32,47]
    for i,(x,xx) in enumerate(zip(xs,xs[1:])):
        cuts = [-53.5] + [-43 + j*5.25 for j in range(17)] + [53.5]
        for j,(z,zz) in enumerate(zip(cuts,cuts[1:])):
            if i==5 and 1<=j<=16:
                color = ["a0c75c","abd069"][j%2]
            elif i in (4,6) and 1<=j<=16:
                color = CREAM if j%2 else "f6b33d"
            elif i in (3,4,6,7):
                color = ["80af4a","89b84e"][j%2]
            else:
                color = rng.choice(["76a94c","7eb150","77ac49","79ae4e"])
            m.quad((x,y,z),(xx,y,z),(xx,y,zz),(x,y,zz),color,UP)
    for sign in [-1,1]:
        for z in (-40,-37,-34,34,37,40):
            m.quad((0,y+.026,z-1.7),(sign*3,y+.026,z),(sign*3,y+.026,z+1),
                   (0,y+.026,z-.7),CREAM,UP)
    for z in range(-31,30,5):
        if abs(z)<9:
            continue
        m.quad((-.18,y+.025,z),(.18,y+.025,z),(.18,y+.025,z+2.5),(-.18,y+.025,z+2.5),CREAM,UP)


def tarn(m, rng):
    x,z = 112,-100
    rim = []
    for i in range(35):
        a = tau*i/35
        r = .84 + .08*sin(3*a) + .06*cos(5*a) + rng.uniform(-.03,.03)
        rim.append((31*cos(a)*r,47*sin(a)*r))
    last = None
    for scale, y, palette in [
        (1.12,-.23,("699653","7aae5b")), (1.07,.14,("d8b97b","f1da95")),
        (1.0,-.035,("7adaca","66ccbb")), (.9,-.035,("33adb2","38b6b7")),
        (.66,-.035,("188ca4","218fa5"))]:
        row = [(x+dx*scale,y,z+dz*scale) for dx,dz in rim]
        if last:
            for i,a in enumerate(row):
                j=(i+1)%len(row)
                m.quad(last[i],last[j],row[j],a,rng.choice(palette),UP)
        last=row
    fan(m,last,(x,-.035,z),("238ba1","268ea7","238aa3"))
    for _ in range(49):
        dx,dz = rng.uniform(-18,18),rng.uniform(-31,31)
        if hypot(dx/20,dz/31)<1:
            fan(m,oval(x+dx,.012,z+dz,rng.uniform(.45,1.8),.13,4),(x+dx,.015,z+dz),["83dada"])


def islands(m):
    # Share solid geometry with the village so the pilot can land by the light.
    x,z=112,-100
    for dx,dz,r in [(6,-14,6),(-10,9,3.2),(1,-7,1.8)]:
        rim=oval(x+dx,-.09,z+dz,r*1.24,r,8)
        top=oval(x+dx,1,z+dz,r*.96,r*.82,8)
        band(m,x+dx,z+dz,rim,top,["9e8868","726f60","dac185"])
        fan(m,top,(x+dx,1.12,z+dz),["86ab49"])


def lighthouse(m, box):
    x,z=118,-114
    rows = [(1,2.5),(2.1,2.4),(5,2.1),(7.7,1.87),(10.8,1.64),(13.5,1.5),
            (13.6,2.2),(14.2,2.2),(14.3,1.45),(16.8,1.45),(16.9,2),(18.5,.22)]
    for (y,r),(yy,rr),color in zip(rows,rows[1:],
            ["63666a",CREAM,RED,CREAM,RED,"314a52","364650","374250","ffcd53","923d39",RED]):
        band(m,x,z,oval(x,y,z,r,r),oval(x,yy,z,rr,rr),[color])
    for i in range(8):
        a = i*tau/8
        box(m,x+1.44*cos(a),15.5,z+1.44*sin(a),.14,2.75,.14,"4c3942")
    box(m,x,19,z,.14,2.2,.14,"6c4b3c")
    box(m,x+1.1,19.5,z,2.12,1,.12,"f5ad31")
    for h in (4,9):
        box(m,x,h,z+(2.1 if h==4 else 1.75),.63,1.1,.16,"25545a")


def chalet(m, box, x, y, z, s, roof, tower=False):
    def block(dx,dy,dz,w,h,d,color):
        box(m,x+dx*s,y+dy*s,z+dz*s,w*s,h*s,d*s,color)
    block(0,1.45,0,7,5.1,5.4,("ffde94","f8f1ca","ffc57e","f9ebd6")[int(x)%4])
    block(0,.34,0,7.15,1.1,5.55,"925132")
    block(0,3.8,0,7.4,.42,5.65,"784036")
    for side in (-1,1):
        a=x+side*4.4*s
        m.quad((a,y+3.6*s,z-3.5*s),(a,y+3.6*s,z+3.5*s),
               (x,y+6.8*s,z+3.5*s),(x,y+6.8*s,z-3.5*s),roof,UP)
        # Glazed windows and painted sills face both the valley and the ridge.
        for face in (-1,1):
            zf=z+face*2.7*s
            if side==1:
                m.tri((x-3.55*s,y+4*s,zf),(x+3.55*s,y+4*s,zf),
                      (x,y+6.79*s,zf),"945541",(0,0,face))
            block(side*2.12,2,face*2.75,1.22,1.5,.16,"276070")
            block(side*2.12,1.19,face*2.8,1.55,.21,.3,RED)
        block(side*4.4,3.52,0,.2,.29,7,"853b30")
        block(side*3.5,2,0,.16,1.54,1.68,"28636e")
        block(0,1.36,side*2.78,1.36,2.8,.24,"713e32")
    block(2.2,5,-1,.82,2.56,.88,"87483b")
    if tower:
        block(0,6.3,0,3.9,9.0,3.9,"ffdf98")
        block(0,10.3,0,4.25,.34,4.25,"7a4437")
        block(0,8.68,0,1.46,2.23,4.12,"314654")
        block(0,8.68,0,4.12,2.23,1.46,"314654")
        fan(m,oval(x,y+10.54*s,z,3.95*s,3.95*s,4,tau/8),(x,y+16.1*s,z),[roof])
        block(0,16.56,0,.15,2.1,.15,"704632")
        block(.94,17.19,0,1.85,.78,.1,"febe37")


def surface(grid):
    """Height on the very same triangle split used by the valley collision."""
    xs=[v[0] for v in grid[0]]
    zs=[row[0][2]-63 for row in grid]
    def height(x,z):
        if abs(x)<=47 and abs(z+125)<=53.5:
            return 0
        i=max(0,min(len(xs)-2,bisect_right(xs,x)-1))
        j=max(0,min(len(zs)-2,bisect_right(zs,z)-1))
        u=(x-xs[i])/(xs[i+1]-xs[i])
        v=(z-zs[j])/(zs[j+1]-zs[j])
        a,b=grid[j][i][1],grid[j+1][i+1][1]
        t=grid[j][i+1][1] if u>v else grid[j+1][i][1]
        return a*(1-max(u,v))+b*min(u,v)+t*abs(u-v)-3.5
    return height


def grove(m, height, rng, cx, cz, radius, number, autumn=False):
    # No per-tree nodes. Each conifer has two tiers and a single ground shadow.
    for _ in range(number):
        a = rng.random()*tau
        r = radius*rng.random()**.5
        x,z = cx+cos(a)*r,cz+sin(a)*r
        y=height(x,z)
        h=rng.uniform(3.2,9.2)
        w=h*rng.uniform(.17,.27)
        if (abs(x)<16 and -183<z<-43) or (x-112)**2/32**2+(z+100)**2/48**2 < 1.02:
            continue
        amber=autumn and rng.random()<.58
        crown = ["d96e29","ed952c","ffb53c"] if amber else rng.choice([
            ["1c655b","237861","36895e"],["337240","519340","65a347"],["185552","246357","387961"]])
        shade=[(px,height(px,pz)+.055,pz) for px,_,pz in oval(x-.45*w,y,z-.42*w,w*1.45,w,6)]
        fan(m,shade,(x,y+.052,z),["44794b"])
        band(m,x,z,oval(x,y-.45,z,.15*w,.15*w,4),oval(x,y+.3*h,z,.10*w,.10*w,4),["7f4938"])
        if amber:
            bottom=oval(x,y+.22*h,z,.65*w,.65*w,6)
            middle=oval(x,y+.57*h,z,1.25*w,1.25*w,6)
            band(m,x,z,bottom,middle,crown)
            fan(m,middle,(x,y+h,z),["f29031","ffb635","ffc242"])
        else:
            fan(m,oval(x,y+h*.20,z,w,w,6),(x,y+h*.75,z),crown)
            fan(m,oval(x,y+h*.48,z,.8*w,.8*w,6,.44),(x,y+h,z),crown[1:])


def trail(m, height, points, width):
    last = None
    for a,b in zip(points,points[1:]):
        dx,dz=b[0]-a[0],b[1]-a[1]
        length=hypot(dx,dz)
        steps=max(2,int(length/2))
        for i in range(steps+1):
            if i==0 and last: continue
            row=[]
            for sign in (-1,1):
                x=a[0]+dx*i/steps+sign*width*dz/length
                z=a[1]+dz*i/steps-sign*width*dx/length
                row.append((x,height(x,z)+.056,z))
            if last: m.quad(*last,*reversed(row),"d5ae70",UP)
            last=row


def build(Mesh, box, grid):
    rng = Random(4208)
    sky = Mesh()
    peaks(sky,rng)
    for spec in [(-71,56,-286,RED,"ef8644"),(-110,76,-303,TEAL,"44baba"),
                 (137,69,-281,"f79528",RED),(284,40,-79,RED,"fead28"),
                 (-191,50,-53,"ef8739",RED),(59,55,134,TEAL,"45baba")]:
        balloon(sky,box,*spec)
    sky.save("distant-ridges")
    meadow=Mesh()
    field(meadow,rng)
    meadow.save("landing-field")
    terrain=surface(grid)
    lake=Mesh()
    tarn(lake,rng)
    lake.save("alpine-lake")
    village=Mesh()
    islands(village)
    lighthouse(village,box)
    for x,z,s,color,tower in [
        (-15,-194,1.32,RED,True),(-29,-189,1,"a73f39",False),(-3,-188,.87,TEAL,False),
        (15,-197,1.22,RED,False),(29,-191,.86,"f08139",False),(-44,-197,1.25,TEAL,False),
        (51,-163,1.06,RED,False),(62,-158,.8,TEAL,False),
        (-55,-114,1.13,"cb4331",True),(-68,-125,.89,RED,False),(-57,-99,.82,"ed742f",False),
        (146,-83,1.11,RED,False),(155,-94,1.35,TEAL,False),(150,-109,.93,RED,False),
        (110,-158,.98,RED,False),(96,-162,1.33,TEAL,False)]:
        chalet(village,box,x,terrain(x,z),z,s,color,tower)
    village.save("alpine-village",collision=True)

    greens=Mesh()
    for points in [
        [(-44,-197),(-27,-182),(-1,-181),(19,-185),(46,-180),(51,-163),(62,-158),(83,-151),(98,-157),(110,-158)],
        [(-26,-182),(-49,-158),(-51,-129),(-55,-114),(-57,-99),(-65,-79),(-83,-62),(-90,-20)],
        [(110,-158),(131,-154),(148,-122),(150,-109),(155,-94),(146,-83),(134,-66),(141,-49),(156,-18),(170,32)],
        [(51,-163),(60,-131),(71,-116),(65,-86),(70,-55),(91,-24),(116,-18),(141,-49)]]:
        trail(greens,terrain,points,1.26)
    for spec in [
        (-88,-42,21,24),(-53,-24,12,15),(-36,-40,8,9,True),(-34,-6,9,10),
        (45,-40,10,10,True),(50,-18,11,9),(46,-57,7,8),
        (43,20,16,14,True),(76,29,21,18),(178,0,34,27),(198,-130,26,27),
        (173,-164,22,15,True),(156,-62,11,13,True),(71,-62,8,8,True),
        (90,-154,11,10,True),(130,-164,14,14),(106,-194,21,15),(72,-186,17,17),
        (-21,-206,19,14),(13,-206,20,14),(-67,-174,23,17),(-87,-112,20,18,True),
        (-76,-133,11,15),(-41,-147,10,11,True),(-29,-89,9,7,True),
        (38,-104,11,12,True),(26,-163,9,7),(24,-76,6,6),
        (-8,49,12,10),(5,38,9,7,True),(-64,39,18,19)]:
        grove(greens,terrain,rng,*spec)
    # Bands of lupines beside the field. Spread blossoms in clumps outside
    # the runway so the painted cues stay legible even on the smallest view.
    for side in (-1,1):
        for j in range(17):
            x,z=side*rng.uniform(11,32),rng.uniform(-175,-81)
            color=rng.choice(["fff3bc","fcbe33","f39432","ce8ade"])
            for _ in range(6):
                px,pz=x+rng.uniform(-2.5,2.5),z+rng.uniform(-1.5,1.5)
                fan(greens,oval(px,.04,pz,.33,.30,4),(px,.5,pz),[color])
    greens.save("high-pastures")


def paint_deck(m, box):
    # Paint and bunting are all part of the deck's single opaque surface.
    for side in (-1,1):
        box(m,side*6.34,.08,0,.22,.91,12.04,"77452f")
        box(m,side*6.34,.56,0,.28,.11,12.04,"ffb237")
        for n in range(6):
            box(m,side*1.64,.58,1.4-n*1.25,.09,.012,.88,CREAM)
        for z in (-.2,-1.18,-2.16):
            m.quad((0,.59,z-.65),(side*.89,.59,z-.12),(side*.89,.59,z+.2),
                   (0,.59,z-.33),CREAM if z<-.3 else "ffb230",UP)
        # Keep the cable-car gate clear on the left and sight lines open aft.
        for z in [-5.38,-2.24,1.0,5.62]:
            if side<0 and z==1.0:
                continue
            box(m,side*6.27,1.08,z,.17,1.04,.17,"804d38")
            box(m,side*6.27,1.61,z,.23,.11,.23,"efa431")
        end = -2.24 if side<0 else 5.62
        box(m,side*6.27,1.41,(end-5.38)/2,.17,.11,end+5.38,"975633")
        for i in range(5 if side<0 else 17):
            z = -5.3+i*.64
            x=side*6.22
            color=[TEAL,"ffb230",RED,CREAM][i%4]
            for normal in (-1,1):
                m.tri((x,1.37,z),(x,1.37,z+.58),(x-.03, .98,z+.28),color,(normal,0,0))
        # Mounting flags stay outside the swept wingspan.
        x=side*5.35
        box(m,x,1.84,-5.7,.09,2.55,.09,"744736")
        box(m,x,3.15,-5.7,.2,.17,.2,CREAM)
        for normal in (-1,1):
            for k,color in enumerate(["e04639","ffb230"]):
                a,b=3.02-k*.47,2.61-k*.47
                m.tri((x,a,-5.7),(x,b,-5.7),(x+side*.85,(a+b)*.5,-5.78),color,(0,0,normal))
    box(m,0,.19,0,12.6,.27,11.93,"643831")
    # Small painted compass on the boards behind the pilot.
    rim=oval(0,.586,2.65,.79,.79,16)
    fan(m,rim,(0,.586,2.65),["246364"])
    for i in range(8):
        a=tau*i/8
        r=.71 if i%2==0 else .38
        tip=(r*cos(a),.598,2.65+r*sin(a))
        middle=(0,.598,2.65)
        for side in (-1,1):
            m.tri(tip,middle,(.16*cos(a+side*.71),.598,2.65+.16*sin(a+side*.71)),
                  CREAM if side<0 else "fdb632",UP)
