"""Faceted RTS miniatures, in metres and Blender coordinates (-Y forward)."""
import argparse
import json
import math
from pathlib import Path
import random
import sys

import bpy
from mathutils import Vector

import rig as animation
COLORS = {
    "linen": "e0c99c", "skin": "ac7953", "hair": "4c3428",
    "wool": "248053", "cream": "bdb499", "oxide": "814637",
    "indigo": "574399", "lacquer": "4c4239", "leather": "573e2d",
    "wood": "7a5334", "bronze": "e7aa43", "iron": "bbcad8",
    "edge": "f2f4ee", "mail": "505757", "dark": "292a24",
    "horse": "704a34", "rope": "c2a782", "team_cloth": "2957a1","straw":"ecb84b","rust":"b44421","ocean":"168e95","bowwood":"f9b95a","scarlet":"dc3830",
}

# silhouette, fabric, armour, role
DESIGNS = {
    "trade-cart": ("cap","ocean","soft","cart"),
    "peasant": ("straw", "linen", "soft", "hoe"),
    "common-militia": ("cap", "rust", "soft", "axe"),
    "common-spear": ("kettle", "team_cloth", "leather", "spear"),
    "common-archer": ("hood", "wool", "soft", "bow"),
    "common-rider": ("kettle", "wool", "leather", "mounted_sword"),
    "common-silver": ("closed", "cream", "plate", "silver"),
    "common-warden": ("hood", "indigo", "leather", "longbow"),
    "common-sapper": ("cap", "linen", "apron", "tools"),
    "sig-frank-knight": ("barrel", "oxide", "mail", "kite"),
    "sig-frank-rider": ("closed", "linen", "plate", "heavy_horse"),
    "sig-byzantine-guard": ("cheeks", "oxide", "scale", "guard"),
    "sig-byzantine-fire": ("turban", "wool", "leather", "siphon"),
    "sig-arab-spear": ("cone", "ocean", "robe", "spear"),
    "sig-arab-lancer": ("cone", "cream", "robe", "lance"),
    "sig-persian-breaker": ("cheeks", "oxide", "scale", "breaker"),
    "sig-persian-ballista": ("cone", "wool", "scale", "ballista"),
    "sig-sengoku-samurai": ("kabuto", "oxide", "lamellar", "samurai"),
    "sig-sengoku-ashigaru": ("jingasa", "wool", "lacquer", "spear"),
    "sig-ming-armor": ("ming", "indigo", "lamellar", "ming"),
    "sig-ming-crossbow": ("ming", "scarlet", "robe", "crossbow"),
}

def linear(v):
    return v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4

class Miniature:
    def __init__(self, rig, name):
        self.rig = rig
        self.name = name
        self.random = random.Random(name)
        self.vertices, self.faces, self.surfaces, self.smooth = [], [], [], []
        self.groups = {}
        self.materials = []
        self.indices = {}
        self.offset = Vector((0, 0, 0))
        self.prefix = ""

    def add(self, vertices, faces, material, bone, smooth=False):
        start = len(self.vertices)
        for p in vertices:
            x,y,z = p
            if bone=="Head":
                x*=1.38
                y*=1.38
                z=1.55+(z-1.55)*1.22
            elif bone.startswith(("Shin","Thigh","Foot")):
                x*=1.16
                y*=1.23
            elif bone not in ("Horse","HorseHead","HorseNeck","Tail") and not bone.startswith(("Leg.","Knee.")):
                x*=1.19
                y*=1.17
            self.vertices.append(Vector((x,y,z))+self.offset)
        self.faces.extend(tuple(start+i for i in f) for f in faces)
        self.surfaces.extend([material] * len(faces))
        self.smooth.extend([False] * len(faces))
        self.groups.setdefault(self.prefix + bone, []).extend(range(start, len(self.vertices)))

    def profile(self, center, rings, material, bone, sides=12, smooth=True, folds=0.0):
        x, y, z = center
        sides = min(sides, 9)
        vertices = []
        for index, (h, rx, ry) in enumerate(rings):
            for i in range(sides):
                a = math.tau * i / sides
                ripple = 1 + folds * math.cos(5*a + .46*index)
                vertices.append((x+rx*math.cos(a)*ripple, y+ry*math.sin(a)*ripple, z+h))
        faces = [tuple(reversed(range(sides)))]
        for j in range(len(rings)-1):
            for i in range(sides):
                u, v = j*sides+i, j*sides+(i+1)%sides
                faces.append((u, v, v+sides, u+sides))
        faces.append(tuple(range(len(vertices)-sides, len(vertices))))
        self.add(vertices, faces, material, bone, smooth)
        self.smooth[-len(faces)] = False
        self.smooth[-1] = False

    def oval(self, center, radius, material, bone, sides=12, steps=8):
        rings = []
        steps = min(steps, 5)
        for i in range(steps+1):
            t = -math.pi/2 + math.pi*i/steps
            section = max(math.cos(t), .04)
            rings.append((radius[2]*math.sin(t), radius[0]*section, radius[1]*section))
        self.profile(center, rings, material, bone, sides)

    def rod(self, start, end, r1, r2, material, bone, sides=8, squash=1):
        start, end = Vector(start), Vector(end)
        rotation = (end-start).normalized().to_track_quat('Z', 'Y')
        vertices = []
        for point, radius in [(start,r1),(end,r2)]:
            for i in range(sides):
                a = math.tau*i/sides
                vertices.append(point+rotation@Vector((math.cos(a)*radius, math.sin(a)*radius*squash, 0)))
        faces = [tuple(reversed(range(sides))), tuple(range(sides, 2*sides))]
        faces.extend((i,(i+1)%sides,(i+1)%sides+sides,i+sides) for i in range(sides))
        self.add(vertices, faces, material, bone, sides >= 8)
        self.smooth[-len(faces)] = self.smooth[-len(faces)+1] = False

    def plate(self, outline, depth, material, bone, axis=1):
        vertices = []
        for side in [-.5,.5]:
            for point in outline:
                p = list(point)
                p[axis] += side*depth
                vertices.append(p)
        n = len(outline)
        faces = [tuple(reversed(range(n))), tuple(range(n,2*n))]
        faces.extend((i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n))
        # Reorient the volume according to the outline order and extrusion axis.
        outward = (Vector(outline[1])-Vector(outline[0])).cross(Vector(outline[2])-Vector(outline[1]))
        # All supplied outlines are convex or have a consistent first corner.
        if outward[axis] < 0:
            faces = [tuple(reversed(f)) for f in faces]
        self.add(vertices, faces, material, bone)

    def box(self, center, dimensions, material, bone):
        x,y,z = center
        w,d,h = [i/2 for i in dimensions]
        self.plate([(x-w,y,z-h),(x+w,y,z-h),(x+w,y,z+h),(x-w,y,z+h)], 2*d, material, bone)

    def finish(self):
        mesh = bpy.data.meshes.new(self.name + " miniature")
        mesh.from_pydata(self.vertices, [], self.faces)
        mesh.update()
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        for key in dict.fromkeys(self.surfaces):
            material = bpy.data.materials.new(key)
            rgb = tuple(linear(int(COLORS[key][i:i+2],16)/255) for i in (0,2,4))
            material.diffuse_color = (*rgb, 1)
            material.use_nodes = True
            shader = material.node_tree.nodes["Principled BSDF"]
            shader.inputs["Base Color"].default_value = (*rgb, 1)
            shader.inputs["Roughness"].default_value = .47 if key in ("iron","edge","bronze") else .88
            shader.inputs["Metallic"].default_value = .30 if key in ("iron","edge","bronze") else 0
            self.indices[key] = len(mesh.materials)
            mesh.materials.append(material)
        paint = mesh.color_attributes.new(name="Weathered paint", type='FLOAT_COLOR', domain='POINT')
        for vertex in mesh.vertices:
            # A subtle, spatially coherent colour variation survives GLB export.
            x,y,z = vertex.co
            grain = math.sin(39*x+17*z)*math.sin(31*y-19*z)
            tint = .94 + .047*grain + .012*self.random.random()
            paint.data[vertex.index].color = (tint, tint*.995, tint*.98, 1)
        for polygon, material, smooth in zip(mesh.polygons,self.surfaces,self.smooth):
            polygon.material_index=self.indices[material]
            polygon.use_smooth=smooth
        for name, indices in self.groups.items():
            assert name in self.rig.defs, (self.name,name)
            obj.vertex_groups.new(name=name).add(indices,1.0,'REPLACE')
        modifier = obj.modifiers.new("Miniature rig",'ARMATURE')
        modifier.object = self.rig.ob
        obj.parent = self.rig.ob
        self.rig.mesh = obj

def head(m, helmet, fabric):
    b = "Head"
    m.oval((0,-.018,1.53),(.095,.087,.125),"skin",b)
    m.oval((0,-.092,1.524),(.028,.024,.034),"skin",b,8,4)
    m.oval((0,.029,1.557),(.095,.074,.099),"hair",b)
    for s in (-1,1):
        m.oval((s*.09,-.012,1.528),(.017,.025,.031),"skin",b,8,4)
        m.oval((s*.041,-.096,1.563),(.017,.007,.006),"dark",b,6,3)
    if helmet == "straw":
        m.profile((0,0,1.58),[(0,.24,.221),(.037,.25,.23),(.128,.11,.1),(.165,.06,.05)],"straw",b,14)
        m.profile((0,0,1.65),[(0,.185,.174),(.034,.147,.137)],"rust",b)
    elif helmet == "cap":
        m.profile((0,0,1.616),[(0,.102,.093),(.018,.121,.113),(.090,.115,.103),(.128,.065,.057)],"leather",b,12,True,.05)
    elif helmet == "hood":
        m.profile((0,.029,1.50),[(-.065,.10,.090),(.06,.114,.114),(.173,.105,.106),(.23,.052,.061),(.26,.01,.018)],fabric,b,14,True,.06)
        for side in (-1,1):
            m.rod((side*.082,-.078,1.45),(side*.084,-.07,1.60),.032,.037,fabric,b)
    elif helmet in ("closed","barrel"):
        m.profile((0,0,1.59),[(-.15,.091,.103),(-.11,.113,.111),(.097,.113,.105),(.158,.070,.068),(.196,.023,.024)],"iron",b,10)
        m.box((0,-.109,1.599),(.159,.014,.019),"dark",b)
        m.box((0,-.119,1.555),(.028,.014,.134),"edge",b)
        for x in (-.063,.063):
            for z in (1.51,1.536):
                m.oval((x,-.106,z),(.007,.005,.008),"dark",b,6,3)
    elif helmet == "jingasa":
        m.profile((0,0,1.6),[(0,.161,.145),(.022,.166,.147),(.14,.038,.042),(.15,.024,.025)],"lacquer",b,14)
        m.profile((0,0,1.6),[(0,.165,.149),(.009,.168,.151),(.017,.165,.148)],"rope",b,14)
    elif helmet == "turban":
        m.oval((0,0,1.656),(.13,.113,.09),"cream",b,14)
        for i in range(3):
            m.profile((0,0,1.606+i*.021),[(0,.121,.106),(.013,.128,.112),(.022,.112,.098)],"linen" if i==1 else "cream",b,14)
    else:
        cone = helmet in ("cone","ming","kabuto")
        m.profile((0,0,1.6),[(0,.104,.100),(.043,.123,.106),(.132,.083,.078),(.171 if cone else .144,.014,.014)],"iron",b,14)
        brim = .147 if helmet=="kettle" else .116
        m.profile((0,0,1.6),[(-.021,brim,.108),(-.008,brim,.124),(0,.112,.102)],"edge",b,14)
        if helmet in ("cheeks","kabuto"):
            for sign in (-1,1):
                m.rod((sign*.104,0,1.58),(sign*.106,.014,1.461),.038,.04,"mail",b,8)
        if helmet == "kabuto":
            for sign in (-1,1):
                m.rod((sign*.029,-.095,1.65),(sign*.175,-.096,1.91),.032,.009,"bronze",b)
        if helmet == "ming":
            m.oval((0,.016,1.774),(.042,.046,.107),"scarlet",b,8,5)
        if helmet == "cone":
            m.box((0,-.108,1.55),(.023,.019,.13),"bronze",b)

def person(m, helmet, fabric, armour, role):
    mounted = bool(m.prefix)
    m.profile((0,0,.91),[(-.08,.163,.103),(.033,.163,.108),(.21,.190,.115),(.31,.200,.105),(.395,.094,.080)],fabric,"Torso",14,True,.055)
    skirt = -.34 if armour=="robe" else -.215
    m.profile((0,0,.92),[(skirt,.184,.122),(skirt+.064,.174,.113),(-.025,.165,.109),(.023,.155,.100)],fabric,"Hips",14,True,.10)
    m.profile((0,0,.928),[(-.023,.169,.115),(.022,.167,.114)],"leather","Hips",14)
    m.box((0,-.118,.93),(.059,.017,.04),"bronze","Hips")
    m.oval((-.137,-.101,.865),(.045,.031,.062),"leather","Hips")
    m.rod((0,0,1.277),(0,0,1.439),.051,.058,"skin","Head")
    head(m,helmet,fabric)
    for sign, side in ((-1,"L"),(1,"R")):
        if mounted:
            hip = (sign*.125,.044,.73)
            knee = (sign*.22,-.11,.58)
            ankle = (sign*.245,-.031,.355)
            shoe = (sign*.245,-.10,.34)
        else:
            hip=(sign*.105,.013,.776);knee=(sign*.112,-.018,.36)
            ankle=(sign*.114,0,.092);shoe=(sign*.114,-.043,.075)
        m.rod(hip,knee,.073,.052,"linen",f"Thigh.{side}",10)
        m.oval(knee,(.051,.054,.055),"leather",f"Shin.{side}")
        m.rod(knee,ankle,.052,.043,"leather",f"Shin.{side}",10)
        m.oval(shoe,(.055,.102,.049 if mounted else .075),"leather",f"Foot.{side}")
        shoulder=m.rig.defs[m.prefix+f"UpperArm.{side}"]-m.offset
        elbow=m.rig.defs[m.prefix+f"Forearm.{side}"]-m.offset
        hand=m.rig.defs[m.prefix+f"Hand.{side}"]-m.offset
        m.oval(shoulder,(.074,.075,.071),fabric,f"UpperArm.{side}")
        m.rod(shoulder,elbow,.067,.046,fabric,f"UpperArm.{side}",10)
        m.oval(elbow,(.050,.047,.051),fabric,f"Forearm.{side}")
        m.rod(elbow,hand,.044,.030,"skin" if armour in ("soft","apron","robe") else "leather",f"Forearm.{side}",10)
        m.oval(hand,(.039,.042,.045),"skin" if armour in ("soft","apron","robe") else "leather",f"Hand.{side}",10)
        cuff = elbow.lerp(hand, .75)
        m.rod(cuff.lerp(elbow,.16),cuff,.045,.042,"rope" if armour in ("soft","robe") else "leather",f"Forearm.{side}",10)
        if not mounted:
            for row in range(3):
                h = .16 + .037*row
                m.profile((sign*.113,-.006,h),[(0,.049,.051),(.009,.052,.053),(.015,.049,.051)],"rope" if role in ("axe","bow","spear") else "leather",f"Shin.{side}",10)
    m.profile((0,0,.90),[(skirt+.012,.183,.121),(skirt+.03,.182,.12)],"linen" if fabric=="cream" else "leather","Hips",14,True,.10)
    if armour in ("soft","leather","robe","apron"):
        m.rod((-.12,-.109,1.257),(.103,-.122,.952),.018,.021,"leather","Torso",6,squash=.6)
        m.rod((-.065,-.087,1.283),(0,-.123,1.184),.011,.012,"linen","Torso",6)
        m.rod((.065,-.087,1.283),(0,-.123,1.184),.011,.012,"linen","Torso",6)
    if armour in ("leather","apron","lacquer","mail","plate","scale","lamellar"):
        plate = {"leather":"leather","apron":"leather","lacquer":"lacquer","mail":"mail","plate":"iron","scale":"bronze","lamellar":"lacquer"}[armour]
        m.profile((0,0,1.07),[(-.107,.166,.113),(.05,.193,.123),(.154,.176,.104),(.216,.105,.076)],plate,"Torso",14)
        if armour in ("scale","lamellar","plate","mail"):
            for row in range(4):
                z=1.012+row*.046
                for col in range(-3,4):
                    x=(col+(row%2)*.23)*.046
                    y=-.130*math.sqrt(max(.18,1-(x/.196)**2))
                    m.oval((x,y,z),(.024,.018,.024),"bronze" if armour=="scale" else ("iron" if row%2 else "edge"),"Torso",6,3)
            for side in ("L","R"):
                center=m.rig.defs[m.prefix+f"UpperArm.{side}"]-m.offset
                for row in range(3 if helmet=="kabuto" else 2):
                    m.oval(center+Vector((0,0,.025-row*.034)),(.102 if helmet=="kabuto" else .09,.083,.036),plate,f"UpperArm.{side}",10,4)
    if armour in ("plate", "mail"):
        for sign, side in ((-1, "L"), (1, "R")):
            shoulder = m.rig.defs[m.prefix+f"UpperArm.{side}"] - m.offset
            m.profile(shoulder,[(-.075,.102,.086),(-.017,.108,.098),(.056,.079,.068),(.082,.031,.039)],"iron",f"UpperArm.{side}",8)
            elbow = m.rig.defs[m.prefix+f"Forearm.{side}"] - m.offset
            hand = m.rig.defs[m.prefix+f"Hand.{side}"] - m.offset
            m.rod(elbow.lerp(hand,.12),elbow.lerp(hand,.63),.054,.043,"iron",f"Forearm.{side}",6)
            if not mounted:
                m.profile((sign*.113,-.045,.34),[(-.072,.043,.043),(-.025,.064,.055),(.050,.054,.048),(.073,.031,.034)],"iron",f"Shin.{side}",6)
    # Broad dye panels on uniforms, small identifying accents on irregulars.
    if armour in ("plate","mail","lamellar"):
        m.profile((0,0,.78),[(-.087,.194,.137),(-.052,.187,.134),(.067,.167,.117),(.120,.168,.117)],"team_cloth","Hips",8,False,.03)
        if armour in ("plate","mail"):
            m.plate([(-.106,-.133,.981),(.106,-.133,.981),(.124,-.128,1.238),(-.124,-.128,1.238)],.014,"team_cloth","Torso")
    else:
        for side in ("L", "R"):
            shoulder = m.rig.defs[m.prefix+f"UpperArm.{side}"] - m.offset
            elbow = m.rig.defs[m.prefix+f"Forearm.{side}"] - m.offset
            m.rod(shoulder.lerp(elbow,.37), shoulder.lerp(elbow,.61), .070, .069, "team_cloth", f"UpperArm.{side}", 7)
    if role in ("kite","longbow"):
        m.plate([(-.201,.107,.79),(.188,.123,.83),(.15,.107,1.263),(-.151,.105,1.272)],.031,fabric,"Torso")

def equipment(m, role):
    hand = m.rig.defs[m.prefix+"Hand.R"]-m.offset
    left = m.rig.defs[m.prefix+"Hand.L"]-m.offset
    right_bone, left_bone = "Hand.R", "Hand.L"

    def shield(kind, color):
        x,y,z = left + Vector((-.052,-.090,.020))
        if kind=="round":
            outline=[(x+.199*math.cos(i*math.tau/18),y,z+.199*math.sin(i*math.tau/18)) for i in range(18)]
        elif kind=="kite":
            outline=[(x-.162,y,z+.14),(x,y,z+.22),(x+.162,y,z+.14),(x+.114,y,z-.08),(x,y,z-.31),(x-.114,y,z-.08)]
        else:
            outline=[(x-.139,y,z+.19),(x+.139,y,z+.19),(x+.126,y,z-.23),(x-.126,y,z-.23)]
        outline=[(x+(a-x)*1.42,y,z+(c-z)*(2.15 if role=="silver" else 1.53)) for a,b,c in outline]
        m.plate(outline,.044,"team_cloth" if kind == "kite" else color,left_bone)
        for a,b in zip(outline,outline[1:]+outline[:1]):
            m.rod(a,b,.024,.024,"bronze" if color!="iron" else "edge",left_bone,6)
        if color == "wood" and kind == "round":
            for offset in (-.13,-.065,.065,.13):
                span=math.sqrt(.194**2-offset**2)
                m.rod((x+offset,y-.023,z-span),(x+offset,y-.023,z+span),.005,.005,"leather",left_bone,6)
        m.oval((x,y-.031,z),(.049,.027,.048),"iron",left_bone,10,5)

    def blade(a, b, width=.102):
        a,b=Vector(a),Vector(b)
        d=(b-a).normalized()
        side=Vector((d.z,0,-d.x)).normalized()
        outline=[a-side*width/2,a+side*width/2,b-d*.08+side*width*.43,b,b-d*.08-side*width*.43]
        m.plate(outline,.021,"edge",right_bone)
        m.rod(a-side*.095,a+side*.095,.017,.017,"bronze",right_bone,6)
        m.rod(a-d*.13,a,.024,.018,"leather",right_bone,8)

    if role in ("spear","guard"):
        tip=hand+Vector((.16,-.105,1.38))
        m.rod(hand+Vector((-.07,.065,-.83)),tip,.032,.026,"wood",right_bone)
        m.plate([tip+Vector((-.085,0,-.17)),tip+Vector((.085,0,-.17)),tip+Vector((0,0,.16))],.046,"edge",right_bone)
        if role=="guard": shield("round","bronze")
    elif role in ("bow","longbow"):
        reach=.90 if role=="longbow" else .71
        bend=[hand+Vector((.245*math.sin(i*math.pi/10)-.09,-.16*math.sin(i*math.pi/10),i*reach/5-reach)) for i in range(11)]
        for i,(a,b) in enumerate(zip(bend,bend[1:])):
            radius=.021+.017*math.sin(math.pi*(i+.5)/10)
            m.rod(a,b,radius,radius,"bowwood" if i not in (4,5) else "leather",right_bone,8)
        m.rod(bend[0],bend[-1],.011,.011,"cream",right_bone,6)
        m.rod((-.12,.15,.82),(-.24,.17,1.38),.085,.105,"leather","Torso")
        m.rod((-.23,.17,1.32),(-.24,.17,1.38),.112,.112,"bronze","Torso")
        for i in range(4):
            v=Vector((-.35+i*.052,.18,1.70-i*.027))
            m.rod((-.20+i*.022,.16,1.17),v,.012,.012,"wood","Torso")
            m.rod(v-Vector((-.02,0,.12)),v,.024,.02,"cream","Torso")
        m.profile((0,0,1.3),[(-.21,.31,.181),(.0,.266,.17),(.16,.125,.125)],"wool" if role=="bow" else "indigo","Torso")
    elif role=="hoe":
        tip=hand+Vector((.16,-.26,.42))
        m.rod(hand+Vector((-.12,.28,-.62)),tip,.032,.031,"wood",right_bone)
        m.box(tip+Vector((.013,-.06,-.03)),(.16,.21,.067),"iron",right_bone)
        m.profile((0,.13,.83),[(0,.17,.1),(.37,.2,.17),(.41,.21,.18)],"wood","Torso")
    elif role=="axe":
        m.rod(hand+Vector((0,.07,-.27)),hand+Vector((0,-.06,.35)),.027,.022,"wood",right_bone)
        tip=hand+Vector((0,-.055,.23))
        m.plate([tip+Vector(p) for p in [(-.045,0,-.047),(.074,0,-.084),(.149,0,-.133),(.164,0,.081),(.056,0,.061),(-.04,0,.056)]],.044,"iron",right_bone)
        shield("round","wood")
    elif role in ("kite","silver","breaker","ming","mounted_sword","heavy_horse"):
        blade(hand+Vector((0,-.055,.066)),hand+Vector((.088,-.16,.64 if role!="breaker" else .48)))
        if role!="mounted_sword":
            shield("kite" if role in ("kite","heavy_horse") else ("round" if role=="breaker" else "small"),"iron" if role in ("ming","silver") else "wood")
    elif role=="samurai":
        blade(hand+Vector((0,-.051,.05)),hand+Vector((.19,-.17,.63)),.042)
        m.rod((0,.13,.83),(0,.21,1.96),.012,.012,"wood","Torso")
        m.plate([(0,.22,1.5),(.235,.22,1.5),(.235,.22,1.91),(0,.21,1.94)],.014,"team_cloth","Torso")
    elif role=="lance":
        tip=hand+Vector((.02,-1.48,.19))
        m.rod(hand+Vector((-.01,.49,-.054)),tip,.035,.026,"wood",right_bone)
        m.rod(tip+Vector((0,.11,-.018)),tip+Vector((0,-.18,.023)),.028,.004,"edge",right_bone)
    elif role=="tools":
        m.rod(hand+Vector((0,.025,-.24)),hand+Vector((0,-.06,.23)),.027,.024,"wood",right_bone)
        m.rod(hand+Vector((-.113,-.06,.23)),hand+Vector((.113,-.06,.23)),.061,.054,"iron",right_bone,8)
        m.rod(left+Vector((0,.04,-.22)),left+Vector((0,-.035,.18)),.019,.014,"iron",left_bone)
        m.rod((.146,.13,.73),(.146,.13,.895),.081,.083,"wood","Hips",12)
    elif role=="siphon":
        m.rod((0,.176,.848),(0,.176,1.29),.129,.135,"bronze","Torso",14)
        for h in (.88,1.23):
            m.rod((0,.176,h),(0,.176,h+.029),.14,.14,"iron","Torso",14)
        m.rod(hand+Vector((0,.10,.035)),hand+Vector((-.01,-.54,.115)),.056,.054,"bronze",right_bone,12)
        end=hand+Vector((-.01,-.54,.115))
        m.rod(end,end+Vector((0,-.037,.006)),.073,.073,"iron",right_bone,12)
    elif role=="crossbow":
        bow_device(m,Vector((.06,-.38,1.04)),.54,"Weapon","Weapon")

def bow_device(m, center, size, support, bow):
    m.box(center+Vector((0,0,-.028)),(.17*size,size*1.67,.13*size),"wood",support)
    a=center+Vector((-size,-size*.23,0));b=center+Vector((size,-size*.23,0))
    m.rod(a,center+Vector((0,-.095,0)),.043*size,.071*size,"iron",bow)
    m.rod(center+Vector((0,-.095,0)),b,.071*size,.043*size,"iron",bow)
    m.rod(a,b,.012*size,.012*size,"rope",bow,6)
    m.rod(center+Vector((0,.125,.028)),center+Vector((0,-.42,.028)),.013,.011,"wood",support,8)

def horse(m, heavy):
    m.oval((0,.093,.802),(.192,.593,.283),"horse","Horse",16)
    m.oval((0,-.342,.833),(.172,.205,.255),"horse","Horse",14)
    m.oval((0,.416,.853),(.187,.253,.228),"horse","Horse",14)
    m.rod((0,-.34,.84),(0,-.53,1.251),.145,.102,"horse","HorseNeck",12,.82)
    m.oval((0,-.5,1.15),(.082,.145,.192),"hair","HorseNeck",10)
    m.rod((0,-.551,1.279),(0,-.755,1.073),.102,.069,"horse","HorseHead",12)
    m.oval((0,-.763,1.071),(.075,.076,.066),"leather","HorseHead",12)
    for sign in (-1,1):
        m.rod((sign*.053,-.548,1.275),(sign*.073,-.521,1.436),.031,.009,"horse","HorseHead",8)
        m.oval((sign*.085,-.610,1.233),(.014,.015,.012),"dark","HorseHead",8,5)
    m.rod((0,.55,.91),(0,.735,.45),.062,.033,"hair","Tail",10)
    for leg in ("FL","FR","BL","BR"):
        p=m.rig.defs["Leg."+leg]
        k=m.rig.defs["Knee."+leg]
        bottom=k+Vector((0,-.022,-k.z+.07))
        m.rod(p+Vector((0,0,.15)),k,.066,.040,"horse","Leg."+leg,10)
        m.rod(k,bottom,.038,.037,"horse","Knee."+leg,10)
        m.oval(bottom+Vector((0,-.018,-.03)),(.051,.061,.040),"dark","Knee."+leg,10,5)
    m.oval((0,.08,1.073),(.21,.29,.093),"leather","Horse")
    if heavy:
        for sign in (-1,1):
            x=sign*.182
            m.plate([(x,-.36,.61),(x,.51,.65),(x,.47,1.02),(x,-.30,1.01)],.055,"team_cloth","Horse",axis=0)

def generate(name):
    animation.reset_scene()
    bpy.context.scene.render.fps=animation.FPS
    rig = animation.rig_unit(name)
    rig.create()
    model=Miniature(rig,name)
    helmet,fabric,armour,role=DESIGNS[name]
    if rig.kind=="rider":
        horse(model,role=="heavy_horse")
        model.offset=Vector((0,.08,.34))
        model.prefix="Rider."
    if role=="ballista":
        model.offset=Vector((-.58,.12,0))
    person(model,helmet,fabric,armour,role)
    equipment(model,role)
    if role=="ballista":
        model.offset=Vector()
        center=Vector((.42,-.15,.94))
        bow_device(model,center,.68,"Ballista","BallistaBow")
        for x in (.12,.72):
            for y in (-.46,.34):
                model.rod((x,y,0),(.42,-.02,.82),.043,.046,"wood","Ballista",8)
        model.box((.42,-.01,.52),(.74,.13,.11),"wood","Ballista")
    # Split hems, high pauldrons and reinforced rims read at RTS zoom.
    if armour in ("plate","mail","scale","lamellar","lacquer"):
        for sign,side in [(-1,"L"),(1,"R")]:
            shoulder=rig.defs[model.prefix+"UpperArm."+side]-model.offset
            model.profile(shoulder,[(-.09,.112,.135),(.01,.109,.12),(.095,.065,.075)],"iron" if armour in ("plate","mail") else "lacquer","UpperArm."+side,8)
            model.profile(shoulder,[(-.095,.114,.138),(-.065,.112,.138)],"bronze","UpperArm."+side,8)
        model.profile((0,0,.72),[(-.025,.19,.133),(.02,.19,.13)],"bronze","Hips",10)
    if role=="cart":
        for x,side in ((-.33,"L"),(.33,"R")):
            model.rod((x,-.24,.93),(x,.96,.39),.035,.036,"wood","Root")
            hub=Vector((x,.65,.29))
            ring=[hub+Vector((0,.24*math.sin(i*math.pi/6),.26*math.cos(i*math.pi/6))) for i in range(12)]
            for i,v in enumerate(ring):
                model.rod(v,ring[(i+1)%12],.036,.036,"dark","Wheel."+side)
                if not i%2:model.rod(hub,v,.023,.023,"bronze","Wheel."+side)
        model.box((0,.66,.46),(.59,.73,.29),"wood","Root")
        for x in [-.16,.13]:model.oval((x,.66,.71),(.16,.33,.24),"cream","Root")
        for y in [.41,.89]:model.box((0,y,.72),(.61,.042,.38),"leather","Root")
    if name=="sig-frank-knight":
        model.profile((0,0,1.60),[(-.12,.126,.13),(.15,.13,.13),(.17,.128,.128)],"iron","Head")
        model.box((0,-.129,1.60),(.18,.026,.036),"dark","Head")
        model.profile((0,0,1.74),[(0,.14,.14),(.03,.14,.14)],"bronze","Head")
    if name=="sig-sengoku-samurai":
        for sign,side in [(-1,"L"),(1,"R")]:
            for i in range(4):
                model.box((sign*(.27+i*.025),0,1.3-.069*i),(.205,.33,.057),"scarlet" if i%2 else "lacquer","UpperArm."+side)
    model.finish()
    animation.human_clips(rig,name)
    return rig.ob,[rig.mesh]
