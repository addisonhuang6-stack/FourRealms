"""Courtyard layouts and working props, in common map units."""
def fence(x,y,w,n=5):
    for i in range(n+1):
        box(x+(i/n-.5)*w,y,.084,.048,.05,.267,vary(WOOD))
    for zz in [.18,.302]:box(x,y,zz,w+.03,.038,.037,OAK)
def barrel(x,y,z,r=.103):
    ring(x,y,z,r,.242,vary(OAK),10)
    for zz in [.04,.186]:ring(x,y,z+zz,r+.007,.025,IRON,10)
    box(x,y,z+.242,r*1.75,.019,.008,WOOD)
def cart(x,y,z,ore):
    with local(x,y,z):
        board(0,0,.16,.385,.569)
        for u in [-1,1]:
            box(.182*u,0,.17,.033,.56,.19,OAK)
            box(.12*u,.45,.16,.027,.55,.034,WOOD)
            box(0,.277*u,.163,.36,.028,.194,WOOD)
            # Wheels and iron rims.
            with local(.235*u,0,.146):
                for j in range(12):
                    def p(t):return 0,.139*cos(t*pi/6),.139*sin(t*pi/6)
                    beam(p(j),p(j+1),.035,IRON)
                    if j%2==0:beam((0,0,0),p(j),.021,OAK)
                ball(0,0,0,.043,trim)
        for i in range(19):
            x=rng.uniform(-.106,.106); y=rng.uniform(-.213,.213)
            ball(x,y,.398-abs(y)*.3,rng.uniform(.054,.097),vary(ore,.3),5)
def awning(x,y,z,w,d,c):
    with local(x,y,z):
        for i in [-1,1]:
            for j in [-1,1]:
                box(w*.43*i,d*.43*j,0,.039,.04,.66,wood)
        if culture=="islam":
            for i in range(4):
                with local(ang=i*pi/2):
                    a,b=(w,d) if i%2==0 else (d,w)
                    for j in range(4):
                        poly([(0,0,.98),(a*(j/4-.5),b*.5,.59),(a*((j+1)/4-.5),b*.5,.59)],c if j%2==0 else ivory)
            ball(0,0,1,.047,trim)
        elif culture=="east":
            with local(z=.663):pagoda(w,d,.275,roof)
        else:
            for i in range(7):
                a=(i/7-.5)*w; b=a+w/7
                for u in (-1,1):
                    poly([(a,0,.822),(b,0,.822),(b,d*.5*u,.56),(a,d*.5*u,.56)],c if i%2==0 else ivory)
        for j in range(7):
            a=w*(j/7-.5)
            box(a+w/14,d*.5,.473,w/7-.004,.029,.139,c if culture=="east" or j%2==0 else ivory)
        box(0,.32*d,0,w*.84,.239,.214,WOOD)
        for i in range(6):
            for j in range(2):
                ball(w*.123*(i-2.5),.32*d+(j-.5)*.103,.239,.061,vary([GREEN,"c5351a",LIGHT][i//2]),6)
def rack(x,y):
    with local(x,y,.105):
        for i in [-1,1]:
            box(.309*i,0,0,.047,.08,.426,DARK)
            box(.309*i,0,0,.078,.26,.063,WOOD)
        box(0,0,.32,.66,.059,.056,OAK)
        for i in range(5):
            xx=(i-2)*.112
            beam((xx,-.066,.02),(xx,.115,.639),.024,WOOD)
            ring(xx,.113,.614,.053,.152,"bfcbd1",5,.001)
        for i in [-1,1]:
            ball(.247*i,.109,.243,.132,IRON,10)
            ball(.247*i,.163,.243,.095,flag)
def target(x,y):
    with local(x,y,.102):
        for i in [-1,1]:beam((.16*i,0,0),(0,0,.5),.044,WOOD)
        beam((0,-.178,0),(0,0,.49),.048,WOOD)
        for k,(r,c) in enumerate([(.235,WOOD),(.213,STRAW),(.152,"ac301a"),(.117,"f4ddab"),(.048,"c62715")]):
            for j in range(16):
                def p(a):return (cos(a*pi/8)*r,.034+.008*k,.40+sin(a*pi/8)*r)
                poly([(0,.034+.008*k,.4),p(j),p(j+1)],c)
        beam((0,.085,.405),(.084,.422,.49),.014,DARK)
def horse(x,y):
    with local(x,y,.094):
        for u in [-1,1]:
            for k in [-1,1]:
                beam((.081*u,.177*k,.013),(.071*u,.143*k,.31),.057,DARK)
        for i in range(5):
            ball(0,(i-2)*.08,.34,.138,"91492a",8,.133)
        beam((0,.165,.33),(0,.255,.55),.165,"824025")
        ball(0,.282,.539,.114,"ab5734",8)
        ball(0,.39,.492,.081,DARK,8)
        for u in [-1,1]:
            ring(.066*u,.245,.606,.034,.117,WOOD,4,.007)
        beam((0,-.255,.366),(0,-.353,.14),.071,DARK)
        beam((0,.151,.442),(0,.21,.63),.085,BLACK)
        box(0,0,.423,.298,.248,.044,flag)
def mine(kind):
    c="ffc137" if kind=="gold" else "c5e3f3"
    for i in range(44):
        x=rng.uniform(-.737,.721); y=rng.uniform(-.778,.098)
        r=rng.uniform(.136,.31)
        z=.15+(.8-abs(x))*.48
        ball(x,y,.169,r,vary("6f6865",.42),5,z)
        if i%3==0: ball(x,y,z+.16,r*.534,vary(c),5)
    stone(-.124,.05,.1,1.127,.48,.628,wall)
    box(-.12,.303,.094,.538,.06,.55,BLACK)
    if culture=="islam": arch(-.12,.347,.099,.538,.631)
    else:
        for v in [-1,1]:
            box(-.124+v*.297,.386,.093,.086,.098,.615,wood)
            beam((-.124+v*.292,.42,.413),(-.124+v*.078,.42,.672),.061,OAK)
        box(-.124,.402,.653,.823,.106,.093,OAK)
    if culture=="east":roofed(-.124,.21,.753,1.412,.722,.314)
    else:
        board(-.124,.095,.729,1.19,.646,WOOD)
        for k in range(4 if kind=="gold" else 7):
            box(-.663+k*(1.08/(3 if kind=="gold" else 6)),.124,.754,.035,.68,.03,OAK)
        if culture=="islam":dome(-.37,-.021,.79,.238)
    for i in range(5):
        box(-.124,.432+i*.122,.111,.492,.049,.035,WOOD)
    for i in [-1,1]:
        box(-.124+i*.168,.635,.147,.026,.61,.024,IRON)
    with local(.554,.367,.105,ang=.47):cart(0,0,0,c)
    for i in range(7):
        ball(-.69+rng.uniform(-.153,.153),.537+rng.uniform(-.117,.173),.186,.113,vary(c),6)
def forge():
    hall(-.058,-.388,.103,1.445,.751,.69,"shop",slate)
    stone(-.458,.274,.108,.741,.597,.712)
    stone(-.493,.195,.817,.421,.414,.988)
    cap(-.493,.195,1.78,.519,.501,IRON,.096)
    box(-.493,.195,1.873,.325,.313,.01,BLACK)
    box(-.458,.582,.229,.506,.021,.334,BLACK)
    for i in range(7):
        x=-.458+(i-3)*.061
        ring(x,.613,.221,.074,rng.uniform(.14,.323),FIRE,5,.007)
        ring(x,.671,.217,.056,rng.uniform(.084,.199),LIGHT,5,.006)
    ring(.321,.557,.092,.168,.231,WOOD)
    box(.321,.557,.323,.308,.151,.15,IRON,.761)
    box(.321,.557,.472,.456,.173,.049,"8e9ea6")
    barrel(.736,.186,.112)
    for i in range(4):
        box(.482,.228,.109+i*.054,.413,.117,.051,IRON)
def workshop():
    hall(-.283,-.803,.103,2.023,1.025,.715,"shop")
    with local(.118,.49,.109,ang=.238):
        for u in [-1,1]:
            box(.429*u,0,.112,.135,1.46,.117,WOOD)
            beam((.429*u,-.626,.218),(.429*u,0,1.019),.121,OAK)
            beam((.429*u,.626,.218),(.429*u,0,1.019),.121,OAK)
            box(0,.481*u,.146,1.133,.105,.105,DARK)
            for k in [-1,1]:
                ball(.534*u,.477*k,.191,.163,IRON,8)
        beam((-.636,0,.933),(.636,0,.933),.128,WOOD)
        beam((0,-.45,.44),(0,.833,1.817),.122,WOOD)
        box(0,-.42,.312,.388,.26,.258,IRON)
        for k in [-1,1]: beam((k*.383,.065,.682),(0,.833,1.817),.019,DARK)
        box(0,.857,1.778,.385,.303,.146,OAK)
    for i in range(5):
        box(1.123+.092*(i%2),-.44,.107+(i//2)*.106,.095,1.586,.1,vary(OAK))
def farm():
    box(0,0,.002,3.95,3.95,.076,"774a2d")
    for i in range(13):
        x=(i-6)*.289
        n=13 if i<5 else 20
        green=["87a344","b2b23c","d4a52e","c9912a"][min(i//4,3)]
        box(x,1.84-.09*n,.078,.202,n*.18,.052,"533423")
        for j in range(n):
            y=1.741-j*.18
            for u in [-1,1]:
                h=rng.uniform(.113,.235)+.057*(i%2)
                ring(x+.051*u,y,.13,.076,h,vary(green,.37),5,.046)
                if i>6: ring(x+.051*u,y,.13+h,.041,.062,vary("ecbf55"),5,0)
    hall(-1.104,-1.374,.09,1.21,.75,.554,"shed")
    fence(.34,-1.958,2.73,7)
    for i in range(3):barrel(-1.568+.23*i,-.791,.085)
    fence(.04,1.899,3.721,9)
def dock():
    plinth_h=.096
    for side in [-1,1]:
        for i in range(6):
            ring(side*1.409,-.82+i*.327,0,.049,.31,WOOD,8)
            ring(side*1.409,-.82+i*.327,.23,.057,.041,trim,8)
    board(0,-.391,.103,2.83,1.128,OAK,.162)
    for i in [-1,1]:
        board(i*1.055,.533,.103,.742,.896,OAK,.125)
    hall(-.461,-.394,.126,1.413,.806,.694,"shed",slate)
    barrel(.74,-.16,.126)
    barrel(.962,-.21,.126)
    barrel(.846,-.386,.126)
    for i in [-1,1]:
        beam((i*.529,.353,.082),(i*.338,.926,.082),.074,DARK)
        beam((i*.529,.353,.082),(i*.376,.214,.082),.074,DARK)
        box(i*1.039,.726,.119,.18,.161,.23,WOOD)
    box(0,.55,.055,.767,.656,.05,WOOD)
    for j in range(3):box(0,.3+j*.22,.117,.76,.06,.058,OAK)
    pole(.54,-.687,.132,1.145)
def civic(kind,w,d):
    if kind=="dock":
        dock()
        return
    if kind=="farm":
        farm()
        return
    if kind=="wall":
        stone(0,0,.002,1.006,.434,1.062)
        cap(0,0,.128,1.006,.515)
        if culture=="east":roofed(0,0,1.065,1.025,.611,.225)
        else:
            cap(0,0,1.054,1.006,.503)
            board(0,0,1.108,.999,.296,OAK)
            for i in [-1,1]:
                box(0,i*.206,1.112,1.007,.099,.098,wall)
                for j in range(4):
                    box((j-1.5)*.25,i*.206,1.203,.145,.123,.154,ivory,.2 if culture=="islam" else 1)
        return
    if kind=="gate":gatehouse(1,.568,1.408);return
    if kind=="corner":
        stone(0,0,.002,.978,.978,1.252)
        if culture=="east":roofed(0,0,1.24,1.087,1.084,.338)
        else:battlements(0,0,1.241,.977,.977)
        return
    plinth(w,d,wall if kind not in ("gold","silver","range","stable","siege") else "b6996a")
    if kind=="tower":
        arrow_tower()
    if kind=="house":
        hall(0,0,.106,.846,.754,.667)
        if culture=="europe":
            stone(-.274,.117,.826,.165,.183,.417)
            cap(-.274,.117,1.243,.207,.218)
        elif culture=="east":
            for u in [-1,1]: ball(.282*u,.422,.576,.067,flag)
        else:barrel(.33,.366,.109,.082)
    if kind=="barracks":
        hall(-.088,-.265,.11,2.384,1.053,.877,"hall")
        rack(-.761,.644)
        pole(.977,.432,.109,1.53)
        for u in [-1,1]:barrel(.713,.652+.112*u,.109)
        for j in range(3):box(-.041,.427+j*.146,.113,.522,.137,.14-j*.039,wall)
    if kind=="stable":
        for i in range(5):
            box((i-2)*.615,-.715,.111,.109,.109,.832,wood)
            box((i-2)*.615,.106,.111,.094,.094,.832,wood)
            box((i-2)*.615,-.29,.112,.051,.864,.312,WOOD)
        box(0,-.702,.117,2.57,.091,.772,WOOD)
        roofed(0,-.302,.896,2.736,1.147,.525,slate,"shed")
        horse(.46,.428)
        horse(-.31,.082)
        fence(-1.039,.744,.696,3)
        box(-.969,.408,.117,.658,.334,.205,WOOD)
        box(-.969,.408,.323,.585,.286,.059,STRAW)
        barrel(1.17,.687,.113)
    if kind=="range":
        with local(-1.005,.02,.11,pi/2):
            for u in [-1,1]:
                for v in [-1,1]:box(.667*u,.313*v,0,.069,.066,.532,wood)
            roofed(0,0,.507,1.641,.876,.339,slate,"shed")
        fence(.343,-.767,1.953,6)
        for x in [-.269,.409,1.083]:target(x,-.381)
        rack(.193,.704)
        barrel(-.817,.677,.113)
    if kind in ("gold","silver"):mine(kind)
    if kind=="market":
        for x in [-.746,.746]:
            for y in [-.865,.865]:
                awning(x,y,.107,1.307,.87,flag if x*y>0 else "ca712c")
        for i in range(4):barrel(-1.205+i*.227,.063,.106)
        pole(1.248,0,.106,1.464)
    if kind=="store":
        box(0,-.095,.103,1.755,1.483,.192,wood)
        hall(0,-.102,.282,1.649,1.37,.834,"warehouse",slate)
        for k in range(2):barrel(.553+k*.225,.759,.111)
        for u in [-1,1]:
            box(u*.171,.618,.29,.33,.041,.65,WOOD)
            beam((u*.31,.648,.31),(u*.024,.648,.916),.036,OAK)
        for j in range(3): box(0,.693+.101*j,.111,.694,.116,.194-.057*j,wall)
    if kind=="smith":forge()
    if kind=="siege":workshop()

def obelisk(x,y,h,r):
    with local(x,y,.092):
        ring(0,0,0,r*1.21,.192,slate,8,r)
        ring(0,0,.16,r,h*.65,wall,8,r*.81)
        for j in [.27,.57]:
            ring(0,0,h*j,r*1.062,.095,slate,8)
            ring(0,0,h*j+.094,r*.986,.036,FIRE,8)
        ring(0,0,h*.65,r*.998,h*.35,slate,6,.016)
        for i in range(5):
            with local(ang=2*pi*i/5):
                box(0,r*.917,h*.28,.049,.031,.344,FIRE)
                beam((0,r*.73,h*.64),(0,r*1.59,h*.91),r*.134,ivory)
def crack(w,z,h):
    for j in range(6):
        def p(i):return w+sin(3.7*i)*.05,0,z+i*h/6
        beam(p(j),p(j+1),.029,FIRE)
def nether(kind):
    if kind=="gate":
        plinth(2,2,slate)
        for i in [-1,1]:
            stone(i*.704,0,.082,.514,.758,1.704)
            obelisk(i*.766,.363,2.56,.249)
        stone(0,0,1.459,1.625,.729,.457)
        box(0,.066,.106,.956,.112,1.412,BLACK)
        for i in range(9):
            box(.095*(i-4),.156,.126,.076,.102,1.37,vary(wall))
        with local(0,.221,0):
            for u in [-1,1]:crack(u*.167,.161,1.316)
        for u in [-1,1]:
            beam((u*.474,.399,1.162),(0,.405,1.717),.142,DARK)
            beam((u*.487,.475,1.207),(0,.488,1.775),.06,FIRE)
        ring(0,0,1.872,.393,.694,slate,5,.012)
        ball(0,.515,1.861,.127,LIGHT)
        return
    plinth(5,5,slate)
    for i in range(4):
        with local(ang=i*pi/2):
            stone(0,2.16,.101,4.24,.37,.661,wall)
            for j in range(9):box((j-4)*.417,2.16,.726,.244,.325,.39,vary(slate),.281)
            box(0,2.361,.332,4.26,.026,.048,FIRE)
            obelisk(2.082,2.08,2.067,.401)
            obelisk(1.322,1.33,3.216,.405)
            stone(0,1.091,.132,2.366,.568,2.554)
            cap(0,1.091,1.387,2.409,.722,slate,.139)
            with local(0,1.389):
                for k in range(-2,3):crack(.381*k,.373,1.984)
            for k in range(-2,3):
                box(.414*k,1.1,2.574,.372,.614,rng.uniform(.47,1.448),vary(wall),.73)
                ring(.414*k,1.129,2.81,.152,rng.uniform(.557,1.88),slate,6,0)
            for k in [-1,1]:
                box(.634*k,1.432,.066,.254,.309,2.551,slate,.58)
                beam((0,.286,2.45),(.647*k,.655,4.234),.17,trim)
    box(0,0,1.745,1.98,1.98,.413,FIRE)
    ring(0,0,2.144,.761,.52,LIGHT,11,.448)
    for i in range(18):
        ring(rng.uniform(-.455,.455),rng.uniform(-.525,.525),2.54,.183,rng.uniform(.4,1.812),FIRE if i%2 else LIGHT,6,0)
def road(kind):
    # Modular neutral paving. Two lanes meet at each cell boundary.
    exits={"straight":[(-1,0),(1,0)],"corner":[(1,0),(0,1)],"cross":[(-1,0),(1,0),(0,-1),(0,1)]}[kind]
    for i in range(-4,5):
        for j in range(-4,5):
            if (abs(i)<=2 and abs(j)<=2) or any((i*x+j*y>2 and abs(i*y-j*x)<=2) for x,y in exits):
                box(i/9,j/9,0,.11,.11,.025,vary(wall,.382),.954)

