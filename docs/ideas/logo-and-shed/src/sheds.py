from kit import *
LINES=[("Hoof pick",["hoof_pick_wood","loop_knife","hoof_knife","hoof_grinder"],["Hoof pick","Loop knife","Hoof knife","Hoof grinder"],[0,50,150,300],"Pares a broad swath"),
 ("Trimming",["nippers","hoof_rasp","electric_trimmer"],["Nippers","Hoof rasp","Electric trimmer"],[0,60,180],"Hold and glide around the wall"),
 ("Shoeing",["rounding_hammer","driving_hammer","power_nailer"],["Farrier's hammer","Driving hammer","Power nailer"],[0,70,160],"One hit per nail")]
HAVE=175; OWN=1
def purse(im,x,y,w=66):
    piece(im,'card',x,y,w,24); im.alpha_composite(art('icon_coin'),(x+7,y+5)); text(im,(x+25,y+4),'$%d'%HAVE,'s14')
def pips(im,x,y,n,on):
    for i in range(n): im.alpha_composite(art('icon_pip_on' if i<on else 'icon_pip_off'),(x+i*10,y))
def plate(im,x,y,w,h,t,c='teal',k='s14',col=(255,251,239)):
    piece(im,'plate_'+c,x,y,w,h); b=font(k).getbbox('Hp0'); text(im,(x+w//2,y+(h-1-(b[3]-b[1]))//2-b[1]+1),t,k,col,'m')
def tag(im,x,y,w,h,ok):
    d=ImageDraw.Draw(im); d.rectangle((x,y,x+w-1,y+h-1),fill=INK); d.rectangle((x+1,y+1,x+w-2,y+h-2),fill=PAPER[2] if ok else PAPER[1]); d.line((x+1,y+1,x+w-2,y+1),fill=PAPER[4])
def nail(im,x,y):
    d=ImageDraw.Draw(im); d.rectangle((x-2,y-2,x+2,y+2),fill=INK); d.rectangle((x-1,y-1,x+1,y+1),fill=STEEL[2]); d.point((x-1,y-1),fill=STEEL[4])
def barnbg():
    im=Image.open(O+'shots/gal_barn.png').convert('RGBA').resize((640,360),0); dim(im,.55); return im

def lab(im,cx,y,t,tick=False):
    w=tw(t,'p7')+12+(13 if tick else 0); x=cx-w//2; d=ImageDraw.Draw(im); d.rectangle((x,y,x+w-1,y+14),fill=INK); d.rectangle((x+1,y+1,x+w-2,y+13),fill=PAPER[2]); d.line((x+1,y+1,x+w-2,y+1),fill=PAPER[4])
    if tick: im.alpha_composite(art('icon_tick'),(x+4,y+2))
    text(im,(x+6+(13 if tick else 0),y+2),t,'p7',TXT)
def pegboard():
    im=planks(640,360,30,seed=4); d=ImageDraw.Draw(im)
    # edge shade
    for i in range(10): im.alpha_composite(Image.new('RGBA',(640,1),(20,8,20,90-i*9)),(0,i))
    plate(im,250,8,140,27,'Tool shed','teal','s17'); purse(im,12,8,72); button(im,572,9,56,22,'Close','plain','p7')
    X0,CW,RH=112,130,104
    for r,(ln,pics,names,cost,eff) in enumerate(LINES):
        y=44+r*RH
        # a rail the tools hang from
        d.rectangle((8,y,631,y+9),fill=INK); im.paste(planks(622,8,8,False,[WOOD[0],WOOD[1],WOOD[3],WOOD[4],WOOD[4]],9+r),(9,y+1))
        plate(im,10,y+22,98,25,ln,'wood','s14'); pips(im,59-len(pics)*5,y+53,len(pics),OWN+1)
        for i,(p,n) in enumerate(zip(pics,names)):
            cx=X0+CW*i+CW//2; s=sprite(p,56,-45 if p not in('power_nailer',) else 0); x=cx-s.width//2; ty=y+14
            if i<=OWN:
                shadow(im,s,(x,ty)); im.alpha_composite(s,(x,ty)); nail(im,cx,y+5)
                lab(im,cx,y+75,n,i==OWN)
            elif i==OWN+1:
                ok=HAVE>=cost[i]; g=s
                halo=grow(np.pad(np.asarray(s)[...,3]>0,3),2); h=np.zeros(halo.shape+(4,),np.uint8); h[halo]=(GOLD[3] if ok else PAPER[0])+(255,)
                im.alpha_composite(Image.fromarray(h),(x-3,ty-3)); im.alpha_composite(s,(x,ty)); nail(im,cx,y+5)
                bx=cx+s.width//2+6
                lab(im,cx,y+75,n)
                button(im,cx+22 if s.width<44 else cx+30,y+34,60,28,'$%d'%cost[i],'primary' if ok else 'off','s14')
            else:
                sil=np.asarray(s)[...,3]>0; q=np.zeros(sil.shape+(4,),np.uint8); q[sil]=WOOD[0]+(150,); q[sil&grow(~sil)]=PAPER[1]+(255,); im.alpha_composite(Image.fromarray(q),(x,ty)); nail(im,cx,y+5)
                lab(im,cx,y+75,'$%d'%cost[i])
        text(im,(X0+CW*(OWN+1)+CW//2,y+90),eff,'p7',(255,251,239),'m',INK)
    save(im,'shed-1-wall-of-tools')

def chest():
    im=planks(640,360,28,seed=12,ramp=[hx('3a1d2a'),WOOD[0],hx('5a2f36'),WOOD[1],WOOD[2]]); d=ImageDraw.Draw(im); X,Y,W=70,40,500
    d.rectangle((0,330,639,359),fill=INK); im.paste(planks(640,28,14,seed=3,ramp=[WOOD[0],WOOD[1],hx('80483c'),WOOD[2],WOOD[3]]),(0,332))
    im.alpha_composite(Image.new('RGBA',(W+30,10),(20,8,20,110)),(X-11,348))
    R=RED
    def steel(x,y,w,h,c=2):
        d.rectangle((x,y,x+w-1,y+h-1),fill=INK); d.rectangle((x+1,y+1,x+w-2,y+h-2),fill=R[c]); d.line((x+1,y+1,x+w-2,y+1),fill=R[min(4,c+1)]); d.line((x+1,y+2,x+w-2,y+2),fill=R[min(4,c+1)] if c>1 else R[c]); d.line((x+1,y+h-2,x+w-2,y+h-2),fill=R[c-1])
    steel(X-8,Y-26,W+16,36,2)                        # the lid
    text(im,(X+W//2,Y-21),'Tool shed','s17',(255,251,239),'m',R[0])
    im.alpha_composite(art('icon_coin'),(X+4,Y-16)); text(im,(X+22,Y-17),'$%d'%HAVE,'s14',(255,251,239),'l',R[0]); button(im,X+W-58,Y-20,56,22,'Close','plain','p7')
    steel(X,Y+10,W,300,1)
    for r,(ln,pics,names,cost,eff) in enumerate(LINES):
        y=Y+14+r*98; x=X+8; w=W-16
        # inside the drawer: dark foam with cut-outs
        d.rectangle((x,y,x+w-1,y+70),fill=INK); d.rectangle((x+2,y+2,x+w-3,y+70),fill=hx('472a3d')); d.rectangle((x+2,y+2,x+w-3,y+6),fill=hx('3a2033'))
        rr=random.Random(r)
        for _ in range(160): d.point((x+rr.randint(3,w-4),y+rr.randint(8,68)),fill=hx('5b3a4b'))
        n=len(pics); cw=w//4
        for i,(p,nm) in enumerate(zip(pics,names)):
            t={'power_nailer':0}.get(p,45); s=sprite(p,(78 if t else 54),t)
            if s.height>50: s=sprite(p,round((78 if t else 54)*50/s.height),t)
            cx=x+cw*i+cw//2+(cw//2 if n==3 else 0); sx,sy=cx-s.width//2,y+30-s.height//2
            cut=grow(np.pad(np.asarray(s)[...,3]>0,3),2); c=np.zeros(cut.shape+(4,),np.uint8); c[cut]=hx('2a1626')+(255,); lo=cut&~np.roll(cut,-1,0); c[lo]=hx('866070')+(255,)
            im.alpha_composite(Image.fromarray(c),(sx-3,sy-3))
            if i<=OWN+1:
                if i==OWN+1:
                    g=grow(np.pad(np.asarray(s)[...,3]>0,3),1); h=np.zeros(g.shape+(4,),np.uint8); h[g]=(GOLD[3] if HAVE>=cost[i] else PAPER[0])+(255,); im.alpha_composite(Image.fromarray(h),(sx-3,sy-3))
                im.alpha_composite(s,(sx,sy))
            col=(255,251,239) if i==OWN+1 else PAPER[1]
            text(im,(cx,y+56),nm if i<=OWN+1 else '$%d'%cost[i],'p7',col,'m',INK)
            if i==OWN: im.alpha_composite(art('icon_tick'),(cx-tw(nm,'p7')//2-14,y+56))
        # the drawer's front
        fy=y+70; steel(x-4,fy,w+8,26,2); 
        piece(im,'plate_gold',x+3,fy+3,88,20); b=font('s14').getbbox('Hp'); text(im,(x+47,fy+3+(19-(b[3]-b[1]))//2-b[1]+1),ln,'s14',INK,'m')
        pips(im,x+97,fy+9,n,OWN+1)
        hx0=X+W//2-92; d.rectangle((hx0,fy+7,hx0+62,fy+18),fill=INK); d.rectangle((hx0+1,fy+8,hx0+61,fy+14),fill=STEEL[2]); d.rectangle((hx0+1,fy+8,hx0+61,fy+10),fill=STEEL[4]); d.rectangle((hx0+1,fy+14,hx0+61,fy+14),fill=STEEL[1])
        text(im,(X+W-80,fy+8),eff,'p7',(255,251,239),'r',R[0])
        ok=HAVE>=cost[OWN+1]; button(im,X+W-72,fy-1,64,27,'$%d'%cost[OWN+1],'primary' if ok else 'off','s14')
    save(im,'shed-2-red-tool-chest')

def counter():
    im=planks(640,360,28,seed=12,ramp=[hx('3a1d2a'),WOOD[0],hx('5a2f36'),WOOD[1],WOOD[2]]); d=ImageDraw.Draw(im)
    # what you already have, hung small at the back
    plate(im,250,8,140,27,'Tool shed','teal','s17'); purse(im,12,8,72); button(im,572,9,56,22,'Close','plain','p7')
    # Hollis, behind the counter, with what he says
    h=art('hollis_happy') if os.path.exists(A+'hollis_happy.png') else art(sorted(f for f in os.listdir(A) if f.startswith('hollis_') and f.endswith('.png'))[0][:-4])
    H=h.resize((96,96),0); im.alpha_composite(H,(40,60))
    piece(im,'card',146,62,340,46); text(im,(156,68),'Old Hollis','s11',RUST)
    text(im,(156,84),"That hoof knife's a beauty. Yours for $150.",'p7')
    # the counter
    top=150; d.rectangle((0,top-2,639,359),fill=INK); im.paste(planks(640,150,50,seed=21,ramp=[WOOD[1],WOOD[2],WOOD[3],WOOD[4],WOOD[4]]),(0,top)); d.line((0,top,639,top),fill=hx('f0c080'))
    d.rectangle((0,300,639,302),fill=INK); im.paste(planks(640,57,40,True,seed=5),(0,303)); d.line((0,303,639,303),fill=WOOD[1])
    for r,(ln,pics,names,cost,eff) in enumerate(LINES):
        cx=112+r*208; i=OWN+1; ok=HAVE>=cost[i]
        # a square of cloth under each
        cw,ch=176,82; x0,y0=cx-cw//2,top+10
        d.rectangle((x0-1,y0-1,x0+cw,y0+ch),fill=INK); d.rectangle((x0,y0,x0+cw-1,y0+ch-1),fill=PAPER[2])
        for q in range(0,cw,16): 
            for z in range(0,ch,16):
                a,b=(q//16)%2,(z//16)%2; c=RED[2] if a and b else (hx('ec9d86') if a or b else PAPER[3]); d.rectangle((x0+q,y0+z,min(x0+q+15,x0+cw-1),min(y0+z+15,y0+ch-1)),fill=c)
        t={'power_nailer':0}.get(pics[i],45); s=sprite(pics[i],128 if t else 76,t,24)
        if s.height>74: s=sprite(pics[i],round(max(s.size)*74/s.height),t,24)
        sx,sy=cx-s.width//2,y0+ch//2-s.height//2; shadow(im,s,(sx,sy),3,4,110); im.alpha_composite(s,(sx,sy))
        # the card in front of it
        piece(im,'card',x0,y0+ch+6,cw,50)
        text(im,(x0+9,y0+ch+12),names[i],'s14' if tw(names[i],'s14')<cw-18 else 's11')
        for k,l in enumerate(wrap(eff,'p7',cw-80)): text(im,(x0+9,y0+ch+29+k*10),l,'p7',MUTED)
        button(im,x0+cw-67,y0+ch+29,61,24,'$%d'%cost[i],'primary' if ok else 'off','s14')
        # what it replaces
        piece(im,'slot',x0,310,34,34); q=sprite(pics[OWN],30); im.alpha_composite(q,(x0+17-q.width//2,327-q.height//2))
        text(im,(x0+41,311),'You have','p7',PAPER[1],'l',INK); text(im,(x0+41,322),names[OWN],'p7',(255,251,239),'l',INK); pips(im,x0+41,335,len(pics),OWN+1)
    save(im,'shed-3-hollis-counter')
pegboard(); chest(); counter()
