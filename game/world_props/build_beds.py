"""Rebuild both flower bed colorways with Blender in background mode."""
from math import cos, sin, tau
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from prop import Prop



from random import Random

# Match the old 400 x 300 mm planter, including its small origin offset.
def rim(height, w, d, notch=.018):
    return [(x,height,z-.00057337) for x,z in
            [(-w+notch,d),(w-notch,d),(w,d-notch),(w,-d+notch),
             (w-notch,-d),(-w+notch,-d),(-w,-d+notch),(-w,d-notch)]]


def petal_cluster(p, x, y, z, r, color, phase):
    # Tilt the flower toward the footpath; the near petals hang lower.
    def point(i, scale, depth):
        a = i*tau/10+phase
        return (x+r*scale*cos(a),y+r*(.72*scale*sin(a)+.68*depth),
                z+r*(-.68*scale*sin(a)+.72*depth))
    petals = [point(i,1 if i%2 else .62,.07 if i%2 else -.067) for i in range(10)]
    for i in range(10):
        p.face([petals[i-1],petals[i],point(0,0,-.18)],color)
    p.face([point(2*i,.42,.07) for i in range(5)],"FFD755")
    p.taper(x,.065,z,.005,.004,y-.064,"397A44",4)


for name,palette,stone in [
        ("peach",["E94150","FF9152","FFFBDB","FF6374"],"A45134"),
        ("lilac",["6755DC","C755C0","FFF8E2","7C82E4"],"456C76")]:
    p = Prop()
    rng = Random(name)
    p.shell(rim(0,.174,.124),rim(.055,.193,.143),stone)
    p.shell(rim(.044,.195,.145),rim(.054,.199,.149),"FFD398",caps=False)
    p.shell(rim(.054,.2,.15),rim(.073,.2,.15),"DFAA75")
    p.face(rim(.074,.183,.133),"513C3B")
    # Overlapping low foliage with folded leaves between the blossoms.
    for j in range(2):
        for i in range(4):
            x,z = -.128+i*.084,.065-j*.124
            p.taper(x,.073,z,.056,.034,.042,"317D50" if (i+j)%2 else "428441",6)
            for k in range(6):
                a=k*tau/6+.21
                def leaf(dx,dz,h):
                    return (x+dx*cos(a)-dz*sin(a),h,z+dx*sin(a)+dz*cos(a))
                tip = leaf(.069,0,rng.uniform(.119,.15))
                base,fold = leaf(0,0,.095),leaf(.039,0,.134)
                p.face([base,leaf(.041,.026,.113),tip,fold],"599D46")
                p.face([base,fold,tip,leaf(.041,-.026,.115)],"89BC45")
            y = rng.uniform(.134,.143) if j == 0 else rng.uniform(.146,.15)
            petal_cluster(p,x+rng.uniform(-.01,.01),y,z,.036,
                          palette[(i+2*j)%4],rng.uniform(-.6,.6))
    p.save("Doorstep_"+name, HERE / ("doorstep-"+name+".glb"), 700)
