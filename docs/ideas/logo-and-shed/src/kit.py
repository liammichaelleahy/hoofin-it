import os, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFont
R='/Users/liamleahy/code/hoofin-it/.claude/worktrees/agent-a3af07469e237acaa/godot/'
O='/private/tmp/claude-501/s/433755227683/scratchpad/ideas/'
A=R+'ui/art/'; F=R+'ui/fonts/'
def hx(s): s=s.lstrip('#'); return tuple(int(s[i:i+2],16) for i in (0,2,4))
INK=hx("2a1626")
PAPER=[hx(c) for c in ("c79c6b","e2c391","f8e8c8","fdf3dc","fffbef")]
SADDLE=[hx(c) for c in ("5e2028","8a3426","b24e2a","cf6c37","f0a05a")]
WOOD=[hx(c) for c in ("4a2632","6d3a37","935440","b06c48","d39259")]
GOLD=[hx(c) for c in ("9a4f22","cf7f24","f4b532","ffd75a","fff3b0")]
RED=[hx(c) for c in ("6d1a34","9c2836","cb3c36","e8623f","ffa671")]
TEAL=[hx(c) for c in ("1c4a5c","27717a","3ba396","6cccae","b9f0cf")]
STEEL=[hx(c) for c in ("41405e","646a88","98a3b8","c6d1da","f2f7f4")]
TXT=hx("3b2f2a"); MUTED=hx("6b5a4e"); RUST=hx("a9472a")
B4=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16+1/32
def art(n): return Image.open(A+n+'.png').convert('RGBA')
FONTS={'s11':('HoofinSlab11.ttf',11),'s14':('HoofinSlab14.ttf',14),'s17':('HoofinSlab17.ttf',17),'s28':('HoofinSlab28.ttf',28),'p7':('HoofinPlain7.ttf',10),'p10':('HoofinPlain10.ttf',20)}
def font(k):
    f,s=FONTS[k]; return ImageFont.truetype(F+f,s)
def tw(t,k): return round(font(k).getlength(t))
def text(im,xy,t,k='p7',col=TXT,anchor='l',shadow=None):
    """xy: left (or middle / right) and the top of the letters' line"""
    t=t.replace("'", "\u2019" if False else "'"); d=ImageDraw.Draw(im); d.fontmode='1'; x,y=xy
    if anchor=='m': x-=tw(t,k)//2
    if anchor=='r': x-=tw(t,k)
    if shadow: d.text((x,y+1),t,font=font(k),fill=shadow)
    d.text((x,y),t,font=font(k),fill=col)
def wrap(t,k,w):
    out=[];cur=''
    for q in t.split():
        n=(cur+' '+q).strip()
        if tw(n,k)>w and cur: out.append(cur); cur=q
        else: cur=n
    return out+[cur]
PIECES={"card":[6,6,6,6,2],"frame":[14,14,14,14,3],"bubble":[6,6,6,6,1],"btn_primary_normal":[8,8,8,8,2],"btn_plain_normal":[8,8,8,8,2],"btn_off":[8,8,8,8,2],"field":[5,5,5,5,0],"slot":[5,5,5,5,0],"slot_dark":[5,5,5,5,0],"trough":[3,3,3,3,0],"plate_red":[4,4,4,4,1],"plate_teal":[4,4,4,4,1],"plate_gold":[4,4,4,4,1],"plate_wood":[4,4,4,4,1]}
def piece(im,n,x,y,w,h):
    s=art(n); l,t,r,b,e=PIECES[n]; b+=e; h+=e; W,H=s.size; out=Image.new('RGBA',(w,h))
    xs=[(0,l,0,l),(l,W-r,l,w-r),(W-r,W,w-r,w)]; ys=[(0,t,0,t),(t,H-b,t,h-b),(H-b,H,h-b,h)]
    for sx0,sx1,dx0,dx1 in xs:
        for sy0,sy1,dy0,dy1 in ys:
            c=s.crop((sx0,sy0,sx1,sy1))
            for yy in range(dy0,dy1,max(1,c.height)):
                for xx in range(dx0,dx1,max(1,c.width)):
                    out.paste(c.crop((0,0,min(c.width,dx1-xx),min(c.height,dy1-yy))),(xx,yy))
    im.alpha_composite(out,(x,y))
def stitch(im,x,y,w,h,col=(252,230,184),inset=4):
    d=ImageDraw.Draw(im); a=inset
    for i in range(x+a+3,x+w-a-4,5):
        for yy in (y+a,y+h-a-1): d.line((i,yy,min(i+2,x+w-a-4),yy),fill=col)
    for i in range(y+a+3,y+h-a-4,5):
        for xx in (x+a,x+w-a-1): d.line((xx,i,xx,min(i+2,y+h-a-4)),fill=col)
def button(im,x,y,w,h,t,kind='primary',k='s14'):
    n={'primary':'btn_primary_normal','plain':'btn_plain_normal','off':'btn_off'}[kind]; piece(im,n,x,y,w,h)
    stitch(im,x,y,w,h,(240,200,140) if kind=='primary' else (252,235,200) if kind=='plain' else (150,118,100),3 if h<22 else 4)
    fh=font(k).getbbox('$0H'); col=(255,251,239) if kind=='primary' else TXT if kind=='plain' else (134,106,92)
    text(im,(x+w//2,y+(h-(fh[3]-fh[1]))//2-fh[1]),t,k,col,'m')
def dim(im,a=.45):
    im.alpha_composite(Image.new('RGBA',im.size,(18,12,8,round(255*a))))
def sprite(name,size,turn=0,colours=20,outline=True):
    """the game's own way of making a tool picture (tools/art/item_sprites.py), any size and turned"""
    im=Image.open(O+'toolpics/tool_%s.png'%name).convert('RGBA'); p=np.asarray(im).astype(np.float32)/255; p=p.copy(); p[...,:3]*=p[...,3:]
    im=Image.fromarray((p*255).astype(np.uint8)); 
    if turn: im=im.rotate(turn,Image.BICUBIC,expand=True)
    bb=im.getchannel('A').point(lambda v:255 if v>40 else 0).getbbox(); im=im.crop(bb)
    k=(size-2)/max(im.size); n=(max(1,round(im.width*k)),max(1,round(im.height*k)))
    g=np.asarray(im.resize(n,Image.BOX)).astype(float)/255; al=g[...,3]; rgb=g[...,:3]/np.maximum(al[...,None],1e-4); on=al>.42
    rgb=np.clip((rgb-.5)*1.16+.47,0,1); gr=rgb.mean(2,keepdims=True); rgb=np.clip(gr+(rgb-gr)*1.18,0,1)
    q=np.asarray(Image.fromarray((rgb[on][None]*255).astype(np.uint8)).quantize(colours,method=Image.Quantize.MEDIANCUT,dither=0).convert('RGB'))[0]
    out=np.zeros((n[1]+2,n[0]+2,4),np.uint8); big=np.zeros(out.shape[:2],bool); big[1:-1,1:-1]=on
    out[big]=np.c_[q,np.full(len(q),255)]
    e=grow(big)&~big
    if outline: out[e]=INK+(255,)
    return Image.fromarray(out)
def grow(m,n=1):
    for _ in range(n):
        g=m.copy(); g[1:]|=m[:-1]; g[:-1]|=m[1:]; g[:,1:]|=m[:,:-1]; g[:,:-1]|=m[:,1:]; m=g
    return m
def silhouette(s,col,edge=None):
    a=np.asarray(s).copy(); on=a[...,3]>0; a[on]=col
    if edge: a[on&~(~grow(~on)) ]=edge
    return Image.fromarray(a)
def shadow(im,s,xy,dx=2,dy=3,a=90):
    m=np.zeros((s.height,s.width,4),np.uint8); m[np.asarray(s)[...,3]>0]=(20,8,20,a); im.alpha_composite(Image.fromarray(m),(xy[0]+dx,xy[1]+dy))
def planks(w,h,ph=26,vertical=False,ramp=None,seed=1,light=.0):
    """a wall of boards"""
    if vertical: return planks(h,w,ph,False,ramp,seed,light).transpose(Image.Transpose.TRANSPOSE)
    ramp=ramp or WOOD; r=random.Random(seed); a=np.zeros((h,w,4),np.uint8); a[...,3]=255
    for y in range(h):
        b=y//ph; v=y%ph; 
        a[y,:,:3]=ramp[2]
        if v==0: a[y,:,:3]=ramp[0]
        elif v==1: a[y,:,:3]=ramp[3]
        elif v==ph-1: a[y,:,:3]=ramp[1]
    for b in range(h//ph+1):
        for _ in range(w*ph//340):
            y=b*ph+r.randint(3,ph-3); x=r.randint(-10,w); l=r.randint(8,34); c=ramp[r.choice([1,1,3])]
            if 0<=y<h: a[y,max(0,x):max(0,min(w,x+l)),:3]=c
        x=r.randint(40,max(41,w-40))
    return Image.fromarray(a)
def save(im,n,k=2):
    im=im.convert('RGB').resize((im.width*k,im.height*k),0); im.save(O+n+'.png',optimize=True); return im
