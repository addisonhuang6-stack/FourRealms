"""A staffed firing deck for all three kingdoms' architecture sets."""

def lookout(x,y,z,angle):
    with local(x,y,z,ang=angle):
        # Two boots, tunic, hood with a dark aperture and steel brow.
        for s in [-1,1]:
            beam((s*.062,0,.019),(s*.047,0,.22),.069,DARK)
            box(s*.06,.021,0,.071,.116,.045,BLACK)
        ring(0,0,.166,.121,.236,flag,8,.089)
        ring(0,0,.223,.113,.045,DARK,8)
        ball(0,.021,.465,.095,IRON,9,.11)
        box(0,.103,.427,.113,.034,.073,"b5774b")
        ring(0,.019,.503,.109,.067,"cdd9e2",8,.044)
        ring(0,.019,.49,.127,.029,"536572",8)
        # Drawn bow, arrow and quiver.
        beam((-.104,0,.365),(-.128,.282,.353),.064,ivory)
        beam((.112,0,.346),(.081,.132,.381),.069,ivory)
        beam((.081,.132,.381),(-.063,.083,.378),.064,WOOD)
        bow=[(-.14,.306-.124*(i/3)**2,.366+i*.097) for i in range(-3,4)]
        for a,b in zip(bow,bow[1:]): beam(a,b,.027,"e7a440")
        for k in (0,6):beam(bow[k],(-.085,.055,.373),.009,ivory)
        beam((-.085,.055,.373),(-.146,.444,.369),.018,STRAW)
        beam((.055,-.124,.197),(.129,-.091,.512),.074,WOOD)
        for i in range(3):
            beam((.117,-.088,.499),(.132+i*.021,-.107,.586+i*.025),.018,STRAW)

def arrow_tower():
    deck=2.28
    # A tall narrow base connects to the wall at any heading.
    if culture=="islam":
        ring(0,0,.106,.49,2.09,wall,16,.425)
        for i in range(16):
            ring(0,0,.175+i*.126,.494-i*.004,.019,tint(wall,.77),16)
        for z in [.19,1.27,1.94,2.04]:
            ring(0,0,z,.504,.068,ivory,16)
        for i in range(8):
            with local(ang=i*pi/4):
                box(0,.449,1.43,.063,.033,.335,BLACK)
                box(0,.447,1.759,.106,.046,.055,trim,.24)
    else:
        stone(0,0,.106,.798,.798,2.01,wall,14)
        for z in [.17,1.216,1.935]:
            cap(0,0,z,.884,.884,ivory,.097)
        for j in range(4):
            with local(ang=j*pi/2):
                for k in [-1,1]:
                    box(k*.168,.402,1.441,.061,.035,.298,BLACK)
                    box(k*.168,.416,1.746,.119,.054,.042,ivory)
                    if culture=="east":
                        box(k*.375,.39,.216,.075,.072,1.803,wood)
    # Cantilevered plank deck, projecting timber brackets and pennants.
    for i in range(4):
        with local(ang=i*pi/2):
            for u in [-.326,.326]:
                beam((u,.39,1.77),(u,.664,2.205),.086,wood)
                box(u,.491,2.106,.093,.417,.101,DARK)
            box(0,.593,2.183,1.35,.149,.086,wood)
            box(0,.685,1.723,.254,.036,.468,flag)
            box(0,.694,1.761,.262,.04,.035,trim)
    board(0,0,deck-.024,1.315,1.315,OAK)
    for i in range(4):
        with local(ang=i*pi/2):
            for u in [-.614,-.279,.279,.614]:
                box(u,.619,deck,.073,.082,.246,wood)
                box(u,.619,deck+.244,.091,.093,.034,trim)
            box(0,.625,deck+.144,1.313,.071,.058,wood)
            box(0,.619,deck+.029,1.305,.069,.064,DARK)
    # A small shelter at the back leaves both marksmen visible from above.
    with local(-.247,-.247,deck):
        for x in (-.275,.275):
            for y in (-.275,.275): box(x,y,0,.062,.062,.538,wood)
        box(0,-.241,.087,.551,.067,.43,DARK)
        if culture=="islam":
            cap(0,0,.518,.733,.733,ivory)
            dome(0,0,.576,.398,roof)
        elif culture=="east": roofed(0,0,.522,1.014,.977,.411,roof)
        else:
            for i in range(6):
                width=.959-i*.137
                box(0,0,.52+i*.085,width,width,.101,tint("31527b",1.0+i*.085),(width-.161)/width)
            ring(0,0,1.021,.051,.148,trim,8,.005)
    pole(-.562,-.514,deck+.633,.991)
    lookout(.43,-.061,deck,-pi/2)
    lookout(-.052,.427,deck,0)
    ring(.386,.395,deck,.091,.19,WOOD,9)
    for k in range(6):
        x,y=.386+sin(k)*.065,.395+cos(k)*.065
        beam((.386,.395,deck+.05),(x,y,deck+.364),.018,STRAW)

