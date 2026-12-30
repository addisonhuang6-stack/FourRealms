"""Fortification kit. Tier 2 uses the existing masonry kit.
Run blender -b -P tools/architecture/render.py -- <output> ramparts
then python3 tools/architecture/install_ramparts.py <output>.
"""

def log_screen(length, depth, z, height, pointed):
    # Vertical split logs, a pair of crossing braces and two rails.
    count = round(length/.125)
    for i in range(count):
        x = (i+.5)*length/count - length/2
        top = height + rng.uniform(-.024,.024)
        ring(x,0,z,.076,top,vary(wood if culture == "east" else WOOD,.39),8)
        ring(x,0,z+top,.076,.154 if pointed else .034,vary(OAK),8,.006 if pointed else .054)
    for side in [-1,1]:
        y = side * depth
        for h in [.21,.83]:
            box(0,y,z+height*h,length,.059,.065,DARK)
        for sign in [-1,1]:
            beam((0,y*1.24,z+height*.21),(sign*length*.42,y*1.24,z+height*.83),.047,OAK)

def early_wall(corner,tier):
    d = .84 if corner else .36
    plinth_h = .51 if tier else .115
    stone(0,0,0,1.004,d+.075,plinth_h,tint(wall,.86))
    cap(0,0,plinth_h,1.005,d+.08)
    z = plinth_h+.035
    top = (.995 if tier else .91)+(.19 if corner else 0)
    if corner:
        box(0,0,z,.746,.746,top-z,WOOD)
    else:
        board(0,0,z,1,d,OAK)
    for i in range(4 if corner else 2):
        with local(ang=i*pi/(2 if corner else 1)):
            with local(y=(.4 if corner else .093)):
                log_screen(.85 if corner else 1,.075,z,top-z,not tier)
    if tier:
        # A raised fighting platform, projecting joists and a low parapet.
        width = .93 if corner else .52
        for x in [-.32,0,.32]: box(x,0,top-.05,.074,width+.12,.082,DARK)
        board(0,0,top+.023,1,width)
        for i in range(4 if corner else 2):
            with local(ang=i*pi/(2 if corner else 1)):
                for x in [-.375,-.125,.125,.375]:
                    box(x,width*.455,top+.05,.158,.085,.14,vary(wood),.35 if culture=='islam' else 1)
        if culture == 'east' or corner:
            roofed(0,0,top+.17,1.04,width+.11,.202,roof)

def reinforced(kind,tier):
    gate = kind == "gate"
    corner = kind == "corner"
    d = .93 if corner else (.62 if gate else .53)
    h = (1.42 if gate else (1.3 if corner else 1.12)) + .105*(tier-3)
    if gate:
        for sign in [-1,1]:
            stone(sign*.37,0,0,.29,d,h)
        stone(0,0,1.07,1.035,d,h-1.07)
        for turn in [0,pi]:
            with local(ang=turn): arch(0,d*.5,-.003,.445,1.13,True)
    else:
        stone(0,0,.004,1.004,d,h,tint(wall,.78 if tier==4 else 1))
        box(0,0,.002,1.003,d+.16,.38,tint(wall,.68),.88)
    for i in range(4 if corner else 2):
        with local(ang=i*pi/(2 if corner else 1)):
            y = (.5 if corner and i%2 else d/2)
            for x in [-.381,.381] if gate or corner else [0]:
                box(x,y,0,.19,.232,h,tint(wall,.72),.78)
                for z in [.074,.39,h-.25]:
                    cap(x,y,z,.21,.246,ivory,.061)
                box(x,y+.109,h*.62,.085,.018,.193,flag if gate else BLACK)
            if gate:
                box(0,y+.012,h-.145,.497,.035,.089,flag)
            elif not corner:
                for x in [-.282,.282]: box(x,y+.003,h-.35,.048,.037,.164,BLACK)
            for j in range(5):
                box((j-2)*.2,y,h-.123,.087,.169,.134,ivory,.91)
    cap(0,0,h,1.01,d+.15,slate,.09)
    cap(0,0,h+.084,1.015,d+.167,trim,.04)
    if tier==3:
        if culture=="east": roofed(0,0,h+.12,1.056,d+.226,.222,roof)
        else: battlements(0,0,h+.121,.96,d+.08)
    else:
        # Covered gallery of tall narrow firing slits.
        z=h+.121
        box(0,0,z,1.008,d+.114,.232,BLACK)
        for i in range(4):
            width,depth=(d+.12,1.01) if i%2 else (1.01,d+.12)
            with local(ang=i*pi/2):
                for j in range(4):
                    x=(j-1.5)*width/4
                    box(x,depth*.5,z,.168*width,.055,.224,wood if culture=='east' else wall)
        cap(0,0,z+.228,1.04,d+.166,trim)
        roofed(0,0,z+.275,1.058,d+.265,.33 if corner or gate else .235,slate if culture=='europe' else roof)

def early_gate(tier):
    for sign in [-1,1]:
        if tier: stone(.377*sign,0,0,.258,.59,1.21)
        else:
            for y in [-.19,0,.19]:
                for x in [.306,.46]:
                    ring(x*sign,y,0,.103,1.23,vary(WOOD),8)
                    for z in [.18,.94]: ring(x*sign,y,z,.109,.068,IRON,8)
    box(0,0,1.075,1.07,.557,.117,DARK)
    for i in range(8): box((i-3.5)*.064,0,.005,.061,.105,1.081,vary(wood))
    for i in [0,pi]:
        with local(ang=i):
            for z in [.18,.84]: box(0,.057,z,.54,.046,.061,IRON)
            box(0,.27,1.112,1.08,.069,.072,OAK)
            for x in [-.381,.381]: box(x,.31,.694,.106,.026,.315,flag)
    if tier or culture=='east': roofed(0,0,1.19,1.108,.772,.237)
    else:
        for x in [-.42,-.21,0,.21,.42]: box(x,0,1.187,.141,.518,.163,wood,.3 if culture=='islam' else 1)

for culture in ["europe","islam","east"]:
    wall,ivory,wood,roof,slate,trim,flag=palettes[culture]
    for tier in [0,1,3,4]:
        for kind in ["wall","corner","gate"]:
            for facing in (range(8) if kind=="gate" else [-1]):
                key = "facing-%s-%d"%(culture,facing) if facing>=0 else culture+"-"+kind
                name = key+"-t"+str(tier)
                if (OUT/(name+".json")).exists(): continue
                rng.seed(337+tier)
                with local(ang=(facing-5)*pi/4 if facing>=0 else 0):
                    if tier>=3: reinforced(kind,tier)
                    elif kind=="gate": early_gate(tier)
                    else: early_wall(kind=="corner",tier)
                render(name,1,1)
