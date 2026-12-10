import numpy as np, random, sys
from PIL import Image, ImageDraw, ImageFilter
W,H = int(sys.argv[1]), int(sys.argv[2]); out=sys.argv[3]
S=2; w,h=W*S,H*S
hz=int(h*0.62)  # horizonte
# cielo: indigo -> violeta -> magenta -> ambar
y=np.linspace(0,1,hz)[:,None]
stops=[(0,(10,8,30)),(0.45,(48,16,82)),(0.78,(160,36,110)),(1,(234,120,60))]
def grad(t):
    for (a,ca),(b,cb) in zip(stops,stops[1:]):
        if t<=b:
            k=(t-a)/(b-a); return [ca[i]+(cb[i]-ca[i])*k for i in range(3)]
sky=np.array([grad(t) for t in y[:,0]],dtype=np.float32)
img=np.zeros((h,w,3),np.float32)
img[:hz]=sky[:,None,:]
# suelo: casi negro violeta
fy=np.linspace(0,1,h-hz)[:,None]
img[hz:]=np.array([14,6,28])*(1-fy[:,:,None]*0.4) if False else np.array([16,7,30],np.float32)
im=Image.fromarray(img.clip(0,255).astype(np.uint8))
d=ImageDraw.Draw(im,'RGBA')
rnd=random.Random(7)
for _ in range(int(260*W/3840)):
    x=rnd.randrange(w); yy=rnd.randrange(int(hz*0.7)); r=rnd.choice([1,1,2,3])*S//2+1
    d.ellipse([x-r,yy-r,x+r,yy+r],fill=(255,240,255,rnd.randrange(80,220)))
# sol con franjas
R=int(h*0.25); cx=int(w*0.5); cy=hz-int(R*0.35)
sun=Image.new('RGBA',(2*R,2*R)); sd=ImageDraw.Draw(sun)
for i in range(2*R):
    t=i/(2*R); c=(255,int(214-120*t),int(90-40*t),255)
    sd.line([(0,i),(2*R,i)],fill=c)
mask=Image.new('L',(2*R,2*R)); md=ImageDraw.Draw(mask); md.ellipse([0,0,2*R-1,2*R-1],fill=255)
n=9
for k in range(n):
    t=k/n; gy=int(R*0.9+ (R*1.1)*t); gh=int(4*S+ 18*S*t)
    md.rectangle([0,gy,2*R,gy+gh],fill=0)
md.rectangle([0,hz-(cy-R),2*R,2*R],fill=0)
glow=Image.new('RGBA',im.size); gd=ImageDraw.Draw(glow)
gd.ellipse([cx-R*1.35,cy-R*1.35,cx+R*1.35,cy+R*1.35],fill=(255,110,90,90))
glow=glow.filter(ImageFilter.GaussianBlur(R*0.35))
im=Image.alpha_composite(im.convert('RGBA'),glow)
im.paste(sun,(cx-R,cy-R),mask)
# montañas en silueta
d=ImageDraw.Draw(im,'RGBA')
for layer,(col,amp,seed) in enumerate([((40,14,64,255),0.16,3),((24,9,44,255),0.10,11)]):
    r2=random.Random(seed); pts=[(0,hz)]; x=0
    while x<w:
        x+=r2.randint(int(w*0.03),int(w*0.08)); pts.append((x,hz-int(h*amp*r2.random()* (1.0 if abs(x-cx)>R*1.1 else 0.25))))
    pts+= [(w,hz)]; d.polygon(pts,fill=col)
    for a,p,b in zip(pts,pts[1:],pts[2:]):
        if p[1]<a[1] and p[1]<b[1] and hz-p[1]>h*0.03:
            f=0.32; l=(p[0]+(a[0]-p[0])*f,p[1]+(a[1]-p[1])*f); r=(p[0]+(b[0]-p[0])*f,p[1]+(b[1]-p[1])*f)
            mid=((l[0]+r[0])/2,(l[1]+r[1])/2-(r[1]-p[1])*0.15)
            snow=(255,225,245,255) if layer==1 else (210,170,230,255)
            d.polygon([p,l,(l[0]+(mid[0]-l[0])*0.5,mid[1]+abs(r[1]-p[1])*0.25),mid,(mid[0]+(r[0]-mid[0])*0.5,mid[1]+abs(r[1]-p[1])*0.2),r],fill=snow)
im=im.convert('RGBA')
# rejilla en perspectiva
grid=Image.new('RGBA',im.size); g=ImageDraw.Draw(grid)
cyan=(56,220,255); mag=(255,70,200)
lw=max(2,int(2.2*S*W/3840))
for i in range(-40,41):
    x0=cx+i*w*0.06; 
    g.line([(cx+i*w*0.004,hz),(x0,h)],fill=cyan+(200,),width=lw)
z=1.0
for k in range(1,40):
    yy=hz+(h-hz)*(1-1/(1+k*0.18))**1.0
    yy=hz+ (h-hz)*((k/22)**2.2)
    if yy>h: break
    g.line([(0,yy),(w,yy)],fill=mag+(int(120+100*(yy-hz)/(h-hz)),),width=lw)
gl=grid.filter(ImageFilter.GaussianBlur(6*S))
im=Image.alpha_composite(im,gl); im=Image.alpha_composite(im,grid)
# brillo del horizonte
hb=Image.new('RGBA',im.size); hd=ImageDraw.Draw(hb)
hd.rectangle([0,hz-3*S,w,hz+3*S],fill=(255,150,220,220))
hb=hb.filter(ImageFilter.GaussianBlur(10*S)); im=Image.alpha_composite(im,hb)
# brackets HUD en esquinas (ambar / cian, como tendro-grid)
d=ImageDraw.Draw(im,'RGBA'); m=int(70*S*W/3840); L=int(150*S*W/3840); t=max(3,int(5*S*W/3840))
amber=(234,179,8,230)
for (x,y,sx,sy) in [(m,m,1,1),(w-m,m,-1,1),(m,h-m,1,-1),(w-m,h-m,-1,-1)]:
    d.line([(x,y),(x+sx*L,y)],fill=amber,width=t); d.line([(x,y),(x,y+sy*L)],fill=amber,width=t)
    d.polygon([(x+sx*(L+20*S),y),(x+sx*(L+20*S+14*S),y),(x+sx*(L+20*S),y+sy*t)],fill=amber)
# rider en el aire frente al sol
import math
def rot(pts,ang,ox,oy):
    c,si=math.cos(ang),math.sin(ang); return [(ox+x*c-y*si,oy+x*si+y*c) for x,y in pts]
u=R/9.0; ox=cx-R*0.05; oy=cy-R*0.45; ang=-0.38; ink=(26,8,44,255)
def P(pts): d.polygon(rot([(x*u,y*u) for x,y in pts],ang,ox,oy),fill=ink)
def Lw(p,q,wid):
    a,b=rot([(p[0]*u,p[1]*u),(q[0]*u,q[1]*u)],ang,ox,oy); d.line([a,b],fill=ink,width=int(wid*u)); 
    for c in (a,b): r=wid*u/2; d.ellipse([c[0]-r,c[1]-r,c[0]+r,c[1]+r],fill=ink)
# tabla (con nose/tail levantados)
Lw((-4.0,3.3),(4.0,3.3),0.75); Lw((-4.0,3.3),(-4.7,2.9),0.75); Lw((4.0,3.3),(4.7,2.9),0.75)
# piernas recogidas (pantalón ancho)
Lw((-1.8,3.0),(-2.2,1.4),1.35); Lw((-2.2,1.4),(-0.5,0.2),1.5)
Lw((1.8,3.0),(1.5,1.2),1.35);  Lw((1.5,1.2),(0.3,0.1),1.5)
# torso con chaqueta
Lw((-0.1,0.3),(0.4,-2.4),2.1)
# brazos: grab a la tabla y brazo libre arriba
Lw((-0.3,-1.9),(-2.3,-0.3),0.8); Lw((-2.3,-0.3),(-2.9,2.9),0.75)
Lw((0.9,-2.0),(2.7,-3.5),0.8);   Lw((2.7,-3.5),(4.1,-3.2),0.7)
# cabeza con gorro
r0=0.95*u; hx,hy=rot([(0.75*u,-4.0*u)],ang,ox,oy)[0]; d.ellipse([hx-r0,hy-r0,hx+r0,hy+r0],fill=ink)
px,py=rot([(0.95*u,-5.05*u)],ang,ox,oy)[0]; rp=0.35*u; d.ellipse([px-rp,py-rp,px+rp,py+rp],fill=ink)
# copos
sn=random.Random(21)
for _ in range(int(500*W/3840)):
    x=sn.randrange(w); yy=sn.randrange(h); r=sn.choice([1,2,2,3,4])*S*0.8
    d.ellipse([x-r,yy-r,x+r,yy+r],fill=(255,235,250,sn.randrange(60,170)))
# scanlines sutiles
im=im.resize((W,H),Image.LANCZOS).convert('RGB')
a=np.asarray(im).astype(np.float32); a[::3]*=0.93
Image.fromarray(a.clip(0,255).astype(np.uint8)).save(out,optimize=True)
print(out)
