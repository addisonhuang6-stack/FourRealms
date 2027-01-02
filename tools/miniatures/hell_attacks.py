"""Hand-keyed Hell attacks in armature coordinates. Frame four is contact."""
from math import radians
from mathutils import Quaternion, Vector

# Lean, trunk twist, arm lift, arm azimuth, weapon elevation, weapon
# azimuth and forward weight transfer. The rig faces -Y, Z is vertical.
# Each attack has a different preparation, line of travel and follow-through.
REST = (0, 0, 22, 0, 90, 0, 0)
KEYS = {
    "Sweep": [
        REST, (-5, 23, 63, 47, 43, 57, -.2), (-8, 52, 86, 88, 5, 112, -.4),
        (1, 21, 84, 45, 3, 63, .3), (10, -30, 84, -13, 0, -11, .8),
        (12, -58, 81, -52, 3, -78, .8), (5, -28, 57, -28, 42, -50, .25), REST],
    "Slash": [
        REST, (-4, 20, 73, 46, 56, 64, -.15), (-7, 32, 116, 63, 51, 93, -.3),
        (5, 11, 102, 30, 32, 53, .35), (18, -23, 71, -10, -17, -12, 1),
        (20, -42, 45, -49, -34, -57, .85), (7, -12, 43, -21, 11, -49, .3), REST],
    "Cleave": [
        REST, (-6, 8, 97, 16, 85, 10, -.15), (-16, 12, 159, 10, 139, 0, -.5),
        (-4, 4, 135, 6, 79, -2, .1), (25, -12, 73, -3, -15, -7, 1),
        (32, -14, 39, 0, -34, -7, .9), (12, -5, 44, 4, 9, -2, .4), REST],
    "Thrust": [
        REST, (-3, 20, 14, 12, 42, 6, -.25), (-7, 36, -18, 14, 7, -4, -.55),
        (-4, 30, 8, 7, 2, -9, -.34), (19, -30, 92, -4, 0, -6, 1.45),
        (19, -30, 93, -4, 0, -6, 1.38), (5, 5, 49, 9, 9, -6, .38), REST],
}
X, Y, Z = (1,0,0), (0,1,0), (0,0,1)

def rot(axis, angle):
    return Quaternion(axis, radians(angle))

def pose(rig, name, move, index):
    lean, twist, raise_arm, reach, pitch, yaw, step = KEYS[move][index]
    bones = rig.pose.bones
    # The imported animation has its own Euler bases. Solve each requested
    # world orientation relative to its moving parent, never accumulate it.
    orientations = {}
    for b in bones:
        b.rotation_mode = 'QUATERNION'
        b.rotation_quaternion = Quaternion()
        b.location = (0,0,0)
        b.scale = (1,1,1)

    def aim(key, q):
        b = bones[key]
        basis = b.bone.matrix_local.to_quaternion()
        parent = b.parent
        while parent and parent.name not in orientations:
            parent = parent.parent
        if parent:
            local = orientations[parent.name].inverted() @ q
        else:
            local = q
        b.rotation_quaternion = basis.inverted() @ local @ basis
        orientations[key] = q

    def shift(key, x, y, z):
        b = bones[key]
        b.location = b.bone.matrix_local.to_quaternion().inverted() @ Vector((x,y,z))

    if name in ("hell-ram","hell-crusher"):
        # The back plates and neck load separately. Keep the feet planted.
        lift = [0, 10, 27, 19, -4, -15, -9, 0][index]
        if move == "Thrust":
            lift = [0,-6,-12,-9,0,5,2,0][index]
        elif move == "Sweep":
            lift = [0,1,2,0,0,2,1,0][index]
        elif move == "Cleave":
            lift *= 1.75
        aim("Body", rot(Z,twist*.22) @ rot(X,lean*.32))
        aim("Head", rot(Z,yaw*.54) @ rot(X,-lift))
        shift("Head", 0,-step*.16,.003*lift)
        for side in ("FL","FR","BL","BR"):
            aim("Leg."+side,rot(X,-step*6))
        return
    if name in ("hell-bird","hell-harrier"):
        # Bank, rake with the leading wing, dive or extend the beak.
        stroke = [0,26,58,35,-24,-46,-19,0][index]
        if move == "Thrust":
            stroke *= .44
        shift("Body",0,-step*.26,stroke*.004)
        aim("Body",rot(Z,twist*.63) @ rot(Y,reach*.43) @ rot(X,lean*1.1))
        aim("Head",rot(Z,yaw*.34) @ rot(X,lean*.86))
        for side, sign in (("L",-1),("R",1)):
            fan = (raise_arm-22)*.35 if move == "Cleave" else -step*22
            if move == "Sweep" and sign == 1:
                fan = (yaw-90)*.53 if 1 <= index <= 5 else 0
            q = rot(Z,sign*fan) @ rot(Y,reach*.34-sign*stroke)
            aim("Wing."+side,q)
            aim("Wingtip."+side,q @ rot(Y,sign*stroke*.60) @ rot(Z,sign*fan*.45))
        return

    mounted = "Rider.Torso" in bones
    prefix = "Rider." if mounted else ""
    boss = name == "hell-tidelord"
    caster = name in ("hell-pyre","hell-liar")
    if mounted:
        aim("HorseNeck",rot(X,step*10))
        aim("HorseHead",rot(X,step*16) @ rot(Z,-step*8))
    # Drive the blow from the hips and shoulder, head watching the victim.
    shift(prefix+"Torso",0,-step*(.17 if boss else .092),-abs(step)*.03)
    aim(prefix+"Torso",rot(Z,twist) @ rot(X,lean))
    aim(prefix+"Head",rot(Z,twist*.21) @ rot(X,lean*.35))
    # Keep a rider's weapon on the outside of the horse's neck.
    if mounted:
        reach += 23*max(0,step)
        pitch -= max(0,step)*10
    if boss and move in ("Slash","Cleave"):
        pitch = max(-18,pitch)
    aim(prefix+"UpperArm.R",rot(Z,reach) @ rot(X,22-raise_arm))
    aim(prefix+"Forearm.R",rot(Z,reach*.84) @ rot(X,(22-raise_arm)*.86))
    aim(prefix+"Hand.R",rot(Z,yaw) @ rot(X,90-pitch))
    if caster:
        # Casters echo the four attack directions with both hands.
        aim("UpperArm.L",rot(Z,-reach*.6) @ rot(X,(22-raise_arm)*.92))
        aim("Forearm.L",rot(Z,-reach*.6) @ rot(X,(22-raise_arm)*.74))
        aim("Hand.L",rot(Z,-yaw*.72) @ rot(X,(90-pitch)*.84))
    else:
        counter = (raise_arm-22)*.21
        aim(prefix+"UpperArm.L",rot(Z,-counter) @ rot(X,step*20-counter))
        aim(prefix+"Forearm.L",rot(Z,-counter) @ rot(X,step*13-counter))
