"""The Balloon Climb pilot in a scarf and flight jacket, with pivoted paws."""
import sys
from pathlib import Path
import bpy

root = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(root / 'art/balloon_climb'))
import wonders as kit
from wonders import (oval, pole, box, jewel, hoop, at, ribbon, finish, SIDES,
                     GOLD, NAVY, SNOW, CREAM, CYAN, RED, ROSE, BROWN, INK)

bpy.ops.wm.read_factory_settings(use_empty=True)
kit.region = 0
kit.palette = bpy.data.materials.new('Sunlight')
kit.collection = bpy.context.scene.collection
kit.begin()
fur = 'd98038'
oval((0, 0, 0), (1.0, .9, .815), fur, 24, 14)
oval((0, -.234, .759), (.436, .288, .156), CREAM, 18, 9)
oval((0, -.115, .915), (.151, .105, .08), INK, 14, 7)
ribbon([(-.165, -.246, .908), (-.09, -.308, .918), (0, -.324, .92),
        (.09, -.308, .918), (.165, -.246, .908)], .028, INK)
for s in SIDES:
    oval((s*.793, .661, 0), .346, BROWN, 15, 8)
    oval((s*.819, .683, .211), .223, 'ffa981', 14, 7)
    oval((s*.56, -.124, .674), (.128, .061, .038), ROSE, 12, 6)
    with at((s*.354, .628, .615), ry=s*17):
        hoop((0,0,0), .245, .078, GOLD, 18, .21)
        oval((0,0,.048), (.257,.257,.101), NAVY, 14, 8)
        jewel((-.041,.026,.154), .125, CYAN, 4)
box((0,.635,.662),(.38,.079,.099),GOLD)
finish('Pilot','Head')
# Separate eyes so a blink can lead the turn of the head.
for s in SIDES:
    oval((s*.37, 0, 0), (.114, .14, .09), INK, 14, 7)
    oval((s*.37-.033, .046, .08), .036, SNOW, 8, 5)
finish('Gaze','Eyes')
oval((0,-.08,0),(.752,.765,.631),'137e9b',18,9)
pole((0,-.432,0),.184,.643,NAVY,n=18)
pole((0,.443,0),.244,.758,RED,n=20)
oval((-.514,.36,.49),.193,RED)
box((0,-.004,.619),(.062,.69,.065),GOLD)
jewel((.343,.056,.599),.167,GOLD,5)
finish('Jacket','Body')
# Arms and legs run along +Y with the pivot at the midpoint. Feet and
# mittens have their own pivots so they can stay on the deck or controls.
oval((0,0,0),(.239,.434,.247),'167698',16,9)
finish('Shoulder','Sleeve')
oval((0,0,0),(.217,.421,.221),'1897ac',16,9)
pole((0,.106,0),.113,.227,GOLD,n=16)
finish('Cuff','Cuff')
oval((0,0,0),(.258,.29,.241),fur,16,8)
oval((-.199,-.035,.081),(.128,.149,.128),fur,12,6)
finish('Mitten','Paw')
oval((0,0,0),(.261,.413,.266),NAVY,16,8)
finish('Trouser','Leg')
oval((0,0,.1),(.342,.242,.47),BROWN,16,8)
oval((0,-.132,.1),(.352,.112,.484),INK,16,8)
pole((0,.067,.006),.084,.291,'f19945',n=14)
finish('Boot','Shoe')
# A soft scarf with enough subdivisions to carry a travelling ripple.
for i in range(18):
    x=-i*.113
    width=.139 if i<15 else .139-(i-15)*.01
    kit.tile([(x,width,0),(x-.113,width,0),(x-.113,-width,0),(x,-width,0)],
             GOLD if i in [13,15] else RED, 'ec2542' if i not in [13,15] else CREAM)
finish('Scarf','Silk')
# Diving helmet, twin air tanks and flippers, all centered on the same rig.
oval((0,0,-.24),(1.157,1.091,.943),'c8edff',28,16)
hoop((0,.01,.1),1.04,.094,NAVY,36,.24)
hoop((0,.01,.24),1.032,.073,GOLD,36,.18)
for s in SIDES:
    oval((s*1.044,.05,-.05),(.195,.276,.295),'36bfd7')
    oval((s*1.052,.05,.123),(.167,.193,.178),GOLD)
finish('Helmet','Mask')
oval((0,-.103,.438),(.36,.097,.752),'16dcca',14,8)
for x in [-.185,0,.185]:
    oval((x,-.046,.597),(.044,.044,.542),GOLD,10,6)
finish('Flipper','Fin')
for s in SIDES:
    oval((s*.401,0,-.559),(.292,.88,.299),GOLD,14,8)
    pole((s*.401,.06,-.559),.184,.298,NAVY)
    pole((s*.401,.724,-.559),.2,.114,CYAN)
finish('Tanks','Oxygen')

def export(name):
    bpy.ops.export_scene.gltf(filepath=str(root/'game/travel'/name), export_format='GLB',
    export_texcoords=False, export_normals=False, export_materials='NONE',
    export_vertex_color='ACTIVE', export_active_vertex_color_when_no_material=True,
    export_cameras=False, export_animations=False, export_skins=False, export_morph=False)

export('pilot.glb')
# Reuse the launch basket without baking in the static passenger.
for obj in list(kit.collection.objects):
    kit.collection.objects.unlink(obj)
kit.bear = lambda: None
kit.balloon()
finish('Festival','Balloon')
export('basket.glb')

# Reuse Skyhill's sewn canopy. A bear-sized control frame leaves clearance
# for the ears, and connects both hands to a single bar.
for obj in list(kit.collection.objects):
    kit.collection.objects.unlink(obj)
sys.path.insert(0, str(root/'game/skyhill/art'))
import build_glider as wing

sail = wing.Mesh()
for side in SIDES:
    wing.canopy(sail, side)
for i in range(0, len(sail.p), 3):
    kit.poly([(-x*1.98, y*2.28+1.299, -z*1.98-.21) for x,y,z in sail.p[i:i+3]], sail.c[i])
kit.rod((-1.59,-.169,.883),(1.59,-.169,.883),.064,'a5cadb',n=10)
for s in SIDES:
    base = (s*1.48,-.169,.883)
    top = (s*1.17,2.868,-.23)
    kit.rod(top, base, .061, INK, n=8)
    kit.rod(base, (s*1.424,.326,.701), .082, '12bbae', n=8)
    kit.rod(base, (s*5.1,2.7,-.59), .018, NAVY)
    kit.rod((s*.52,-.169,.883),(s*1.183,-.169,.883),.082,INK,n=10)
    oval(base,.119,GOLD)
kit.rod((0,2.795,-1.34),(0,2.95,2.502),.054,INK)
finish('Skyhill','Sail')
export('sail.glb')
