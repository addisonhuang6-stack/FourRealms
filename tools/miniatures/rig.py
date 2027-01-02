import bpy,bmesh,math,os,json,time,sys
from collections import defaultdict,Counter
from mathutils import Vector,Euler,Quaternion

FPS=30
TAU=math.tau

def reset_scene():
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 for collection in [bpy.data.actions,bpy.data.meshes,bpy.data.armatures,bpy.data.materials]:
  for item in list(collection):
   if item.users==0:collection.remove(item)

class Rig:
 def __init__(self,name):self.name=name;self.defs={};self.parents={};self.actions=[]
 def bone(self,name,pos,parent='Root'):
  self.defs[name]=Vector(pos);self.parents[name]=parent if name!='Root' else None
 def create(self):
  ar=bpy.data.armatures.new(self.name+' skeleton');self.ob=bpy.data.objects.new(self.name+' rig',ar);bpy.context.collection.objects.link(self.ob)
  bpy.context.view_layer.objects.active=self.ob;self.ob.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
  for name,pos in self.defs.items():
   b=ar.edit_bones.new(name);b.head=pos;b.tail=pos+Vector((0,0,.12));b.use_deform=True
  for name,parent in self.parents.items():
   if parent:ar.edit_bones[name].parent=ar.edit_bones[parent]
  bpy.ops.object.mode_set(mode='OBJECT')
  self.basis={n:self.ob.data.bones[n].matrix_local.to_quaternion() for n in self.defs}
  self.ob.animation_data_create()
 def zero(self):
  for pb in self.ob.pose.bones:
   pb.rotation_mode='QUATERNION';pb.rotation_quaternion=Quaternion();pb.location=(0,0,0);pb.scale=(1,1,1)
 def rot(self,name,x=0,y=0,z=0):
  if name not in self.defs:return
  q=Euler((x,y,z),'XYZ').to_quaternion();b=self.basis[name]
  self.ob.pose.bones[name].rotation_quaternion=b.inverted()@q@b
 def loc(self,name,x=0,y=0,z=0):
  if name in self.defs:self.ob.pose.bones[name].location=self.basis[name].inverted()@Vector((x,y,z))
 def scale(self,name,x=1,y=1,z=1):
  # All rest bones point vertically: local Y is world Z, local Z is -world Y.
  if name in self.defs:self.ob.pose.bones[name].scale=(x,z,y)
 def clip(self,name,seconds,loop,fn,ground=False):
  seconds=round(seconds*FPS)/FPS
  action=bpy.data.actions.new(name);self.ob.animation_data.action=action
  action['loop']=loop;action['duration_seconds']=seconds
  end=round(seconds*FPS);frames=list(range(0,end+1,1 if ground else 3))
  if frames[-1]!=end:frames.append(end)
  for f in frames:
   bpy.context.scene.frame_set(f);self.zero();fn(f/end)
   if ground and hasattr(self,'mesh'):
    bpy.context.view_layer.update();ev=self.mesh.evaluated_get(bpy.context.evaluated_depsgraph_get());me=ev.to_mesh()
    floor=min((ev.matrix_world@v.co).z for v in me.vertices);ev.to_mesh_clear()
    if floor < -0.00001:self.ob.pose.bones['Root'].location+=self.basis['Root'].inverted()@Vector((0,0,.002-floor))
   for pb in self.ob.pose.bones:
    pb.keyframe_insert('location',frame=f,group=pb.name);pb.keyframe_insert('rotation_quaternion',frame=f,group=pb.name);pb.keyframe_insert('scale',frame=f,group=pb.name)
  # Clamp end poses for non-looping clips. Looping is set by the game engine.
  for layer in action.layers:
   for strip in layer.strips:
    for bag in strip.channelbags:
     for curve in bag.fcurves:
      for k in curve.keyframe_points:k.interpolation='LINEAR'
  self.actions.append({'name':name,'duration':seconds,'loop':loop,'action':action})
  self.ob.animation_data.action=None;self.zero()

def humanoid_bones(r,offset=(0,0,0),scale=1,prefix='',parent='Root',width=.39):
 off=Vector(offset)
 def b(n,p,par):r.bone(prefix+n,off+Vector(p)*scale,prefix+par if par else parent)
 b('Hips',(0,0,.72),'');b('Torso',(0,0,.92),'Hips');b('Head',(0,0,1.37),'Torso')
 for s,side in [(-1,'L'),(1,'R')]:
  b('UpperArm.'+side,(s*(width/2+.03),0,1.25),'Torso')
  b('Forearm.'+side,(s*(width/2+.08),-.08,1.06),'UpperArm.'+side)
  b('Hand.'+side,(s*(width/2+.11),-.16,1.0),'Forearm.'+side)
  b('Thigh.'+side,(s*.115,0,.59),'Hips');b('Shin.'+side,(s*.115,0,.32),'Thigh.'+side);b('Foot.'+side,(s*.115,-.02,.12),'Shin.'+side)

def human_group(p,material,name,scale=1,offset=(0,0,0),prefix=''):
 x,y,z=(Vector(p)-Vector(offset))/scale
 broad=name in ['common-sapper','common-silver','sig-persian-breaker','hell-tidelord']
 w=.52 if broad else (.33 if name=='common-archer' else .39)
 if name=='hell-tidelord' and y>.37:return 'Wreck'
 if name=='hell-liar':
  if z>1.51:return 'Head'
  if x>.15 and z>1.3:return 'Hand.R'
  return 'Torso' if z>.8 else 'Robe'
 if name=='sig-persian-ballista' and (p[0]>-.20 or (p[1]<-.22 and p[0]>-.35)):
  if material in ['iron','white','arrow'] and p[2]>.88:return 'BallistaBow'
  return 'Ballista'
 if name=='sig-ming-crossbow' and y<-.23 and .87<z<1.19:return 'Weapon'
 if name=='common-silver' and y<-.3 and x>.18:return prefix+'Hand.R'
 if y>.20 and z>.57:return prefix+'Torso'
 # Polearms, shields, bows, sword blades and tools remain rigid with the hand.
 if x>.26 and (y<-.10 or z>1.35):return prefix+'Hand.R'
 if x<-.25 and y<-.12:return prefix+'Hand.L'
 if z>=1.38:return prefix+'Head'
 if abs(x)>w/2+.015 and z>.82:
  side='R' if x>0 else 'L'
  return prefix+('UpperArm.' if z>1.10 else 'Forearm.')+side
 if z<.57:
  side='R' if x>0 else 'L'
  return prefix+('Foot.' if z<.14 else ('Shin.' if z<.34 else 'Thigh.'))+side
 if z<.92:return prefix+'Hips'
 return prefix+'Torso'

def rig_unit(name):
 r=Rig(name);r.bone('Root',(0,0,0))
 scale=.76 if name=='hell-ember' else (1.5 if name=='hell-tidelord' else 1)
 if name=='hell-bird':
  r.bone('Body',(0,0,.8));r.bone('Head',(0,-.24,.85),'Body')
  for s,side in [(-1,'L'),(1,'R')]:r.bone('Wing.'+side,(s*.12,0,.85),'Body');r.bone('Wingtip.'+side,(s*.57,.1,.98),'Wing.'+side)
  def group(p,m):
   if abs(p[0])>.20:return ('Wingtip.' if abs(p[0])>.62 else 'Wing.')+('R' if p[0]>0 else 'L')
   return 'Head' if p[1]<-.24 else 'Body'
  r.kind='bird';r.group=group;return r
 if name=='hell-ram':
  r.bone('Body',(0,.05,.68));r.bone('Head',(0,-.48,.70),'Body')
  for x,side in [(-.28,'L'),(.28,'R')]:
   for y,end in [(-.40,'F'),(.47,'B')]:r.bone('Leg.'+end+side,(x,y,.58),'Body')
  def group(p,m):
   if p[2]<.56:return 'Leg.'+('F' if p[1]<0 else 'B')+('R' if p[0]>0 else 'L')
   return 'Head' if p[1]<-.53 else 'Body'
  r.kind='ram';r.group=group;return r
 if name in ['common-rider','sig-frank-rider','sig-arab-lancer','hell-knight']:
  r.bone('Horse',(0,.05,.78));r.bone('HorseNeck',(0,-.30,.88),'Horse');r.bone('HorseHead',(0,-.53,1.15),'HorseNeck');r.bone('Tail',(0,.55,.91),'Horse')
  for x,side in [(-.17,'L'),(.17,'R')]:
   for y,end in [(-.29,'F'),(.43,'B')]:r.bone('Leg.'+end+side,(x,y,.65),'Horse');r.bone('Knee.'+end+side,(x,y,.32),'Leg.'+end+side)
  humanoid_bones(r,(0,.08,.34),prefix='Rider.',parent='Horse')
  def group(p,m):
   x,y,z=p
   if y>.57:return 'Tail'
   if z>1.04 and y>-.28:return human_group(p,m,name,offset=(0,.08,.34),prefix='Rider.')
   if abs(x)>.27 and y<-.1 and z>1.04:return 'Rider.Hand.R' if x>0 else 'Rider.Hand.L'
   if y<-.44 and z>.90:return 'HorseHead'
   if y<-.27 and z>.76:return 'HorseNeck'
   if abs(x)>.24 and -.18<y<.18 and .5<z<1.04 and m!='red':return 'Rider.Thigh.R' if x>0 else 'Rider.Thigh.L'
   if z<.63 and abs(x)>.07 and (m!='red' or z<.4):return ('Knee.' if z<.32 else 'Leg.')+('F' if y<.1 else 'B')+('R' if x>0 else 'L')
   return 'Horse'
  r.kind='rider';r.group=group;return r
 width=.52 if name in ['common-sapper','common-silver','sig-persian-breaker','hell-tidelord'] else (.33 if name=='common-archer' else .39)
 offset=(-.58,.12,0) if name=='sig-persian-ballista' else (0,0,0)
 humanoid_bones(r,offset,scale,width=width)
 if name=='hell-tidelord':r.bone('Wreck',(0,.70*scale,.10*scale))
 if name=='hell-liar':r.bone('Robe',(0,0,.10));r.kind='liar'
 elif name=='sig-persian-ballista':r.bone('Ballista',(.42,0,.72));r.bone('BallistaBow',(.42,-.48,.94),'Ballista');r.kind='ballista'
 else:r.kind='human'
 if name=='trade-cart':
  for side,x in [('L',-.39),('R',.39)]:r.bone('Wheel.'+side,(x,.76,.29))
 if name=='sig-ming-crossbow':r.bone('Weapon',(0,-.38,1.04),'Torso')
 r.group=lambda p,m:human_group(p,m,name,scale,offset)
 return r

def smooth(t):return t*t*(3-2*t)
def human_clips(r,name):
 prefix='Rider.' if r.kind=='rider' else ''
 def idle(t):
  # Fixed hips and feet. The wrist counters the shoulder to steady long spears.
  a=.5-.5*math.cos(TAU*t)
  r.loc(prefix+'Torso',z=.025*a);r.rot(prefix+'Head',x=-.018*a,z=.036*a)
  for side in ['L','R']:
   r.rot(prefix+'UpperArm.'+side,x=.021*a)
   r.rot(prefix+'Hand.'+side,x=-.018*a)
  if r.kind=='rider':r.rot('HorseNeck',x=.029*a);r.rot('Tail',z=.045*a)
  if r.kind=='liar':r.rot('Torso',y=.025*a);r.rot('Robe',x=.018*a)
 def walk(t):
  s=math.sin(TAU*t);c=math.cos(TAU*t)
  if r.kind=='rider':
   r.loc('Horse',z=.025*(1-math.cos(TAU*2*t)));r.rot('HorseNeck',x=.04*s)
   r.loc('Rider.Hips',z=.015*math.cos(TAU*2*t))
   for leg,phase in [('FL',0),('BR',0),('FR',math.pi),('BL',math.pi)]:
    a=math.sin(TAU*t+phase);r.rot('Leg.'+leg,x=.33*a);r.rot('Knee.'+leg,x=-.25*max(0,-a))
   r.rot('Tail',z=.12*s)
  elif r.kind=='liar':
   r.loc('Root',z=.035*(1-c));r.rot('Torso',x=.04*s);r.rot('Robe',y=.08*s)
  else:
   r.loc('Hips',z=.025*(1-math.cos(TAU*2*t)));r.rot('Torso',z=.035*s)
   for side,sign in [('L',1),('R',-1)]:
    a=s*sign;r.rot('Thigh.'+side,x=.37*a);r.rot('Shin.'+side,x=-.32*max(0,-a));r.rot('Foot.'+side,x=-.08*a)
    if name not in ['common-spear','sig-arab-spear','sig-sengoku-ashigaru','trade-cart']:r.rot('UpperArm.'+side,x=-.18*a)
   if 'Wreck' in r.defs:r.rot('Wreck',z=.04*s)
  if name=='trade-cart':
   for side in ['L','R']:r.rot('Wheel.'+side,x=TAU*t)
 def attack(t):
  a=math.sin(math.pi*t)**2;wind=math.sin(TAU*t)
  bowuser=name in ['common-archer','common-warden','sig-ming-crossbow']
  pole=name in ['common-spear','sig-arab-spear','sig-sengoku-ashigaru','sig-arab-lancer']
  if bowuser:
   draw=smooth(min(t/.55,1)) if t<.55 else max(0,1-(t-.55)/.18)
   r.rot(prefix+'UpperArm.L',x=-.48*draw,z=-.45*draw);r.rot(prefix+'Forearm.L',z=-.55*draw)
   r.rot(prefix+'UpperArm.R',x=-.35*a);r.loc(prefix+'UpperArm.R',y=-.26*a,z=.22*a);r.rot(prefix+'Torso',z=.18*draw)
   if 'Weapon' in r.defs:r.loc('Weapon',y=.09*math.exp(-((t-.62)/.10)**2))
  elif r.kind=='ballista':
   r.rot('UpperArm.R',x=-.45*a);r.rot('Forearm.R',x=-.35*a)
   recoil=math.exp(-((t-.62)/.10)**2);r.loc('BallistaBow',y=.09*recoil);r.scale('BallistaBow',x=1-.08*a)
  elif name in ['hell-liar','sig-byzantine-fire']:
   r.rot(prefix+'UpperArm.R',x=-.48*a);r.rot(prefix+'Forearm.R',x=-.26*a);r.rot(prefix+'Head',x=.06*a)
  elif pole or name=='sig-byzantine-guard':
   # Lower the shaft from the shoulder and extend along the facing axis.
   lower=smooth(min(1,t/.42))*smooth(min(1,(1-t)/.29))
   jab=math.exp(-((t-.56)/.16)**2)
   r.rot(prefix+'Hand.R',x=(0 if name=='sig-arab-lancer' else 1.49)*lower)
   r.loc(prefix+'Torso',y=.085*lower-.24*jab,z=-.055*jab)
   r.loc(prefix+'UpperArm.R',x=-.13*lower,y=-.22*jab,z=.09*lower)
   if name!='sig-byzantine-guard':
    r.loc(prefix+'UpperArm.L',x=.29*lower,y=-.22*lower-.19*jab,z=.09*lower)
   r.rot(prefix+'Torso',x=-.10*jab,z=-.14*lower+.29*jab)
  else:
   # The blades point up at rest. Cock the elbow, rotate the wrist through
   # the target and follow through across the centre instead of waving up.
   load=math.sin(math.pi*min(1,t/.51))**2
   blow=math.exp(-((t-.59)/.18)**2)
   heavy=name in ('common-militia','common-sapper','peasant','sig-persian-breaker')
   r.rot(prefix+'Torso',x=.14*load-.22*blow,z=.48*load-.59*blow)
   r.loc(prefix+'Torso',y=.044*load-.144*blow,z=-.05*blow)
   r.rot(prefix+'UpperArm.R',x=-1.72*load-.72*blow,y=-.51*load,z=.19*load)
   r.rot(prefix+'Forearm.R',x=-.68*load-.38*blow)
   r.rot(prefix+'Hand.R',x=1.64*load+(3.12 if heavy else 2.72)*blow,y=.46*load-.34*blow)
   r.rot(prefix+'UpperArm.L',x=-.21*a,z=.29*blow)
  if r.kind=='rider':r.rot('HorseNeck',x=.13*a)
 def hit(t):
  a=math.sin(math.pi*t)**1.3
  r.rot(prefix+'Torso',x=.43*a,y=-.28*a,z=-.19*a)
  r.loc(prefix+'Torso',y=.088*a,z=-.09*a)
  r.rot(prefix+'Head',x=.24*a,z=.32*a)
  for side,d in [('L',-1),('R',1)]:r.rot(prefix+'UpperArm.'+side,x=.36*a,y=-d*.49*a)
  if r.kind=='rider':r.rot('HorseNeck',x=.21*a)
 def block(t):
  a=min(1,t*4,(1-t)*4)
  shield=name in ('common-militia','common-silver','sig-frank-knight','sig-frank-rider','sig-byzantine-guard','sig-ming-armor','sig-persian-breaker')
  r.rot(prefix+'Torso',x=-.22*a,z=(.32 if shield else -.32)*a)
  r.loc(prefix+'Torso',z=-.105*a)
  r.rot(prefix+'Head',x=-.26*a)
  r.rot(prefix+'UpperArm.L',x=-1.10*a,z=.44*a)
  r.rot(prefix+'Forearm.L',x=-.43*a)
  r.rot(prefix+'Hand.L',x=1.42*a,z=-.58*a)
  r.loc(prefix+'UpperArm.L',x=.14*a)
  r.rot(prefix+'UpperArm.R',x=(-.25 if shield else -1.1)*a,z=-.35*a)
  r.rot(prefix+'Hand.R',x=(.40 if shield else 1.25)*a,y=(-.52 if shield else -1.34)*a)
  if r.kind=='rider':r.rot('HorseNeck',x=-.17*a)
 def death(t):
  a=smooth(min(1,t/.82));r.rot('Root',x=-1.43*a,y=.22*a);r.loc('Root',z=.48*a)
  r.rot(prefix+'Head',x=.22*a);r.rot(prefix+'UpperArm.R',z=.28*a);r.rot(prefix+'UpperArm.L',z=-.32*a)
  if r.kind=='rider':r.rot('Root',y=1.48*a);r.loc('Root',z=.55*a);r.rot('HorseHead',x=.20*a)
 r.clip('Idle',2,True,idle,True)
 r.clip('Walk',1.0 if r.kind!='liar' else 1.8,True,walk,True)
 r.clip('Attack',1.2,False,attack,True);r.clip('Hit',.5,False,hit,True);r.clip('Block',.6,False,block,True);r.clip('Death',1.4,False,death,True)

