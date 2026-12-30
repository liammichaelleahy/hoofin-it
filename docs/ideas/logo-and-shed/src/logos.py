from kit import *
FACE=[hx(c) for c in ("ffffff","fffbec","fff3d6","fbe6bd","f2d5a2","e3bd86")]
SIDE=[hx(c) for c in ("d8413a","b32d3a","7c1c38")]
IRON=[hx(c) for c in ("ffffff","dfe9ee","bccad6","9aa9be","7d89a6","646c8c")]
UP=8
def canvas(w,h): return Image.new('L',(w*UP,h*UP),0)
def down(im): return np.asarray(im.resize((im.width//UP,im.height//UP),Image.BOX))>124
def glyph(ch,em):
    f=ImageFont.truetype(F+'AlfaSlabOne.ttf',em*UP); w=f.getlength(ch); im=Image.new('L',(int(w)+em*UP,int(em*2.2*UP)),0)
    ImageDraw.Draw(im).text((em*UP/2,em*1.6*UP),ch,font=f,fill=255,anchor='ls'); return im,w/UP      # origin at (em/2, em*1.6)
def shoe_im(w,h,wide=.30,gapk=.10,holes=True):
    im=canvas(w,h); d=ImageDraw.Draw(im); t=w*wide; u=UP
    d.ellipse((0,0,w*u,h*u),fill=255); d.ellipse((t*u,t*.92*u,(w-t)*u,(h-t*.92)*u),fill=0); g=w*gapk
    d.polygon([((w/2-g)*u,h*.6*u),((w/2+g)*u,h*.6*u),((w/2+g*1.5)*u,h*u),((w/2-g*1.5)*u,h*u)],fill=0)
    ho=canvas(w,h); d=ImageDraw.Draw(ho); r=1-wide*1.02; b=.75 if w<34 else 1.0
    for k in (-.22,-.42,-.62,.22,.42,.62):
        x=w/2+math.sin(k*math.pi)*r*w/2; y=h/2-math.cos(k*math.pi)*r*h/2; d.rectangle(((x-b)*u,(y-b*1.3)*u,(x+b)*u,(y+b*1.3)*u),fill=255)
    return im,ho
def put(dst,src,ox,oy,at,turn=0):
    """paste src so its point (ox,oy) lands on `at`, turned about it (degrees, clockwise). all in small pixels"""
    W=src.width; H=src.height; r=int(math.hypot(W,H))+4; big=Image.new('L',(2*r,2*r),0); big.paste(src,(r-round(ox*UP),r-round(oy*UP)))
    if turn: big=big.rotate(-turn,Image.BICUBIC)
    x=round(at[0]*UP)-r; y=round(at[1]*UP)-r
    dst.paste(255,(x,y),big)
class Mask:
    def __init__(s,w,h): s.w=w;s.h=h;s.face=canvas(w,h);s.iron=canvas(w,h);s.hole=canvas(w,h)
def capbox(em):
    im,w=glyph('n',em); bb=im.getbbox(); return bb[1]/UP-em*1.6, bb[3]/UP-em*1.6         # the small letters' top and bottom from the baseline
def paint(W,H,layers,deep=5,back=None):
    """layers: [(mask, ramp, y0, y1)] ; holes INK. The words' red block hangs below"""
    allp=np.zeros((H,W),bool)
    for m,*_ in layers: allp|=m
    im=np.zeros((H,W,4),np.uint8)
    def sh(m,k): o=np.zeros_like(m); o[k:]=m[:H-k]; return o
    body=allp.copy()
    for k in range(deep+1): body|=sh(allp,k)
    e=grow(grow(body)|sh(grow(body),2)); im[e]=INK+(255,)
    for k in range(deep,0,-1): im[sh(allp,k)]=SIDE[min(2,(k-1)*3//deep)]+(255,)
    for m,ramp,y0,y1 in layers:
        ys,xs=np.nonzero(m)
        for y,x in zip(ys,xs):
            v=np.clip((y-y0)/max(1,y1-y0),0,1)*(len(ramp)-2)+.6; i=int(v); i+=(v-i)>B4[y%4,x%4]
            if not allp[y-1,x]: i=0
            elif not allp[y,x-1]: i=max(0,i-1)
            elif not allp[y+1,x] or not allp[y,x+1]: i=min(len(ramp)-1,i+1)
            im[y,x]=ramp[min(i,len(ramp)-1)]+(255,)
    return im
def line(m,txt,em,x,base,shoes=True,arc=None,space=2):
    """set a line of letters; arc=(cx, cy, r): along a circle, centred on its top"""
    W=[glyph(c,em)[1]+(4 if c=='f' else space) for c in txt]; tot=sum(W); top,bot=capbox(em); 
    if arc: cx,cy,r=arc
    p=0
    for c,w in zip(txt,W):
        im,gw=glyph(c,em)
        if arc:
            a=(p+gw/2-tot/2)/r; at=(cx+math.sin(a)*r,cy-math.cos(a)*r); t=math.degrees(a)
        else: at=(x+p+gw/2,base); t=0
        if c=='o' and shoes:
            bb=im.getbbox(); sw=round((bb[2]-bb[0])/UP); shh=round((bb[3]-bb[1])/UP); s,ho=shoe_im(sw,shh); off=(bb[3]/UP-em*1.6)
            put(m.iron,s,sw/2,shh-off,at,t); put(m.hole,ho,sw/2,shh-off,at,t)
        elif c!=' ': put(m.face,im,em/2+gw/2,em*1.6,at,t)
        p+=w
    return tot
def sep(face,iron):
    return face&~grow(iron)
def crop(im):
    ys,xs=np.nonzero(im[...,3]); return Image.fromarray(im[ys.min():ys.max()+1,xs.min():xs.max()+1])

# ---------------- A: arched over a ranch gate
def arch():
    W,H=330,150; m=Mask(W,H); r=300; em=45
    line(m,"Hoofin' It",em,0,0,arc=(W/2,84+r,r),space=2)
    face=down(m.face); iron=down(m.iron); hole=down(m.hole); face=sep(face,iron)
    ys=np.nonzero(face|iron)[0]
    im=paint(W,H,[(face,FACE,ys.min(),ys.max()-14),(iron,IRON,ys.min()+8,ys.max()-10)]); im[hole&iron]=INK+(255,); return Image.fromarray(im)

# ---------------- B: a badge: one big shoe, a ribbon across, a scoop on top
def badge():
    W,H=300,184; cx=W//2; base=Image.new('RGBA',(W,H))
    # the shoe, open end up
    sw,shh=150,158; s,ho=shoe_im(sw,shh,.21,.17); s=s.rotate(180); ho=ho.rotate(180)
    m=Mask(W,H); m.iron.paste(255,((cx-sw//2)*UP,20*UP),s); iron=down(m.iron); y0,y1=26,20+shh
    iron[:35]=False
    # bigger nail holes of its own
    hole=np.zeros_like(iron)
    groove=np.zeros_like(iron)
    for q in range(-1000,1001):
        k=q/1000
        if abs(k)<.33 or abs(k)>.80: continue
        for w in (0,.9): x=cx-.5+math.sin(k*math.pi)*(sw/2-14.5+w); y=20+shh/2-math.cos(k*math.pi)*(shh/2-14.5+w); groove[round(y),round(x)]=True
    for k in (.37,.72,-.37,-.72):
        x=cx-.5+math.sin(k*math.pi)*(sw/2-14.5); y=20+shh/2-math.cos(k*math.pi)*(shh/2-14.5); hole[round(y)-2:round(y)+3,round(x)-1:round(x)+3]=True
    a=paint(W,H,[(iron,IRON,y0,y1)],deep=4)
    for k,c in ((4,"3d3c5c"),(3,"3d3c5c"),(2,"4d5072"),(1,"4d5072")):
        o=np.zeros_like(iron); o[k:]=iron[:H-k]; a[o&~iron]=hx(c)+(255,)
    a[groove&iron]=hx('646c8c')+(255,); a[hole&iron]=INK+(255,); base.alpha_composite(Image.fromarray(a))
    # an ice cream cone standing in the shoe
    yy,xx=np.mgrid[:H,:W]; b=np.zeros((H,W,4),np.uint8)
    ball=((xx-cx+.5)/25)**2+((yy-39)/23)**2<1; 
    drip=((abs(xx-cx+15)<3.2)&(yy>38)&(yy<66))|((abs(xx-cx-2)<3.6)&(yy>38)&(yy<72))|((abs(xx-cx-17)<2.8)&(yy>38)&(yy<62)); lip=((abs(xx-cx+.5)<26)&(yy>=48)&(yy<58)); cream=ball|drip|lip
    cone=(yy>=52)&(yy<112)&(abs(xx-cx+.5)<(150-yy)*.235)
    b[grow(cone|cream,2)]=INK+(255,)
    for y,x in zip(*np.nonzero(cone)): b[y,x]=(hx("b8642e") if (x+y)%9==0 or (x-y)%9==0 else hx("f2ab4c") if x<cx else hx("dc8a3a"))+(255,)
    CR=[hx(c) for c in ("ffffff","fff0e2","ffd3d6","f6a3b8","d9789c")]
    for y,x in zip(*np.nonzero(cream)):
        d=(x-cx+10)*.5+(y-28)*.75; b[y,x]=CR[int(np.clip(d/10+B4[y%4,x%4]+.2,0,4))]+(255,)
    ch=(xx-cx-1)**2+(yy-13)**2<7.2**2; b[grow(ch,2)&(yy<24)]=INK+(255,); b[ch]=hx("cb3c36")+(255,)
    hl=(xx-cx+1)**2+(yy-11)**2<5**2; b[hl&ch]=hx("e8623f")+(255,); b[10:12,cx-3:cx-1]=hx("ffd0c0")+(255,)
    base.alpha_composite(Image.fromarray(b))
    # the ribbon: barn red, gently bowed, with folded tails
    rb=np.zeros((H,W,4),np.uint8); bow=lambda x: ((x-cx)/132)**2*10
    def band(x0,x1,t,h,ramp,off=0,notch=0):
        m=np.zeros((H,W),bool)
        for x in range(x0,x1):
            y=round(t+off-bow(x)); m[y:y+h,x]=True
        if notch:
            for x in range(x0,x1):
                for y in range(H):
                    if m[y,x]:
                        mid=t+off-bow(x)+h/2; edge=(x-x0) if notch<0 else (x1-1-x)
                        if edge< (h/2-abs(y-mid))*.55: m[y,x]=False
        rb[grow(m,2)]=INK+(255,)
        for x in range(x0,x1):
            col=np.nonzero(m[:,x])[0]
            if len(col)==0: continue
            top=round(t+off-bow(x))
            for y in col:
                v=(y-top)/h; i=2 if v<.75 else 1
                if y-top<2: i=3
                if v>.92: i=0
                rb[y,x]=ramp[i]+(255,)
    DK=[RED[0],RED[0],RED[1],RED[1],RED[2]]
    band(2,44,94,44,DK,9,-1); band(W-44,W-2,94,44,DK,9,1); band(24,W-24,86,50,RED)
    base.alpha_composite(Image.fromarray(rb))
    # the words, bowed with the ribbon
    m=Mask(W,H); r=880; line(m,"Hoofin'",49,0,0,shoes=False,arc=None,x_=0) if False else None
    im2=Mask(W,H); em=48; tot=sum(glyph(c,em)[1]+(4 if c=='f' else 2) for c in "Hoofin'")
    p=0
    for c in "Hoofin'":
        g,w=glyph(c,em); x=cx-tot/2+p+w/2; put(im2.face,g,em/2+w/2,em*1.6,(x,129-bow(x)),0); p+=w+(4 if c=='f' else 2)
    face=down(im2.face); ys=np.nonzero(face)[0]; a=paint(W,H,[(face,FACE,ys.min(),ys.max())],deep=2); base.alpha_composite(Image.fromarray(a))
    # "It" on a little plate below
    im3=Mask(W,H); em=38; line(im3,"It",em,cx-19,172); face=down(im3.face); ys=np.nonzero(face)[0]; a=paint(W,H,[(face,FACE,ys.min(),ys.max())],deep=4); base.alpha_composite(Image.fromarray(a))
    return base

# ---------------- C: stacked, melting, with a cone for the I
def melt():
    W,H=280,172; m=Mask(W,H); 
    line(m,"Hoofin'",62,12,66); line(m,"t",92,152,146)
    face=down(m.face); iron=down(m.iron); hole=down(m.hole)
    r=random.Random(5)
    # drips from the feet of the letters: (x, how far, half width)
    drips=[(26,11,4),(35,5,3),(61,7,4),(156,6,4),(185,12,4),(194,5,3),(231,10,4)]
    yy,xx=np.mgrid[:H,:W]
    for x,l,hw in drips:
        col=np.nonzero(face[:80,x])[0]
        if len(col)==0: continue
        b=col.max(); face|=(abs(xx-x)<hw)&(yy>=b-3)&(yy<b+l); face|=((xx-x)**2+(yy-b-l)**2<(hw+.4)**2)
        for s in (-1,1):                                  # soft shoulders where a drip leaves the letter
            for q in range(3): 
                xs=x+s*(hw+q-0); 
                if 0<=xs<W and face[b,xs]: face[b+1:b+4-q,xs]=True
    face=sep(face,iron)
    a=paint(W,H,[(face&(yy<96),FACE,16,84),(iron,IRON,24,66),(face&(yy>=96),FACE,96,150)] if False else [(face,FACE,16,90),(iron,IRON,24,66)],deep=5)
    # the t gets its own shading
    tm=Mask(W,H); line(tm,"t",92,152,146); t=down(tm.face)&~grow(face&~down(tm.face),3); 
    a2=paint(W,H,[(t,FACE,82,146)],deep=5)
    base=Image.new('RGBA',(W,H))
    # the cone that stands in for the I
    im4=Mask(W,H); line(im4,"I",92,96,146); cone=down(im4.face); xs=np.nonzero(cone)[1]; cx=(xs.min()+xs.max()+1)//2; b=np.zeros((H,W,4),np.uint8)
    cone&=yy>=88; rim=np.zeros_like(cone); hw=(xs.max()-xs.min())/2
    ball=((xx-cx+.5)/(hw+2))**2+((yy-90)/19)**2<1
    ball&=yy<96
    dr=((abs(xx-cx+15)<3.6)&(yy>88)&(yy<109))|((abs(xx-cx-1)<4.2)&(yy>88)&(yy<116))|((abs(xx-cx-15)<3.2)&(yy>88)&(yy<105))
    for dx,ey,r0 in ((-15,109,3.8),(1,116,4.4),(15,105,3.4)): dr|=(xx-cx-dx)**2+(yy-ey)**2<r0**2
    cream=ball|dr|((yy>=88)&(yy<98)&(abs(xx-cx+.5)<hw+4))
    allm=cone|rim|cream; o=np.zeros_like(allm)
    for k in range(6): o[k:]|=allm[:H-k]
    b[grow(o,2)]=INK+(255,)
    for k in range(5,0,-1):
        q=np.zeros_like(allm); q[k:]=allm[:H-k]; b[q]=SIDE[min(2,(k-1)*3//5)]+(255,)
    for y,x in zip(*np.nonzero(cone|rim)): b[y,x]=(hx("b8642e") if (x+y)%8==0 or (x-y)%8==0 else hx("f2ab4c") if x<cx+2 else hx("dc8a3a"))+(255,)
    for y,x in zip(*np.nonzero(cream)):
        v=np.clip((y-68)/50,0,1)*4+.5+max(0,(x-cx-6))*.05; i=int(v); i+=(v-i)>B4[y%4,x%4]; i=0 if not cream[y-1,x] else i; b[y,x]=FACE[min(5,i)]+(255,)
    ch=(xx-cx)**2+(yy-66)**2<6.5**2
    base.alpha_composite(Image.fromarray(a)); a2i=Image.fromarray(a2); base.alpha_composite(a2i); base.alpha_composite(Image.fromarray(b))
    q=np.asarray(base).copy(); q[hole&iron]=INK+(255,); return Image.fromarray(q)

SKY=art('title_day_sky'); 
def farm():
    im=SKY.copy(); im.alpha_composite(art('title_day_clouds')); im.alpha_composite(art('title_day_land')); return im
TODAY=Image.open(O+'title/ui_light_title.png').convert('RGBA').resize((640,360),0)
PANEL=TODAY.crop((33,130,290,298))
# the frame's rounded corners and drop show the farm: cut them out
def panel(): return PANEL.copy()
def sheet(logo,scene,n,k=3):
    """top: the logo large on the sky; below: on the title"""
    top=SKY.crop((0,20,640,20+logo.height*k//2+34)) if False else None
    W=1280; h=logo.height*k+70; t=Image.new('RGB',(W,h),hx("8fcdf2")); 
    sk=np.zeros((h//2+1,W//2,3),np.uint8); c=[hx(q) for q in ("3f97e6","5aabee","7cc0f3","a5d8f7")]
    for y in range(sk.shape[0]):
        for x in range(sk.shape[1]):
            v=y/sk.shape[0]*3; i=int(v); i+=(v-i)>B4[y%4,x%4]; sk[y,x]=c[min(3,i)]
    t.paste(Image.fromarray(sk).resize((W,(h//2+1)*2),0),(0,0)); L=logo.resize((logo.width*k,logo.height*k),0); t.paste(L,((W-L.width)//2,(h-L.height)//2),L)
    out=Image.new('RGB',(W,h+10+720),(255,251,239)); out.paste(t,(0,0)); out.paste(scene.convert('RGB').resize((1280,720),0),(0,h+10)); out.save(O+n+'.png',optimize=True)
if __name__=='__main__':
    import sys
    s=TODAY.copy(); lg=art('logo'); sheet(lg,s,'logo-0-today')
    # A
    a=arch(); im=farm(); px,py=40,166
    gate=Image.new('RGBA',(640,360)); d=ImageDraw.Draw(gate)
    def post(x,y0,y1,w=15):
        g=planks(w,y1-y0,w,False,WOOD,3).crop((0,0,w,y1-y0)); q=planks(y1-y0,w,w,False,WOOD,x).transpose(Image.Transpose.TRANSPOSE)
        d.rectangle((x-2,y0-2,x+w+1,y1+1),fill=INK); gate.paste(q,(x,y0)); d.line((x+1,y0,x+1,y1-1),fill=WOOD[4]); d.line((x+w-2,y0,x+w-2,y1-1),fill=WOOD[1])
        d.rectangle((x-5,y0-9,x+w+4,y0-1),fill=INK); d.rectangle((x-3,y0-7,x+w+2,y0-3),fill=WOOD[3]); d.line((x-3,y0-7,x+w+2,y0-7),fill=WOOD[4]); d.line((x-3,y0-3,x+w+2,y0-3),fill=WOOD[1])
    post(31,100,336,14); post(277,100,336,14)
    big=Image.new('L',(640*4,360*4),0); bd=ImageDraw.Draw(big); r=300; cx,cy=161,86+r
    for rr,w in ((r+3,4),(r-13,5)):
        bd.arc(((cx-rr)*4,(cy-rr)*4,(cx+rr)*4,(cy+rr)*4),240,300,fill=255,width=w*4)
    for q_ in range(-20,21,5):
        x,y=math.sin(math.radians(q_)),-math.cos(math.radians(q_)); bd.line(((cx+x*(r-14))*4,(cy+y*(r-14))*4,(cx+x*(r+2))*4,(cy+y*(r+2))*4),fill=255,width=10)
    m=np.asarray(big.resize((640,360),Image.BOX))>120; m=m.copy(); m[:, :36]=False; m[:,286:]=False
    g=np.zeros((360,640,4),np.uint8); q=np.roll(m,1,0)|m; g[grow(q,1)]=INK+(255,); g[q]=STEEL[0]+(255,); g[m]=STEEL[1]+(255,); g[m&~np.roll(m,1,0)]=STEEL[2]+(255,)
    top=Image.new('RGBA',(640,360)); top.alpha_composite(Image.fromarray(g)); top.alpha_composite(gate)
    # a horseshoe hung under the middle
    hs=np.zeros((30,26,4),np.uint8); sh_,ho_=shoe_im(20,21,.27); hm=np.zeros((30,26),bool); hm[5:26,3:23]=down(sh_); hs[grow(hm,1)|np.roll(grow(hm,1),1,0)]=INK+(255,); hs[hm]=GOLD[2]+(255,); hs[hm&~np.roll(hm,1,0)]=GOLD[4]+(255,); hs[hm&~np.roll(hm,-1,0)]=GOLD[1]+(255,)
    ImageDraw.Draw(top).line((160,100,160,109),fill=INK,width=3); top.alpha_composite(Image.fromarray(hs),(148,104))
    top.alpha_composite(a,(161-a.width//2,2)); im.alpha_composite(top); im.alpha_composite(panel(),(33,py+4)); sheet(top.crop((8,0,314,150)),im,'logo-1-ranch-gate')
    # B
    b=badge(); im=farm(); im.alpha_composite(panel(),(33,190)); im.alpha_composite(b,(161-b.width//2,3)); sheet(crop(np.asarray(b)),im,'logo-2-horseshoe-badge')
    c=melt(); im=farm(); im.alpha_composite(panel(),(33,186)); im.alpha_composite(c,(161-c.width//2,2)); sheet(crop(np.asarray(c)),im,'logo-3-melting')
