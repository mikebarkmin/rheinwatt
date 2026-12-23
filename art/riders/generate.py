"""Writes the part files of both riders:  python3 art/riders/generate.py [FOLDER]   (needs numpy)"""
import math,os,sys
import numpy as np
OUT=sys.argv[1] if len(sys.argv)>1 else os.path.dirname(os.path.abspath(__file__))
V=lambda *a:np.array(a,float)
def P(f,y,x=0.):return V(x,-f,y)             # forward, up, left -> CAD axes, mm
def n(v):return v/np.linalg.norm(v)
def ik(a,b,l1,l2,pole):
    d=b-a;L=min(np.linalg.norm(d),l1+l2-1);u=n(d);k=(l1*l1-l2*l2+L*L)/(2*L)
    return a+u*k+n(pole-u*pole.dot(u))*math.sqrt(max(l1*l1-k*k,0))
def fmt(v):
    if isinstance(v,(list,tuple,np.ndarray)):return '['+', '.join(fmt(x) for x in v)+']'
    return ('%.1f'%v).rstrip('0').rstrip('.') if isinstance(v,(float,np.floating)) else str(v)
def limb(pts,d,**k):return 'limb(%s, d: %s%s)'%(fmt(pts),fmt(d),opts(k))
def ball(at,d,**k):return 'ball(%s, d: %s%s)'%(fmt(at),fmt(d),opts(k))
def opts(k):return ''.join(', %s: %s'%(a,('true' if b is True else fmt(b))) for a,b in k.items())
def group(items,**k):return 'group([\n      '+',\n      '.join(items)+'\n    ]%s)'%opts(k)
def cut(items,**k):return 'cut([\n      '+',\n      '.join(items)+'\n    ]%s)'%opts(k)
def keep(items,**k):return 'keep([\n      '+',\n      '.join(items)+'\n    ]%s)'%opts(k)
def rais(items,**k):return 'raise(%s%s)'%(items,opts(k))
parts=[]
def disc(at,d,t,w=400,**k):
    d=n(d);al=-math.degrees(math.asin(d[1]));be=math.degrees(math.atan2(d[0],d[2]))
    return 'slab(rect(%d, %d), %s, on: xy, turn: [%.1f deg, %.1f deg, 0], at: %s%s)'%(w,w,fmt(float(t)),al,be,fmt(at),opts(k))
def ringband(A,t0,t1,r,grow=0,w=170,**k):   # a flat-ended band round a limb whose diameters are r(t)
    d=A(1)-A(0);m=(t0+t1)/2
    return group([limb([A(t0-30),A(m),A(t1+30)],[r(t0-30)+grow,r(m)+grow,r(t1+30)+grow]),'keep('+disc(A(m),d,t1-t0,w)+', blend: 0.4)'],blend=0.4,**k)
MAT={'cloth':'"Polyester" (density: 0.0002 g/mm3)','skin':'"Silicone" (density: 0.0011 g/mm3)','hard':'"ABS"','hair':'"Nylon fiber" (density: 0.0005 g/mm3)'}
PRE='';TT=''
def part(name,title,color,mat,why,items,blend,detail,lets=()):
    name=PRE+name;title=TT+title
    made={'cloth':'made by sew','skin':'made by cast','hard':'made by injection_mold','hair':'made by "wig making"'}[mat]
    t='partdown 2\npart "%s" {\n  material %s\n  color "%s"\n  %s\n  or made by print, material "PLA"\n'%(title,MAT[mat],color,made)
    for a,b in lets:t+='  let %s = formula(is: %s)\n'%(a,b)
    t+='  // %s\n  shape = sculpt([\n    %s\n  ], blend: %s, detail: %s)\n'%(why,',\n    '.join(items),fmt(blend),fmt(detail))
    t+='  // Where the assembly holds it.\n  frame seat = place(origin: [0, 0, 0], z: [0, 0, 1], x: [1, 0, 0])\n}\n'
    open(f'{OUT}/{name}.part.txt','w').write(t);parts.append(name)

SKIN='#f7c39f';RED='#ff3b4e';BLUE='#2f6bff';WHITE='#ffffff';BLACK='#565d74';NAVY='#3a477f';HAIR='#6a4fa8'
# --- the rider's joints, on the road bike, both feet forward (same numbers as RiderKit)
SH=P(170,1385,150);GRIP=P(598,930,200);WR=GRIP+P(-98,34,10)
EL=ik(SH,WR,310,270,P(-350,-600,750))
HIP=P(-165,1000,85)
a=math.pi/2;tilt=.22+.16*math.sin(a+2.2)
c=np.array([math.sin(a),math.cos(a)])*170+np.array([0,280]);fw=np.array([math.cos(tilt),-math.sin(tilt)]);up=np.array([math.sin(tilt),math.cos(tilt)])
heel=c+up*22-fw*75;an=heel+up*78-fw*46
AN=P(an[0],an[1],118);HEEL=P(heel[0],heel[1],122)
KN=ik(HIP,AN,450,440,P(1,.25))
def along(A,B,front):
    y=n(B-A);f=n(front-y*front.dot(y));x=V(1,0,0);x=n(x-y*x.dot(y)-f*x.dot(f))
    return lambda t,fr=0,o=0:A+y*t+f*fr+x*o
ua=along(SH,EL,P(0,1));fa=along(EL,WR,P(0,1));th=along(HIP,KN,P(1,.4));sh=along(KN,AN,P(1,.4))
if __name__=='__main__' and len(sys.argv)>2:print({k:v.round(1).tolist() for k,v in dict(SH=SH,EL=EL,WR=WR,HIP=HIP,KN=KN,AN=AN,HEEL=HEEL).items()})

M=lambda w,m:m if man else w
def joints():
    global SH,EL,ua,fa
    SH=P(170,1385,M(150,166));EL=ik(SH,WR,310,270,P(-350,-600,750));ua=along(SH,EL,P(0,1));fa=along(EL,WR,P(0,1))
for man in(0,1):
    PRE=M('','man_');TT=M('','Man: ');SKN=M(SKIN,'#eab38c');joints()
    # --- jersey: one shape, cut into coloured panels
    HU=n(P(335,415))      # up the back
    jersey=group([
      limb([P(-212,985),P(-160,1062),P(-78,1172),P(40,1285),P(125,1360)],M([[316,206,206],[294,203,203],[252,186,186],[292,222,222],[300,204,204]],[[308,206,206],[294,206,206],[282,206,206],[326,236,236],[342,222,222]])),
      limb([P(100,1352),P(172,1400),P(222,1446)],M([[290,172,172],[190,140,140],[118,112,112]],[[326,190,190],[214,156,156],[132,126,126]]),blend=40),
      M(limb([P(118,1270,58),P(150,1322,60)],[[122,92,92],[120,92,92]],pair=True,blend=46),limb([P(122,1272,70),P(158,1326,74)],[[140,84,84],[140,84,84]],pair=True,blend=50)),
      limb([P(160,1384,78),SH+P(-2,0,-6),ua(45),ua(120),ua(230)],M([[128,130,130],[124,126,126],110,102,98],[[146,146,146],[144,144,144],130,118,112]),pair=True,blend=30),
      # over the tops of the thighs, so that the hem lies outside the shorts
      limb([P(-152,1020,78),P(-110,1100,64)],M([[170,174,174],[120,150,150]],[[168,176,176],[126,150,150]]),pair=True,blend=40),
    ],blend=34)
    J=[('jersey',jersey)]
    hem=cut([disc(ua(204+100),ua(1)-ua(0),200,220,pair=True)],blend=0.5)
    SL='slab(rect(700, 700), 400, on: yz, at: [%d, 0, 1455], pair: true)'%M(362,382)
    ang=math.degrees(math.atan2(335,415))       # lean of the back from upright
    spine=lambda s:V(0,-80,1172)+HU*s
    def band(lo,hi,vee=34):
        w=420
        return 'slab(polygon([[%d, %d], [0, %d], [%d, %d], [%d, %d], [0, %d], [%d, %d]]), 700, on: xz, turn: [%.1f deg, 0, 0], at: %s)'%(-w,lo,lo-vee,w,lo,w,hi,hi-vee,-w,hi,ang,fmt(V(0,-80,1172)))
    R3='cloth'
    part('jersey_white','Jersey body','#ffffff',R3,'The middle of the jersey, between the hem and the chest stripe.',['jersey()',keep([band(-198,96)],blend=0.5),cut([SL],blend=0.5)],0.5,2.6,J)
    part('jersey_stripe','Jersey chest stripe',RED,R3,'A red V round the chest.',['jersey()',keep([band(96,126)],blend=0.5),cut([SL],blend=0.5)],0.5,2.2,J)
    part('jersey_blue','Jersey shoulders and sleeves',BLUE,R3,'Blue yoke with set-in sleeves, open at the cuffs.',['jersey()',keep([band(126,700),SL],blend=0.5),hem],0.5,2.2,J)
    part('jersey_hem','Jersey hem',BLUE,R3,'Elastic hem over the shorts.',['jersey()',rais(ball(P(-190,1010),[600,500,500]),by=1.5,blend=5),keep([band(-226,-198)],blend=0.5)],0.5,2.4,J)
    def ring(A,t0,t1,r0,r1,**k):    # a short closed band round a limb
        m=(t0+t1)/2;h=(t1-t0)
        return limb([A(t0+h*.3),A(t1-h*.3)],[r0,r1],**k)
    part('sleeve_bands','Sleeve bands',WHITE,R3,'Snug white grippers at the ends of the sleeves.',['jersey()',rais(ball(V(0,0,1000),[3000,3000,3000]),by=2,blend=3),keep([disc(ua(203),ua(1)-ua(0),18,170,pair=True)],blend=0.5)],0.5,1.2,J)
    part('jersey_seams','Zip and back pockets','#1c2f7a',R3,'Zip down the front, and the seams of three pockets on the lower back.',
      ['jersey()',rais(ball(P(0,1200),[900,900,900]),by=0.9,blend=5),
       keep([limb([P(330,1420),P(300,1330),P(230,1210),P(120,1080)],4.5,toward=P(-1,.0)),
         limb([P(-300,1285,-92),P(-312,1285,0),P(-300,1285,92)],4.2,toward=P(1,-.8)),
         *[limb([P(-305,1285,x),P(-366,1208,x)],3.6,toward=P(1,-.8)) for x in(-92,-31,31,92)]],on_surface=0,blend=0.5)],0.5,1.5,J)
    part('collar','Collar','#1c2f7a',R3,'Low stand-up collar.',[limb([P(212,1440),P(242,1478)],M([[128,118,112],[112,106,100]],[[144,134,128],[130,124,118]])),cut([limb([P(262,1528),P(300,1600)],[M([112,108,100],[126,122,114]),180])],blend=2)],2,1.6)
    part('neck','Neck',SKN,'skin','Neck, from the collar up into the head.',[limb([P(215,1440),P(262,1505),P(289,1572)],M([[104,100,100],[86,90,86],[92,112,96]],[[116,112,112],[101,104,101],[108,124,106]])),
       limb([P(250,1470,18),P(285,1560,44)],[16,18],pair=True,blend=16)],12,1.6)

    # --- legs, in one pose; the game bends them at hips and knees
    # the pelvis carries on the line of the back, just inside the jersey, and sits flat on the saddle
    PW=M([[276,188,188],[290,195,195],[288,190,186]],[[270,190,190],[282,195,195],[278,190,186]])
    shorts=[limb([P(-140,1088),P(-196,1031),P(-190,1036)],PW),
      limb([th(20,18,-5),th(90,6,3),th(180,-4,0),th(300,-3,0)],M([[146,146,146],[160,166,166],[152,158,158],[133,138,138]],[[148,148,148],[164,172,172],[160,168,168],[142,146,146]]),pair=True,blend=50),
      # room for the nose of the saddle between the thighs
      cut([limb([P(60,936),P(-70,940),P(-135,930)],[[62,60,64],[64,60,64],[50,50,40]])],blend=16),
      cut([disc(th(300+100),th(1)-th(0),200,190,pair=True)],blend=1)]
    SL2=[('shorts',group(shorts,blend=30))]
    part('shorts','Shorts',NAVY,R3,'Padded bib shorts, smooth from the back over the hips to the thighs and flat on the saddle.',['shorts()'],1,2.2,SL2)
    part('shorts_bands','Leg grippers',RED,R3,'Red elastic at the ends of the shorts.',['shorts()',rais(ball(V(0,0,1000),[3000,3000,3000]),by=1.8,blend=3),keep([disc(th(293),th(1)-th(0),20,190,pair=True)],blend=0.5)],0.5,1.3,SL2)
    leg=[limb([th(230,-4),th(330,2),th(400,3),KN],M([122,116,104,97],[131,125,112,103])),
         ball(KN+(th(0,1)-HIP)*16+(sh(0,1)-KN)*10,[78,70,74],blend=20),
         limb([sh(14,0),sh(70,-4),sh(140,-12),sh(230,-8),sh(330,0),sh(425,0)],M([94,94,102,86,66,61],[99,99,111,89,66,61])),
         limb([sh(70,-28,20),sh(140,-36,20),sh(225,-24,12)],[44,64,34],blend=26),
         limb([sh(70,-28,-20),sh(135,-34,-20),sh(205,-24,-12)],[40,50,28],blend=26),
         limb([sh(60,30),sh(200,24),sh(320,16)],[34,26,20],blend=26)]
    LG=[('leg',group([group(leg,blend=16)],pair=True))]
    over=lambda by:rais(ball(V(0,0,1000),[3000,3000,3000]),by=by,blend=3)
    part('legs','Legs',SKN,'skin','Bare knees and calves. They end just inside the shorts and the socks.',['leg()',cut([disc(th(268-60),th(1)-th(0),120,200,pair=True),disc(sh(282+110),sh(1)-sh(0),220,150,pair=True)],blend=0.5)],0.5,1.6,LG)
    part('socks','Socks',WHITE,R3,'Tall white socks, a layer over the calf.',['leg()',over(3),limb([sh(400,0),sh(425,0),AN],[66,68,70],pair=True,blend=6),keep([disc(sh(262+130),sh(1)-sh(0),260,150,pair=True)],blend=0.8)],1,1.4,LG)
    for t0,t1,c,nm,ti in[(270,281,RED,'sock_red','Red sock hoop'),(288,299,BLUE,'sock_blue','Blue sock hoop')]:
        part(nm,ti,c,R3,'A knitted hoop round each sock.',['leg()',over(3.9),keep([disc(sh((t0+t1)/2),sh(1)-sh(0),t1-t0,150,pair=True)],blend=0.4)],0.4,1.0,LG)

    # --- arms
    arm=[limb([ua(130),ua(215),ua(285),EL],M([84,78,74,72],[99,92,84,82])),
         limb([ua(150,14),ua(210,16),ua(265,8)],M([46,48,36],[60,64,46]),blend=24),
         limb([EL,fa(45,2),fa(100,2),fa(175,0),fa(235,0),WR],M([73,78,75,62,54,[57,48,46]],[83,91,87,70,59,[59,50,48]])),
         limb([fa(20,10,18),fa(80,12,16),fa(150,6,8)],M([38,44,30],[46,54,34]),blend=26),
         ball(EL+n(EL-(SH+WR)/2)*17,[40,40,40],blend=26)]
    AR=[('arm',group([group(arm,blend=16)],pair=True))]
    part('arms','Arms',SKN,'skin','Bare forearms. They end just inside the sleeves and the glove cuffs.',['arm()',cut([disc(fa(259+40),fa(1)-fa(0),80,140,pair=True),disc(ua(168-60),ua(1)-ua(0),120,160,pair=True)],blend=0.5)],0.5,1.5,AR)
    # watch on the left wrist: the strap is the forearm's own shape, 2.2 mm thicker
    wa=fa(206);wd=n(WR-EL);wu=n(P(0,1)-wd*wd[2]);wr=M(28.5,31.5)
    al=-math.degrees(math.asin(wu[1]));be=math.degrees(math.atan2(wu[0],wu[2]))
    rnd=lambda d,r0,r1,e:'slab(ellipse(%s, %s), %s, on: xy, round: %s, turn: [%.1f deg, %.1f deg, 0], at: %s)'%(d,d,fmt(float(r1-r0)),e,al,be,fmt(wa+wu*(r0+r1)/2))
    part('watch_strap','Watch strap',BLACK,'hard','Sports watch strap, close round the wrist.',['arm()',over(2.2),keep([disc(wa,wd,19,130)],blend=0.8)],0.8,0.8,AR)
    part('watch_case','Watch case','#6d748c','hard','Round watch case, let into the strap.',[rnd(37,wr-9,wr+6,1.5)],1,0.8)
    part('watch_face','Watch face','#8fe3c0','hard','Lit watch face.',[rnd(29,wr+2,wr+7,0.4)],0.5,0.8)

PRE='';TT='';man=0;joints()

# --- left hand on the brake hood; origin on the hood. h(outwards, forwards, up)
h=lambda o,f,y:V(o,-f,y)
W=h(10,-98,34)
FING=[ # mcp, pip, dip, tip, widths
 ([h(17,6,28),h(25,46,23),h(25,69,7),h(20,77,-13)],[23,19,17,14]),
 ([h(36,8,25),h(41,49,14),h(38,67,-6),h(29,68,-26)],[24,19.5,17.5,14.5]),
 ([h(53,1,14),h(56,40,0),h(49,54,-20),h(36,52,-36)],[23,18.5,16.5,14]),
 ([h(65,-12,1),h(66,20,-11),h(58,32,-25),h(46,32,-37)],[20.5,16.5,14.5,12.5])]
TH=[h(-6,-70,20),h(-21,-34,18),h(-29,0,9),h(-26,28,-3)]
def fsk(i,grow=0,upto=3):
    p,d=FING[i]
    return limb(p,[x+grow for x in d],blend=3)
bare=lambda p,k:'cut(['+disc(p[0]*(1-k)+p[1]*k-n(p[1]-p[0])*30,p[1]-p[0],60,60)+'], blend: 0.4)'
skinhand=[group([fsk(i),ball(FING[i][0][1]+h(0,-1,3.5),[FING[i][1][1]*.86]*3,blend=8),bare(FING[i][0],.40)],blend=3) for i in range(4)]+[
  group([limb([TH[1],TH[2],TH[3]],[24,20,15.5]),limb([TH[2]+h(0,-4,3),TH[2]+h(1,8,1)],[18,17],blend=8),bare(TH[1:],.38)],blend=3)]
part('hand_skin','Fingertips',SKIN,'skin','Two fingers over the lever, two round the hood, thumb on the inside. The glove covers the rest.',skinhand,0.8,0.7)
nail=lambda i:None
fw_=n(WR-EL);cu=lambda t:fa(t)-GRIP         # the forearm, seen from the hand
glove=[group([limb([cu(215),cu(262),W+h(2,16,-3)],[[66,57,55],[66,57,55],[62,48,46]]),'cut(['+disc(cu(244)-fw_*40,fw_,80,160)+'], blend: 1)'],blend=1),
  limb([W+h(0,0,0),h(10,-62,24),h(13,-40,21)],[[60,46,46],[70,60,44],[72,60,42]]),
  *[limb([h(4+i*13.5,-62,29-i*3.4-(i==3)*2),h(lambda:0 and 0 or 0,0,0) if False else (FING[i][0][0]*0.5+h(4+i*13.5,-62,29-i*3.4)*0.5+h(0,0,2)),FING[i][0][0]],[[27,30,27],[27,30,25],[27.5,28,25]],blend=13) for i in range(4)],
  ball(h(30,-52,14),[62,86,34],blend=16),
  limb([TH[0]+h(4,-6,0),TH[0]*.4+TH[1]*.6,TH[1],TH[1]*.45+TH[2]*.55],[36,32,28,24.5],blend=14),
  *[group([limb([FING[i][0][0]*1.2-FING[i][0][1]*.2,*FING[i][0]],[x+3.4 for x in [FING[i][1][0],*FING[i][1]]]),'cut('+disc(FING[i][0][0]*.42+FING[i][0][1]*.58+n(FING[i][0][1]-FING[i][0][0])*50,FING[i][0][1]-FING[i][0][0],100,90)+', blend: 0.6)'],blend=2) for i in range(4)],
  # knuckle dimples and the seams between the fingers
  *[ball(FING[i][0][0]+h(0,1,9),[16,17,10],blend=8) for i in range(4)],
]
G=[('glove',group(glove,blend=10))]
part('glove','Glove',RED,'cloth','Short-fingered glove, snug over the back of the hand.',['glove()'],2,0.9,G)
part('glove_hems','Finger hems','#c9213a','cloth','A stitched hem where each finger comes out.',
  [group([limb(FING[i][0],[x+5.2 for x in FING[i][1]]),'keep('+disc(FING[i][0][0]*.45+FING[i][0][1]*.55,FING[i][0][1]-FING[i][0][0],5,60)+', blend: 0.4)'],blend=0.4) for i in range(4)]+
  [group([limb([TH[1],TH[2]],[28.5,24.6]),'keep('+disc(TH[1]*.47+TH[2]*.53,TH[2]-TH[1],5,60)+', blend: 0.4)'],blend=0.4)],0.4,0.7)
surf=[P(-40,60)]
part('glove_pad','Glove back panel',WHITE,'cloth','Raised white panel over the back of the hand.',
  ['glove()',rais(ball(h(20,-30,20),[300,300,300]),by=1.6,blend=3),keep(['slab(polygon([[2, 70], [40, 64], [57, 34], [47, 10], [8, 12], [-3, 34]], corner: 7), 200, on: xy, round: 1)'],blend=0.6),keep([ball(h(20,-40,80),[200,200,130])],blend=0.6)],0.5,0.8,G)
part('glove_strap','Wrist strap',BLACK,'cloth','Elastic cuff, a layer over the end of the glove.',
  ['glove()',rais(ball(h(0,0,0),[600,600,600]),by=1.8,blend=3),keep([disc(cu(250.5),fw_,15,130)],blend=0.8)],0.8,0.8,G)
part('glove_logo','Glove badge',RED,'cloth','Small badge on the white panel.',
  ['glove()',rais(ball(h(20,-30,20),[300,300,300]),by=2.6,blend=3),keep(['slab(polygon([[16, 50], [33, 47], [38, 34], [20, 37]], corner: 1.5), 200, on: xy)'],blend=0.4),keep([ball(h(20,-40,80),[200,200,130])],blend=0.6)],0.5,0.7,G)

# --- shoe, origin at the heel over the sole. q(outwards, forwards, up)
q=lambda o,f,y:V(o,-f,y)
upper=[limb([q(0,-66,40),q(0,-30,42),q(0,20,34),q(2,78,22),q(1,126,14)],[[64,62,72],[70,74,80],[76,70,64],[87,68,44],[62,48,28]]),
  limb([q(0,-62,62),q(0,-50,74)],[[68,72,56],[78,84,44]],blend=18),
  cut([ball(q(0,-50,108),[64,68,70])],blend=5),
  cut([ball(q(0,20,-100),[200,500,200])],blend=3)]
U=[('upper',group(upper,blend=22))]
part('shoe','Shoe',WHITE,'hard','Road shoe: stiff heel cup, low collar, narrow toe.',['upper()'],2,1.1,U)
part('shoe_sole','Shoe sole',BLACK,'hard','Carbon sole with a heel pad.',[limb([q(0,-70,-1),q(0,-20,1),q(0,40,-3),q(2,86,-6),q(1,130,-3)],[[52,54,13],[56,60,12],[74,60,12],[86,66,12],[54,46,11]]),ball(q(0,-72,-6),[40,44,12],blend=4)],10,1.1)
part('shoe_straps','Shoe straps',RED,'hard','Two straps over the tongue.',
  ['upper()',rais(ball(q(0,20,30),[400,500,300]),by=2.0,blend=3),
   keep(['slab(polygon([[-60, -8], [60, -20], [60, -4], [-60, 8]], corner: 1), 300, on: xy)','slab(polygon([[-60, -50], [60, -62], [60, -46], [-60, -34]], corner: 1), 300, on: xy)'],blend=0.5),
   keep(['slab(rect(300, 400), 300, on: xy, at: [0, 0, 170])'],blend=0.5)],0.5,0.9,U)
part('shoe_dial','Shoe dial',BLACK,'hard','Closure dial and heel stripe.',[limb([q(0,2,66),q(0,2,72)],[[19,19,7],[17,17,7]])],1,0.9)

# --- head; origin between the ears
z=lambda x,f,y:V(x,-f,y)
def mesh(name,title,color,mat,why):      # made by heads.py
    name=PRE+name;made={'skin':'made by cast','cloth':'made by sew'}[mat]
    t='partdown 2\npart "%s" {\n  material %s\n  color "%s"\n  %s\n  or made by print, material "PLA"\n  // %s\n  shape = import("%s.stl")\n'%(TT+title,MAT[mat],color,made,why,name)
    t+='  // Where the assembly holds it.\n  frame seat = place(origin: [0, 0, 0], z: [0, 0, 1], x: [1, 0, 0])\n}\n'
    open(f'{OUT}/{name}.part.txt','w').write(t);parts.append(name)
for man in(0,1):
    M=lambda w,m:m if man else w
    PRE=M('','man_');TT=M('','Man: ')
    mesh('head','Head',M(SKIN,'#eab38c'),'skin','Head of a CC0 base mesh by mint.gg, fitted to the helmet and neck.')
    for nm,ti,c in[('eye_white','Whites of the eyes','#ffffff'),('eye_shade','Shade of the eyelids','#cfd3ee'),('eye_iris','Irises, dark ring',M('#1f3aa0','#0c5f8e')),
      ('eye_iris_mid','Irises',M('#2f66e0','#1590c8')),('eye_iris_light','Irises, lit part',M('#4aa3ff','#52d0ee')),('eye_iris_glow','Irises, bright spot',M('#a5dcff','#c2f6ff')),('eye_pupil','Pupils','#2a2f4a'),
      ('eye_glint','Eye highlights','#ffffff'),('lashes','Lashes','#3a2f55'),('eye_crease','Eyelid folds',M('#d98f78','#c47d5c')),('brows','Eyebrows',M('#4a3478','#5a3a26')),('blush','Blush',M('#f3ab93','#e2a07c')),
      ('mouth','Mouth','#a8505a'),('lip','Lower lip',M('#d98f78','#c47d5c'))]:mesh(nm,ti,c,'skin','A thin layer on the face.')
    mesh('helmet_straps','Helmet straps',BLACK,'cloth','Straps round the ears, down the jaw and under the chin.')
PRE='';TT=''

# --- hair
def lock(pts,w,flat=.45,**k):
    m=len(pts);d=[]
    for i in range(m):
        t=i/(m-1);s=w*(.95+.35*math.sin(t*2.6))*(1-t**1.25)+1.2
        d.append([s,s*flat+1,s*.8+.4])
    return limb(pts,d,**k)
hair=[group([ball(z(0,-14,24),[276,280,250]),cut(['slab(rect(600, 400), 600, on: xy, at: [0, -262, 0])'],blend=6),cut(['slab(rect(600, 600), 300, on: xy, at: [0, 0, -238])'],blend=30)],blend=6),
  # fringe
  lock([z(4,132,92),z(10,150,48),z(-3,151,-4)],44),
  lock([z(-34,128,92),z(-42,146,46),z(-20,150,20)],44),
  lock([z(-66,116,90),z(-84,128,40),z(-66,136,16)],46),
  lock([z(42,126,92),z(54,142,44),z(36,149,8)],44),
  lock([z(74,110,90),z(92,120,38),z(84,126,10)],46),
  lock([z(20,130,94),z(30,148,56),z(18,152,18)],30),
  lock([z(-14,130,94),z(-18,149,54),z(-10,152,22)],30)]
for s in(1,-1):
  hair+=[lock([z(s*108,82,84),z(s*126,86,20),z(s*124,82,-46),z(s*100,84,-118)],42,.8),
    lock([z(s*118,52,76),z(s*138,52,10),z(s*136,48,-50),z(s*122,52,-96)],34,.8)]
for i,(x,l) in enumerate([(0,-128),(38,-136),(-38,-136),(74,-122),(-74,-122),(104,-100),(-104,-100)]):
  b=-126+abs(x)*.42
  hair.append(lock([z(x,b,10),z(x*1.05,b-12,-50),z(x*.9,b+10,l)],48,.8))
part('hair','Hair',HAIR,'hair','Pointed fringe, long side locks and a tapered neckline.',hair,3,1.5)
mh=[group([ball(z(0,-14,24),[274,280,246]),cut(['slab(rect(600, 400), 600, on: xy, at: [0, -262, 0])'],blend=6),cut(['slab(rect(600, 600), 300, on: xy, at: [0, 0, -206])'],blend=20)],blend=6),
  lock([z(40,128,90),z(16,152,66),z(-14,152,46)],46),
  lock([z(76,108,90),z(62,140,62),z(32,150,38)],46),
  lock([z(6,132,92),z(-20,152,68),z(-46,144,44)],44),
  lock([z(-34,126,92),z(-62,138,62),z(-86,122,36)],44),
  lock([z(98,84,88),z(102,114,54),z(82,132,24)],44),
  lock([z(-70,106,90),z(-98,112,52),z(-112,90,18)],42)]
for s in(1,-1):
  mh+=[lock([z(s*112,52,80),z(s*129,44,24),z(s*123,38,-30)],34,.6)]
for x,l in[(0,-92),(36,-98),(-36,-98),(70,-88),(-70,-88),(98,-70),(-98,-70)]:
  b=-126+abs(x)*.42
  mh.append(lock([z(x,b,10),z(x*1.02,b-9,-40),z(x*.9,b+14,l)],42,.7))
PRE='man_';TT='Man: ';part('hair','Hair','#8a5230','hair','Short swept fringe, sideburns and a cropped neckline.',mh,3,1.5);PRE='';TT=''
# origin where the ponytail is tied
r=lambda x,b,y:V(x,b,y)
tail=[limb([r(0,-6,2),r(0,22,2),r(0,62,-28),r(0,98,-92),r(0,100,-170),r(0,122,-246)],[[42,42,42],[58,58,58],[86,72,78],[88,70,80],[60,50,60],[5,5,5]]),
  limb([r(18,40,-14),r(44,92,-88),r(38,96,-156),r(52,120,-206)],[40,46,34,4],blend=5),
  limb([r(-18,40,-14),r(-42,86,-90),r(-40,84,-164),r(-26,104,-228)],[40,46,34,4],blend=5),
  limb([r(0,60,-10),r(6,126,-90),r(-6,134,-160),r(14,156,-204)],[36,40,28,4],blend=5)]
part('ponytail','Ponytail',HAIR,'hair','Ponytail in four thick strands.',tail,5,1.5)
part('hair_tie','Hair tie',RED,'cloth','Red hair tie.',[limb([r(0,2,2),r(0,9,2)],[[54,18,54],[54,18,54]])],2,1.1)

# --- helmet; same origin as the head
def shell(g,cutlow=True):
    return [limb([z(0,28,66),z(0,-34,62)],[[300-g,300-g,232-g],[292-g,300-g,220-g]]),
      ball(z(0,-128,62),[214-g,150-g,150-g],blend=50),
      cut(['slab(path([-240, -90], line([240, -90]), line([240, 58]), spline([[150, 44], [60, 42], [-40, 60], [-140, 72], [-240, 74]])), 600, on: yz)'],blend=8)]
vents=[]
for x0,x1,x2,f0,f1,w in[(0,0,0,118,-10,24),(44,50,40,112,-6,24),(88,96,80,86,-20,23)]:
    vents.append((x0,x1,x2,f0,f1,w))
def vent(x0,x1,x2,f0,f1,w,**k):
    m=(f0+f1)/2;zz=lambda x,f:z(x,f,66+118*math.sqrt(max(.05,1-(x/152)**2-((f-5)/165)**2)))
    return limb([zz(x0,f0),zz(x1,m),zz(x2,f1)],[w*.7,w,w*.7],**k)
allv=[]
for v in vents:
    for s in((1,) if v[0]==0 else(1,-1)):
        allv.append(vent(s*v[0],s*v[1],s*v[2],*v[3:]))
for x,f0,f1,w in[(24,-52,-150,22),(72,-52,-138,22)]:
    for s in(1,-1):
        zz=lambda xx,f:z(xx,f,62+110*math.sqrt(max(.06,1-(xx/146)**2-((f+34)/172)**2)))
        allv.append(limb([zz(s*x,f0),zz(s*x*.92,(f0+f1)/2),zz(s*x*.7,f1)],[w*.7,w,w*.6]))
H=[('helmet',group(shell(0)+[cut(allv,on_surface=0,blend=7)],blend=40))]
part('helmet','Helmet shell',WHITE,'hard','Ribbed shell with long vents and a tapered tail.',['helmet()',keep(['slab(path([-400, -200], line([400, -200]), line([400, 400]), line([-400, 400])), 600, on: yz)'],blend=.5)],1,1.5,H) if False else None
RS='slab(polygon([[13, 400], [36, 400], [30, -400], [13, -400]]), 500, on: xy, at: [0, 0, 300])'
BS='slab(polygon([[-300, 118], [0, 84], [300, 118], [300, 400], [-300, 400]]), 600, on: xy)'
RED2=['slab(polygon([[-36, -400], [36, -400], [30, 60], [0, 40], [-30, 60]]), 600, on: xy)']
part('helmet','Helmet shell',WHITE,'hard','Ribbed shell with long vents.',['helmet()',cut(RED2+[BS],blend=.5)],1,1.5,H)
part('helmet_red','Helmet centre ribs',RED,'hard','Red ribs along the middle.',['helmet()',keep(RED2,blend=.5),cut([BS],blend=.5)],1,1.5,H)
part('helmet_blue','Helmet tail',BLUE,'hard','Blue tapered tail.',['helmet()',keep([BS],blend=.5)],1,1.5,H)
part('helmet_liner','Helmet liner','#565d74','hard','Dark foam, seen through the vents.',shell(15),40,2.0)
# --- assembly
HEADPOS=P(325,1655);TIE=(0,150,-14)
HS=1.0
asm='partdown 2\nassembly "Cycloride riders" {\n'
HEAD=('head','hair','helmet','helmet_red','helmet_blue','helmet_liner','helmet_straps','eye_white','eye_shade','eye_crease','lip','eye_iris','eye_iris_mid','eye_iris_glow','eye_iris_light','eye_pupil','eye_glint','lashes','brows','mouth','blush');TAIL=('ponytail','hair_tie')
SHARED=[p for p in parts if p.startswith(('hand_','glove','shoe','helmet')) and p!='helmet_straps']
t=tilt
f3=lambda v:'['+', '.join(('%.4f'%x).rstrip('0').rstrip('.') for x in v)+']'
frames='';uses='';jo=''
for who,off in(('',V(0,0,0)),('man_',V(-900,0,0))):
    pl={'body':([0,0,0],[0,0,1]),'head':(HEADPOS,[0,math.sin(.04),math.cos(.04)]),'tail':(HEADPOS+V(*TIE),[0,0,1]),
     'left_hand':(GRIP,[0,0,1]),'right_hand':(GRIP*V(-1,1,1),[0,0,1]),
     'left_shoe':(HEEL,[0,-math.sin(t),math.cos(t)]),'right_shoe':(HEEL*V(-1,1,1),[0,-math.sin(t),math.cos(t)])}
    for k,(o,zz) in pl.items():
        if who and k=='tail':continue
        frames+='  frame %s%s_place = place(origin: %s, z: %s, x: [%d, 0, 0])\n'%(who,k,fmt([float(x) for x in V(*o)+off]),f3(zz),-1 if k.startswith('right') else 1)
    for p in parts:
        man_p=p.startswith('man_')
        if who and not man_p and p not in SHARED:continue
        if not who and man_p:continue
        q0=p[4:] if man_p else p
        for side in(('left_','right_') if q0.startswith(('hand_','glove','shoe')) else('',)):
            i=who+side+q0
            uses+='  use %s = part("%s.part"%s)\n'%(i,p,', mirror: yz' if side=='right_' else '')
            g='head' if q0 in HEAD else 'tail' if q0 in TAIL else side+('shoe' if q0.startswith('shoe') else 'hand') if side else 'body'
            jo+='  joint %s_joint = fixed(%s%s_place, %s.seat, same_way: true)\n'%(i,who,g,i)
open(f'{OUT}/main.asm.txt','w').write(asm+uses+frames+jo+'}\n')
