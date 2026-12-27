"""Extra views of each gate and scenery, using the architecture camera and lights."""
def oak(index):
    bark="674627"
    leaf=["67932f","99ab44","436b2d","71862d"][index]
    ring(0,0,0,.104,1.08,bark,8,.059)
    for j in range(9):
        theta=j*2.4
        rad=.365 if j<5 else .221
        x,y=rad*cos(theta),rad*sin(theta)
        z=.87+j*.064
        beam((0,0,z-.54),(x,y,z),.055,bark)
        for k in range(9):
            phi=k*2.4
            d=rng.uniform(.08,.28)
            lz=z+rng.uniform(-.09,.21)
            color=tint(leaf,(.65+(lz-.8)*.73)*rng.uniform(.65,1.28))
            ball(x+d*cos(phi),y+d*sin(phi),lz,rng.uniform(.14,.26),color,6,rng.uniform(.17,.30))
    for k in range(75):
        x=rng.uniform(-.62,.62)
        y=rng.uniform(-.62,.62)
        if x*x+y*y>.408: continue
        ball(x,y,1.79-(x*x+y*y)*1.22,.056,tint(leaf,rng.uniform(1.0,1.9)),5,.04)

def fieldstone(index):
    for i in range(11):
        d=0 if i==0 else rng.uniform(.21,.55)
        r=.32 if i==0 else rng.uniform(.04,.19)
        x,y=d*cos(i*2.4),d*sin(i*2.4)
        with local(x,y,0,ang=i):
            box(0,0,0,r*1.77,r*1.45,r*.83,vary(["998b72","878988"][index],.28),.64)
    for k in range(14):
        x,y=.43*cos(k*2.39),.43*sin(k*2.39)
        beam((x,y,0),(x*1.23,y*1.23,rng.uniform(.06,.22)),.037,vary("829340"))

def extra_assets():
    global culture,wall,ivory,wood,roof,slate,trim,flag
    for culture in ["europe","islam","east"]:
        wall,ivory,wood,roof,slate,trim,flag=palettes[culture]
        for facing in range(8):
            rng.seed(101)
            # Local +Y projects southwest. Positive turns are clockwise in screen space.
            with local(ang=(facing-5)*pi/4):
                gatehouse(1.05,.62,1.39)
                with local(ang=pi): arch(0,.307,0,.414,1.115,True)
                box(0,.32,1.29,.324,.06,.072,trim)
                for x in [-.393,.393]: box(x,.333,1.04,.104,.037,.224,flag)
            render("facing-%s-%s"%(culture,facing),1,1)
        rng.seed(332)
        hall(0,0,.08,1.94,1.72,1.03,"house")
        plinth(2,2)
        pole(.81,-.72,1.18,1.18)
        render("ward-"+culture,2,2)
    for n in range(4):
        rng.seed(888+n)
        oak(n)
        render("oak-"+str(n),1,1)
    for n in range(2):
        rng.seed(228+n)
        fieldstone(n)
        render("stone-"+str(n),1,1)
    for i in range(16):
        with local(ang=i*pi/8): box(0,.296,.01,.114,.113,.296,vary("b79b7f"))
    ring(0,0,.21,.245,.01,"34747d",16)
    for i in [-1,1]: box(i*.292,0,.12,.062,.065,.78,WOOD)
    with local(z=.86): gable(.885,.684,.28,"344762")
    beam((-.34,0,.655),(.37,0,.655),.07,WOOD)
    beam((.02,0,.655),(.02,0,.15),.016,STRAW)
    render("well",1,1)
extra_assets()
