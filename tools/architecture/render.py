"""Four Realms original miniatures. Run with Blender 5 in background mode.
The map grid uses x down-right, y down-left. One unit equals one map cell.
"""
import bpy, sys, os, math, random, json, zlib
from math import sin, cos, pi, radians, sqrt, ceil, floor
from mathutils import Vector
from pathlib import Path
from functools import lru_cache
from contextlib import contextmanager
from collections import defaultdict

ROOT = Path(__file__).resolve().parents[2]
ARGS = sys.argv[sys.argv.index("--")+1:]
OUT = Path(ARGS[0]).resolve()
OUT.mkdir(parents=True, exist_ok=True)
EL = radians(30)
PPU = 136
footprints = dict(keep=(4,4),wall=(1,1),corner=(1,1),gate=(1,1),tower=(1,1),house=(1,1),
    barracks=(3,2),stable=(3,2),range=(3,2),smith=(2,2),siege=(3,3),farm=(4,4),
    gold=(2,2),silver=(2,2),store=(2,2),market=(3,3),dock=(3,2))
palettes = {
 "europe": ("c9b497","eee1c2","88452a","ac4321","353f51","ecc376","235796"),
 "islam": ("daae78","ffedbc","85502e","15888a","1a4d62","e3ae49","128477"),
 "east": ("e3d5b6","fff1cd","a33220","395367","1d293a","e9b45b","c3341e"),
 "hell": ("463b48","74605b","321f22","9b2e17","292230","df7026","ef4811"),
 "road": ("96805e","e8cfa7","674227","997444","523827","ca9d62","a58853"),
}
WOOD, DARK, OAK, STRAW, IRON, BLACK = "875032","49261e","c2894d","dcaa4e","50616a","201c20"
FIRE, LIGHT, GREEN, COPPER = "ff5310","ffc252","738634","bf743b"
def scene_setup():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc=bpy.context.scene
    sc.render.engine="CYCLES"
    sc.cycles.samples=int(os.environ.get("SAMPLES","10"))
    sc.cycles.max_bounces=2
    sc.cycles.diffuse_bounces=1
    sc.cycles.use_denoising=True
    sc.cycles.filter_width=1.15
    sc.render.resolution_percentage=100
    sc.render.film_transparent=True
    sc.render.image_settings.file_format="PNG"
    sc.render.image_settings.color_mode="RGBA"
    sc.view_settings.view_transform="Standard"
    sc.world=bpy.data.worlds.new("Skylight")
    sc.world.color=(0.57,0.62,0.74)
    def lamp(name,v,power,color,angle):
        data=bpy.data.lights.new(name,"SUN")
        obj=bpy.data.objects.new(name,data)
        sc.collection.objects.link(obj)
        data.energy=power
        data.color=color
        data.angle=radians(angle)
        obj.rotation_euler=Vector(v).to_track_quat("Z","Y").to_euler()
    lamp("West sun",(-2.4,-5,7),2.6,(1,.89,.71),9)
    lamp("Ridge light",(1.3,3,3),1.15,(.79,.85,1),18)
    camera=bpy.data.cameras.new("Orthographic 30")
    camera.type="ORTHO"
    ob=bpy.data.objects.new("Game projection",camera)
    sc.collection.objects.link(ob)
    sc.camera=ob
    mat=bpy.data.materials.new("Pigment")
    mat.use_nodes=True
    nodes=mat.node_tree.nodes
    links=mat.node_tree.links
    shader=nodes.get("Principled BSDF")
    attr=nodes.new("ShaderNodeAttribute")
    attr.attribute_name="pigment"
    shader.inputs["Roughness"].default_value=.93
    shader.inputs["Specular IOR Level"].default_value=.13
    links.new(attr.outputs["Color"],shader.inputs["Base Color"])
    glow=nodes.new("ShaderNodeAttribute")
    glow.attribute_name="ember"
    links.new(attr.outputs["Color"],shader.inputs["Emission Color"])
    links.new(glow.outputs["Fac"],shader.inputs["Emission Strength"])
    return sc,mat
sc,mat=scene_setup()
verts=[]; faces=[]; colors=[]; transform=(0,0,0,1,0,1)
rng=random.Random(0)
@lru_cache(None)
def rgb(c):
    if type(c)==tuple: return c
    return tuple((int(c[i:i+2],16)/255.)**2.2 for i in (0,2,4))
def tint(c,f): return tuple(v*f for v in rgb(c))
def vary(c,t=.2): return tint(c, rng.uniform(1-t,1+t))
def xyz(p):
    x,y,z=p
    a,b,h,u,v,s=transform
    return (a+s*(u*x-v*y), b+s*(v*x+u*y), h+s*z)
@contextmanager
def local(x=0,y=0,z=0,ang=0,s=1):
    global transform
    old=transform
    q=math.atan2(old[4],old[3])+ang
    transform=(*xyz((x,y,z)),cos(q),sin(q),old[5]*s)
    try: yield
    finally: transform=old
def mesh(points,polys,c):
    n=len(verts)
    verts.extend((x,-y,z) for x,y,z in map(xyz,points))
    for i,face in enumerate(polys):
        faces.append(tuple(n+j for j in reversed(face)))
        colors.append(c[i] if type(c)==list else c)
def poly(points,c): mesh(points,[range(len(points))],c)
cube=((3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7))
def box(x,y,z,w,d,h,c,top=1):
    points=[(x+a*w*f/2,y+b*d*f/2,zz) for zz,f in ((z,1),(z+h,top)) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))]
    mesh(points,cube,c)
def beam(p,q,r,c,b=None):
    a=Vector(p); t=Vector(q)
    axis=(t-a).normalized()
    u=axis.cross(Vector((0,0,1)) if abs(axis.z)<.98 else Vector((1,0,0))).normalized()
    v=axis.cross(u)
    mesh([tuple(l+u*i*r*.5+v*j*(b or r)*.5) for l in [a,t] for i,j in ((-1,-1),(1,-1),(1,1),(-1,1))],cube,c)
def ring(x,y,z,r,h,c,n=12,rt=None,phase=0):
    pts=[(x+rad*cos(i*2*pi/n+phase),y+rad*sin(i*2*pi/n+phase),zz) for zz,rad in ((z,r),(z+h,r if rt==None else max(rt,.0001))) for i in range(n)]
    fs=[list(reversed(range(n))),list(range(n,n*2))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]
    mesh(pts,fs,c)
def ball(x,y,z,r,c,n=9,rz=None):
    for j in range(5):
        a=-pi/2+pi*j/5; b=a+pi/5
        ring(x,y,z+sin(a)*(rz or r), max(.001,cos(a)*r),(sin(b)-sin(a))*(rz or r),c,n,max(.001,cos(b)*r))
def board(x,y,z,w,d,c=WOOD,gap=.095):
    n=max(2,round(w/gap))
    box(x,y,z-.022,w,d,.024,DARK)
    for i in range(n):
        box(x-w*.5+(i+.5)*w/n,y,z,w/n*.967,d,.024,vary(c))
def stone(x,y,z,w,d,h,c=None,rows=0):
    c=c or wall
    rows=rows or max(1,round(h/.115))
    box(x,y,z,w-.012,d-.012,h-.002,tint(c,.61))
    for j in range(rows):
        bh=h/rows
        for side in (0,1):
            width,depth=(w,d) if side==0 else (d,w)
            with local(x,y,z+j*bh,ang=-pi/2*side):
                count=max(1,round(width/.238))
                dx=width/count
                u=-width/2
                for k in range(count+j%2):
                    step=dx*(.5 if j%2 and k in [0,count] else 1)
                    box(u+step/2,depth/2-.013,0,step-.005,.028,bh-.005,vary(c,.23))
                    u+=step
        if j==rows-1: box(x,y,z+h-.01,w,d,.01,c)
def cap(x,y,z,w,d,c=None,h=.052):
    box(x,y,z,w,d,h,c or ivory,.985)
def plinth(w,d,c=None):
    c=c or wall
    box(0,0,0,w*.97,d*.97,.07,tint(c,.6))
    cap(0,0,.066,w*.985,d*.985,c,.034)
    nx,ny=max(2,round(w/.32)),max(2,round(d/.32))
    for i in range(nx):
        for j in range(ny):
            box((i-(nx-1)/2)*w*.96/nx,(j-(ny-1)/2)*d*.96/ny,.098,w*.96/nx-.006,d*.96/ny-.006,.01,vary(c,.18))
def pole(x,y,z,h=.9,c=None):
    ring(x,y,z,.021,h,DARK,8)
    ball(x,y,z+h+.025,.043,trim)
    for i in range(6):
        u=i/6; v=(i+1)/6
        def pos(t,lower): return (x+t*h*.49,y+.055*sin(t*6),z+h*(.95-.29*lower+.055*sin(t*4)))
        poly([pos(u,0),pos(v,0),pos(v,1),pos(u,1)],c or flag)
        beam(pos(u,1),pos(v,1),.014,trim)
def arch(x,y,z,w,h,door=False,style=None):
    # Stepped stone surrounds, inset planks or leaded slit.
    style=style or culture
    r=w/2; deep=.03; rise=min(h*.46,r*(1.44 if style=="islam" else 1))
    if style=="east": rise=.012
    base=h-rise; lip=min(.097,w*.18)
    box(x,y,z,w,.02,base,BLACK)
    for sign in (-1,1):
        box(x+sign*(r+lip/2),y,z,lip,.068,base,wood if style=="east" else ivory)
        box(x+sign*(r+lip/2),y,base+z-.03,lip*1.36,.084,.035,trim)
    def at(t,off,depth):
        a=pi*t
        return (x+(r+off)*cos(a),y+depth,z+base+(rise+off)*sin(a)**(1.55 if style=="islam" else 1))
    for i in range(10):
        t=i/10; u=(i+1)/10
        poly([(x,y+.012,z+base),at(t,0,.012),at(u,0,.012)],BLACK)
        poly([at(t,0,.037),at(t,lip,.037),at(u,lip,.037),at(u,0,.037)],vary(wood if style=="east" else ivory))
        poly([at(t,lip,.037),at(t,lip,-.015),at(u,lip,-.015),at(u,lip,.037)],wall)
    if door:
        for i in range(8):
            off=(i-3.5)*w/8
            box(x+off,y+.02,z,w*.116,.012,base+rise*sqrt(1-(off/r)**2)*.86,vary(WOOD,.34))
        for f in (.24,.71):
            box(x,y+.03,z+h*f,w*.95,.018,.026,DARK)
        box(x,y+.032,z,.022,.024,h*.94,DARK)
        for sign in [-1,1]: ball(x+.056*sign,y+.055,z+h*.45,.022,trim)
    else:
        for j in (-.24,0,.24): box(x+j*w,y+.022,z,.013,.016,h*.86,trim if style=="east" else IRON)
        box(x,y+.017,z+h*.38,w,.013,.02,IRON)
    cap(x,y,z-.025,w+lip*2.6,.124,ivory,.03)

def gable(w,d,h,c):
    for side in (-1,1):
        x=side*(w/2-.055)
        poly([(x,-d/2,0),(x,d/2,0),(x,0,h)],ivory)
        beam((x,0,0),(x,0,h),.048,wood)
        for j in (-1,1):
            beam((x,0,.02),(x,d*.25*j,h*.5),.036,wood)
            beam((x,d*.5*j,0),(x,0,h),.07,wood)
    rows=max(5,round(d/.158))
    for s in [-1,1]:
        with local(ang=0 if s==1 else pi):
            def at(x,u,offset=0): return (x,d*u*.5,(1-u)*h+offset)
            poly([at(-w/2,0),at(w/2,0),at(w/2,1),at(-w/2,1)],tint(c,.44))
            for j in range(rows):
                u,v=j/rows,(j+1)/rows
                count=round(w/.12)
                for i in range(count):
                    a=-w/2+i*w/count; b=a+w/count
                    poly([at(a,u,.022),at(b-.005,u,.022),at(b-.005,v,.043),at(a,v,.043)],vary(c,.26))
                beam(at(-w/2,v,.029),at(w/2,v,.029),.023,tint(c,.78))
            beam(at(-w/2,1,-.018),at(w/2,1,-.018),.071,wood)
            for x in [-w*.5,w*.5]: beam(at(x,0,.03),at(x,1,.03),.058,trim)
    beam((-w*.52,0,h+.043),(w*.52,0,h+.043),.074,tint(c,1.35))
def pagoda(w,d,h,c):
    # Curved hip roof with four swept corners and individual tile runs.
    delta=max(.01,w-d)
    box(0,0,-.08,w*.81,d*.81,.099,wood)
    for i in range(4):
        with local(ang=i*pi/2):
            a,b=(w,d) if not i%2 else (d,w)
            def at(u,v,extra=0):
                x=((delta*(1-v) if i%2==0 else 0)+a*v)*u/2
                z=h*((1-v)**1.52+.29*(abs(u)**3)*(v**2))+.01
                return x,b*v/2,z+extra
            n=max(6,int(a/.092))
            for k in range(n):
                u=k*2/n-1; t=(k+1)*2/n-1
                color=vary(c)
                for j in range(6):
                    v=j/6; m=(j+1)/6
                    poly([at(u,v),at(t,v),at(t,m),at(u,m)],color)
                    if k==0: beam(at(u,v,.03),at(u,m,.03),.054,tint(c,1.75))
                    elif not k%2: beam(at(u,v,.01),at(u,m,.01),.018,tint(c,1.41))
                beam(at(u,1),at(t,1),.064,slate)
                beam(at(u,1,-.045),at(t,1,-.045),.025,trim)
                if k==0: ball(*at(u,1,.072),.04,trim)
            for k in range(max(2,int(a/.30))):
                x=(k-(max(2,int(a/.30))-1)/2)*.245
                box(x,b*.368,-.12,.078,b*.23,.09,wood)
                box(x,b*.377,-.072,.15,b*.135,.055,trim)
    beam((-delta/2-.06,0,h+.022),(delta/2+.06,0,h+.022),.083,slate)
    for x in (-delta/2,delta/2): ring(x,0,h,.043,.148,trim,6,.009)
def dome(x,y,z,r,c=None):
    c=c or roof
    with local(x,y,z):
        ring(0,0,0,r*1.02,.13*r,ivory,24)
        ring(0,0,.12*r,r*1.05,.065*r,trim,24)
        for i in range(9):
            a,b=i*pi/18,(i+1)*pi/18
            ring(0,0,r*(.18+.92*sin(a)),r*cos(a),r*.92*(sin(b)-sin(a)),tint(c,1+.035*i),24,r*cos(b))
            for j in range(12):
                v=j*pi/6
                def rib(t):return (r*cos(t)*cos(v),r*cos(t)*sin(v),r*(.18+.92*sin(t)))
                beam(rib(a),rib(b),r*.021,tint(c,1.62))
        ring(0,0,1.07*r,r*.073,r*.37,trim,9,.005)
        ball(0,0,1.22*r,r*.085,trim)
def tiles(w,d,h=.1,c=None):
    cap(0,0,0,w,d,c or ivory,h)
    for a in range(4):
        with local(ang=a*pi/2):
            l,b=(w,d) if a%2==0 else (d,w)
            box(0,(b-.058)/2,h,l,.065,.091,ivory)
            box(0,(b-.058)/2,h+.09,l,.07,.025,trim)
def roofed(x,y,z,w,d,h,c=None,kind="house"):
    c=c or roof
    with local(x,y,z):
        if culture=="europe": gable(w,d,h,c)
        elif culture=="east": pagoda(w,d,h,c)
        else:
            tiles(w*.947,d*.947)
            if kind in ["house","hall","keep"]: dome(w*.105,0,.105,min(w,d)*.334,c)
            else:
                board(0,0,.108,w*.75,d*.69,OAK)
                for u in [-.27,0,.27]: box(u*w,0,.133,.05,d*.72,.05,WOOD)
def battlements(x,y,z,w,d):
    with local(x,y,z):
        cap(0,0,0,w+.065,d+.065,ivory)
        for i in range(4):
            with local(ang=i*pi/2):
                a,b=(w,d) if not i%2 else (d,w)
                box(0,b/2-.047,.045,a,.108,.09,wall)
                n=max(2,round((a-.08)/(.224 if culture=='islam' else .30)))
                for j in range(n):
                    u=(j/n-.5)*(a-.106)
                    if culture=="islam":
                        box(u,b/2-.049,.118,.128,.119,.11,vary(wall),.16)
                    else: cap(u,b/2-.049,.129,.151,.13,vary(ivory),.131)
def hall(x,y,z,w,d,h,kind="house",c=None,doors=True):
    with local(x,y,z):
        stone(0,0,0,w,d,h*.24)
        if culture=="islam": stone(0,0,.24*h,w,d,h*.76)
        else: box(0,0,h*.24,w,d,h*.76,ivory)
        for side in range(2):
            with local(ang=-pi/2*side):
                a,b=(w,d) if not side else (d,w)
                if culture!="islam":
                    for v in [.22,.94]: box(0,b/2,h*v,a+.045,.058,.064,wood)
                    for u in (-1,1):box(u*a*.48,b/2,0,.064,.068,h,wood)
                    if a>1:
                        for u in (-1,1):
                            box(u*a*.19,b/2,.1,.05,.067,h-.1,wood)
                            if culture=='europe':beam((u*a*.44,b/2,.24*h),(u*a*.22,b/2,h*.9),.042,wood)
                if doors and side==0:arch(0,b/2,.028,min(.37,a*.35),min(.595,h*.79),True)
                slots=([-1,1] if a>1.18 else []) if side==0 and doors else ([0] if a<1.1 else [-1,1])
                for u in slots: arch(a*.294*u,b/2,.36*h,min(.142,a*.18),.404*h)
        roofed(0,0,h,w+.17,d+.18,min(.73,d*.6),c,kind)
def turret(x,y,z,a,h,spire=False):
    with local(x,y,z):
        if culture=="islam":
            r=a*.425
            ring(0,0,0,r,h,wall,16,r*.89)
            for f in [.03,.63,.92]:
                ring(0,0,f*h,r*1.045,.062,ivory,16)
                ring(0,0,f*h-.03,r*.99,.035,trim,16)
            for i in range(10):
                with local(ang=i*pi/5):
                    box(0,.94*r,.66*h,.062,.018,h*.16,BLACK)
            ring(0,0,h-.065,a*.52,.15,ivory,16)
            ring(0,0,h+.053,a*.54,.053,trim,16)
            if spire:dome(0,0,h+.105,r)
            else:
                for j in range(14):
                    box(.44*a*cos(j*pi/7),.44*a*sin(j*pi/7),h+.107,.11,.11,.136,wall,.2)
        else:
            stone(0,0,0,a,a,h)
            cap(0,0,h*.23,a+.055,a+.055)
            cap(0,0,h*.76,a+.064,a+.064)
            for side in range(2):
                with local(ang=-pi*side/2):
                    for f in [.37,.8]:box(0,a/2+.006,h*f,.059,.026,h*.136,BLACK)
            if culture=="east":
                box(0,0,h,a*1.07,a*1.07,.29,wood)
                for i in range(2):
                    with local(ang=-pi*i/2):
                        box(0,a*.54,h+.08,a*.8,.014,.162,BLACK)
                        for u in [-.31,0,.31]:box(u*a,a*.55,h,.046,.044,.31,wood)
                pag_z=h+.32
                with local(z=pag_z):pagoda(a*1.38,a*1.38,a*.55,roof)
            elif spire:
                cap(0,0,h,a+.07,a+.07)
                box(0,0,h+.041,a*1.146,a*1.146,a*.92,slate,.04)
                for i in range(1,7):
                    b=a*1.142*(1-.953*i/7)
                    box(0,0,h+.041+a*.92*i/7,b+.039,b+.039,.026,vary(slate))
                ball(0,0,h+a*.96,.05,trim)
            else:battlements(0,0,h,a,a)
def keep():
    plinth(4,4)
    for i in range(4):
        with local(ang=i*pi/2):
            if i==0:
                for u in [-1,1]:
                    stone(u*1.09,1.52,.08,1.13,.38,.77)
                    battlements(u*1.09,1.52,.835,1.12,.38)
            else:
                stone(0,1.52,.075,3.13,.38,.76)
                battlements(0,1.52,.835,3.1,.38)
            turret(1.49,1.49,.09,.78,1.38 if i in (0,1) else 1.72,i>1 or culture=='islam')
    with local(0,1.505,.105):
        gatehouse(1.29,.55,1.207)
    with local(0,-.27,.115):
        stone(0,0,0,2.18,1.98,1.35)
        cap(0,0,.26,2.27,2.07)
        cap(0,0,1.29,2.27,2.07)
        for i in range(2):
            with local(ang=-i*pi/2):
                for x in (-.66,-.32,0,.32,.66):
                    arch(x,1.09 if i else .99,.69,.154,.346)
        if culture=="europe":
            battlements(0,0,1.34,2.27,2.07)
            hall(0,-.05,1.395,1.79,1.4,.92,"hall",slate)
            for i in [-1,1]:turret(i*.91,-.776,1.31,.55,1.22,True)
            pole(-.25,-.05,3.12,1.08)
        elif culture=="islam":
            tiles_top=1.36
            with local(z=tiles_top):tiles(2.32,2.11)
            ring(0,0,1.45,1.02,.54,wall,16)
            for j in range(16):
                with local(ang=j*pi/8):box(0,1.001,1.59,.086,.049,.27,slate)
            dome(0,0,1.97,1.025)
            for i in [-1,1]:turret(i*.98,-.86,1.43,.49,1.21,True)
            pole(-.99,.77,1.5,1.09)
        else:
            for j in range(3):
                a=2.68-.51*j
                z=1.35+.82*j
                box(0,0,z,a*.73,a*.68,.59,ivory)
                for i in range(4):
                    with local(ang=i*pi/2):
                        b=(.346 if i%2==0 else .37)*a
                        box(0,b,z+.123,a*.697,.06,.358,wood)
                        for q in range(9):
                            box((q-4)*.067*a,b+.03,z+.165,a*.046,.029,.228,BLACK)
                with local(z=z+.53):pagoda(a,a*.91,.504,roof)
            pole(0,0,4,1.07)
def gatehouse(w,d,h):
    for i in [-1,1]:
        stone(i*w*.352,0,0,w*.297,d,h)
        cap(i*w*.352,0,.04,w*.32,d+.066)
        box(i*w*.365,d/2+.017,h*.495,w*.121,.047,h*.346,flag)
    stone(0,0,h*.633,w,d,h*.367)
    arch(0,d*.5,-.003,w*.412,h*.812,True)
    if culture=='east': roofed(0,0,h,w*1.14,d*1.28,.324)
    else: battlements(0,0,h,w,d)

exec(Path(__file__).with_name("arrow_tower.py").read_text())
exec(Path(__file__).with_name("civic.py").read_text())
exec(Path(__file__).with_name("export.py").read_text())
