"""Heads of both riders, as binary STL in mm:  uv run --with numpy,scipy,shapely,trimesh,networkx heads.py GIRL.obj BOY.obj OUT_DIR
The heads come from two CC0 base meshes (see README). They are fitted to the helmet and the neck, and the
eyes, brows and lips are drawn anew as thin layers on their surface. Axes: x left, y back, z up, from between the ears."""
import sys,trimesh,numpy as np
from collections import defaultdict
from scipy.spatial import Delaunay,cKDTree
from shapely.geometry import Polygon,LineString,Point,MultiPolygon
from shapely.affinity import translate,scale as sscale
from shapely.ops import unary_union
OUT=sys.argv[3]
V=lambda *a:np.array(a,float)
def save(name,v,f):
    t=v[f];n=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]);n/=np.maximum(np.linalg.norm(n,axis=1),1e-9)[:,None]
    r=np.zeros(len(f),dtype=[('n','<f4',3),('t','<f4',(3,3)),('a','<u2')]);r['n']=n;r['t']=t
    open(f'{OUT}/{name}.stl','wb').write(b'\0'*80+np.uint32(len(f)).tobytes()+r.tobytes())
def load(path):
    v=[];f=[]
    for l in open(path):
        if l.startswith('v '):v.append([float(x) for x in l.split()[1:4]])
        elif l.startswith('f '):f.append([int(t.split('/')[0])-1 for t in l.split()[1:4]])
    q,i=np.unique(np.round(v,5),axis=0,return_inverse=True)
    return q,i.ravel()[np.array(f)]
def clip(v,f,p,n):
    """Keep the side of the plane that n points to, and close the cut."""
    d=(v-p)@n;d[np.abs(d)<1e-6]=1e-6;v=list(v);new={};out=[];edge={}
    def mid(a,b):
        k=(min(a,b),max(a,b))
        if k not in new:new[k]=len(v);t=d[a]/(d[a]-d[b]);v.append(v[a]+(v[b]-v[a])*t)
        return new[k]
    for t in f:
        s=[d[i]>0 for i in t]
        if all(s):out.append(list(t));continue
        if not any(s):continue
        poly=[];cutp=[]
        for a,b in((0,1),(1,2),(2,0)):
            if s[a]:poly.append(t[a])
            if s[a]!=s[b]:m=mid(t[a],t[b]);poly.append(m);cutp.append((m,s[a]))
        for i in range(1,len(poly)-1):out.append([poly[0],poly[i],poly[i+1]])
        a=[m for m,x in cutp if x][0];b=[m for m,x in cutp if not x][0];edge[b]=a
    while edge:      # caps
        a,b=edge.popitem();loop=[a,b]
        while loop[-1] in edge:loop.append(edge.pop(loop[-1]))
        if loop[-1]==loop[0]:loop.pop()
        c=len(v);v.append(np.mean([v[i] for i in loop],axis=0))
        for i in range(len(loop)):out.append([loop[i],loop[(i+1)%len(loop)],c])
    v=np.array(v);out=np.array(out);u=np.unique(out);m=np.zeros(len(v),int);m[u]=np.arange(len(u));return v[u],m[out]
def soft(x,start,k):      # squeeze what lies beyond start
    return np.where(x>start,start+(x-start)*k,x)
def head(path,eye,nose,tip,back):
    q,f=load(path)
    K=1150.
    v=np.stack([q[:,0]*K,-((q[:,2]-nose)*K+tip),(q[:,1]-eye)*K-18],1)
    keep=v[:,2]>-260;f=f[keep[f].all(1)]
    v,f=clip(v,f,V(0,-25,-146),V(0,-.527,.85))
    v,f=trimesh.remesh.subdivide_loop(v,f,1)      # rounder, for an even edge of the shade
    # flatter on top and behind, to fit the helmet
    v[:,2]=soft(v[:,2],38,.60);v[:,1]=soft(v[:,1],15,back)
    t=v[f];vol=np.einsum('ij,ij->i',t[:,0],np.cross(t[:,1],t[:,2])).sum()
    if vol<0:f=f[:,::-1]
    return v,f
class Skin:
    def __init__(s,v,f):
        s.v,s.f=v,f;t=v[f];s.t=t
        n=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]);s.n=n
        vn=np.zeros_like(v)
        for i in range(3):np.add.at(vn,f[:,i],n)
        s.vn=vn/np.maximum(np.linalg.norm(vn,axis=1),1e-9)[:,None]
        w=np.random.default_rng(1).dirichlet((1,1,1),(len(f),14));s.p=np.einsum('fkc,fcd->fkd',w,t).reshape(-1,3)
        s.pn=np.einsum('fkc,fcd->fkd',w,s.vn[f]).reshape(-1,3);s.tree=cKDTree(s.p)
        s.front=np.where(n[:,1]<0)[0]
    def depth(s,xz):      # frontmost y at each (x, z)
        T=s.t[s.front][:,:,[0,2]];Y=s.t[s.front][:,:,1];N=s.vn[s.f[s.front]];out=np.zeros(len(xz));nn=np.zeros((len(xz),3))
        a,b,c=T[:,0],T[:,1],T[:,2];D=(b[:,1]-c[:,1])*(a[:,0]-c[:,0])+(c[:,0]-b[:,0])*(a[:,1]-c[:,1]);D[np.abs(D)<1e-9]=1e-9
        for i,p in enumerate(xz):
            u=((b[:,1]-c[:,1])*(p[0]-c[:,0])+(c[:,0]-b[:,0])*(p[1]-c[:,1]))/D;w=((c[:,1]-a[:,1])*(p[0]-c[:,0])+(a[:,0]-c[:,0])*(p[1]-c[:,1]))/D
            k=np.where((u>-1e-6)&(w>-1e-6)&(u+w<1+1e-6))[0]
            y=u[k]*Y[k,0]+w[k]*Y[k,1]+(1-u[k]-w[k])*Y[k,2];j=y.argmin();out[i]=y[j];k=k[j]
            nn[i]=u[k]*N[k,0]+w[k]*N[k,1]+(1-u[k]-w[k])*N[k,2]
        return out,nn/np.linalg.norm(nn,axis=1)[:,None]
    def layer(s,name,shapes,by):
        vs=[];fs=[];base=0
        for g in shapes:
            for pg in(g.geoms if hasattr(g,'geoms') else [g]):
                if pg.area<.5:continue
                rings=[pg.exterior,*pg.interiors];P=[];E=[]
                for r in rings:
                    m=max(8,int(r.length/1.1));q=[r.interpolate(i/m,normalized=True).coords[0] for i in range(m)];b=len(P);P+=q;E+=[(b+i,b+(i+1)%m) for i in range(m)]
                poly=Polygon(P[:E[len(E)-1][0]+1] if len(rings)==1 else pg.exterior,[] if len(rings)==1 else pg.interiors)
                x0,y0,x1,y1=pg.bounds;inner=pg.buffer(-.8)
                for x in np.arange(x0,x1,2.2):
                    for y in np.arange(y0,y1,2.2):
                        if inner.contains(Point(x,y)):P.append((x,y))
                P=np.array(P);d=Delaunay(P).simplices;ok=[pg.buffer(.02).contains(Point(P[t].mean(0))) for t in d];d=d[ok]
                A=P[d];e1=A[:,1]-A[:,0];e2=A[:,2]-A[:,0];sg=e1[:,0]*e2[:,1]-e1[:,1]*e2[:,0];d=d[np.abs(sg)>1e-6];sg=sg[np.abs(sg)>1e-6];d[sg<0]=d[sg<0][:,::-1]
                y,nn=s.depth(P);S=np.stack([P[:,0],y,P[:,1]],1);top=S+nn*by;bot=S-nn*1.2;m=len(P)
                ed=defaultdict(int)
                for t in d:
                    for a,b in((0,1),(1,2),(2,0)):ed[(t[a],t[b])]+=1
                side=[(a,b) for a,b in ed if (b,a) not in ed]
                F=[*d,*(d[:,::-1]+m)]
                for a,b in side:F+=[[b,a,a+m],[b,a+m,b+m]]
                vs.append(np.concatenate([top,bot]));fs.append(np.array(F)+base);base+=2*m
        v=np.concatenate(vs);f=np.concatenate(fs);save(name,v,f)
    def strap(s,paths,wide,name):
        vs=[];fs=[];base=0
        for path in paths:
            p=np.array(path,float);u=np.linspace(0,len(p)-1,46);p=np.stack([np.interp(u,range(len(p)),p[:,i]) for i in range(3)],1)
            for _ in range(5):
                _,i=s.tree.query(p,k=12);q=s.p[i].mean(1);nn=s.pn[i].mean(1);nn/=np.linalg.norm(nn,axis=1)[:,None];p=q.copy()
                for _ in range(3):p[1:-1]=(p[:-2]+2*p[1:-1]+p[2:])/4
            t=np.gradient(p,axis=0);t/=np.linalg.norm(t,axis=1)[:,None];b=np.cross(t,nn);b/=np.linalg.norm(b,axis=1)[:,None]
            c=p+nn*1.4;R=[]
            for a in np.linspace(0,2*np.pi,12,endpoint=False):
                R.append(c+b*np.sign(np.cos(a))*abs(np.cos(a))**.5*wide/2+nn*np.sin(a)*1.7)
            R=np.array(R);m,L=R.shape[:2];v=[*R.reshape(-1,3),c[0],c[-1]];F=[]
            for i in range(m):
                j=(i+1)%m
                for k in range(L-1):F+=[[i*L+k,j*L+k,j*L+k+1],[i*L+k,j*L+k+1,i*L+k+1]]
                F+=[[j*L,i*L,m*L],[i*L+L-1,j*L+L-1,m*L+1]]
            v=np.array(v);F=np.array(F);tt=v[F];
            if np.einsum('ij,ij->i',tt[:,0]-c[0],np.cross(tt[:,1]-c[0],tt[:,2]-c[0])).sum()<0:F=F[:,::-1]
            vs.append(v);fs.append(F+base);base+=len(v)
        save(name,np.concatenate(vs),np.concatenate(fs))
def curve(pts,closed=True,n=14):
    p=np.array(pts,float);m=len(p);o=[]
    for i in range(m if closed else m-1):
        a,b,c,d=[p[(i+k)%m] if closed else p[min(max(i+k,0),m-1)] for k in(-1,0,1,2)]
        for t in np.linspace(0,1,n,endpoint=False):o.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    if not closed:o.append(p[-1])
    return np.array(o)
def blob(pts):return Polygon(curve(pts)).buffer(0)
def stroke(pts,w):      # a brush line whose width follows w
    c=curve(pts,False);u=np.linspace(0,len(w)-1,len(c));r=np.interp(u,range(len(w)),w)/2;t=np.gradient(c,axis=0);t/=np.linalg.norm(t,axis=1)[:,None];k=np.stack([-t[:,1],t[:,0]],1)
    return Polygon([*(c+k*r[:,None]),*(c-k*r[:,None])[::-1]]).buffer(0)
def oval(x,y,w,h):return sscale(Point(x,y).buffer(1,32),w/2,h/2)
def face(pre,sk,man):
    ex,ez=(61,-18) if man else (59,-18)
    W=blob([(-27,-7),(-19,9),(0,17.5),(19,13),(29,1),(20,-12),(2,-18),(-16,-15)] if man else [(-27,-5),(-20,13),(-3,23),(15,20),(28,5),(23,-13),(5,-22),(-15,-19)])
    ix=-1;iw,ih=(33,38) if man else (38,47)
    one={
     'eye_white':[W],
     'eye_shade':[W.difference(translate(W,0,-7 if man else -8))],
     'eye_iris':[oval(ix,0,iw,ih)&W],
     'eye_iris_mid':[oval(ix,-1,iw-6,ih-7)&W],
     'eye_iris_light':[(oval(ix,-ih*.17,iw-9,ih*.62)-oval(ix,ih*.22,iw,ih*.52))&W],
     'eye_iris_glow':[oval(ix,-ih*.30,iw*.46,ih*.17)&W],
     'eye_pupil':[oval(ix,1.5,iw*.36,ih*.42)&W],
     'lashes':[unary_union([stroke([(-29,-8),(-20,10.5),(0,19),(19,14.5),(31,1)],[1,3.4,4.8,5,1.5]),stroke([(12,-17),(21,-12),(28,-3)],[.6,1.4,1.2])])] if man else
              [unary_union([stroke([(-29,-7),(-21,14),(-3,25),(16,22),(31,5)],[1.5,5,7,8.5,5]),stroke([(22,17),(32,14),(39,17)],[7,4,.6]),stroke([(26,9),(35,5),(41,6)],[7,3.5,.6]),stroke([(6,-22),(18,-17.5),(26,-7),(30,5)],[.8,2,2.8,3])])],
     'eye_crease':[stroke([(-17,20),(0,26),(18,22.5)],[.6,1.6,.6])] if man else [stroke([(-16,25.5),(0,32.5),(19,29.5)],[.6,1.8,.6])],
     'brows':[stroke([(-29,25),(-8,33),(14,39.5),(33,36)],[7,8,6.5,1])] if man else [stroke([(-23,37),(-4,43.5),(14,43.5),(29,37)],[3.4,4.2,3.4,.8])],
     'blush':[oval(10,-41,34,13)] if not man else [oval(8,-38,30,9)]}
    order=list(one);
    for k,(nm,shapes) in enumerate(one.items()):
        both=[]
        for g in shapes:
            g=g.intersection(Polygon([(-ex+2,-99),(70,-99),(70,99),(-ex+2,99)]));both+=[translate(g,ex,ez),translate(sscale(g,-1,1,origin=(0,0)),-ex,ez)]
        by={'eye_white':.5,'eye_shade':.8,'eye_iris':1.1,'eye_iris_mid':1.4,'eye_iris_light':1.7,'eye_iris_glow':2.0,'eye_pupil':2.0,'lashes':2.4,'eye_crease':.6,'brows':.8,'blush':.4}[nm]
        sk.layer(pre+nm,both,by)
    g=[oval(6,8,10,12),oval(-9,-10,5.5,6)] if man else [oval(7,10,12,15),oval(-10,-12,6.5,7)]
    sk.layer(pre+'eye_glint',[translate(a&W.buffer(-1),s*ex,ez) for s in(1,-1) for a in g],2.8)
    mz=-108
    sk.layer(pre+'mouth',[stroke([(-22,mz+4),(-12,mz),(0,mz-1.5),(12,mz),(23,mz+5)],[1,2.4,2.8,2.4,1])] if man else [stroke([(-17,mz+4),(-8,mz),(0,mz-1),(8,mz),(17,mz+4)],[1,2.4,2.8,2.4,1])],.7)
    sk.layer(pre+'lip',[stroke([(-8,mz-11),(0,mz-12.5),(8,mz-11)],[.6,2.2,.6])],.5)
    P=lambda s,f,z,x:(s*x,-f,z)
    ch=-160 if man else -154
    sk.strap([[P(s,40,60,120),P(s,38,10,124),P(s,24,-40,112),P(s,18,-78,95)] for s in(1,-1)]+[[P(s,-78,40,120),P(s,-74,-10,118),P(s,-50,-50,100),P(s,18,-78,95)] for s in(1,-1)]+
      [[P(1,18,-78,95),P(1,45,-120,62),P(1,62,ch,24),P(-1,62,ch,0),P(-1,62,ch,24),P(-1,45,-120,62),P(-1,18,-78,95)]],9,pre+'helmet_straps')
for pre,path,eye,nose,man in(('',sys.argv[1],.7611,.12794,0),('man_',sys.argv[2],.7629,.14379,1)):
    v,f=head(path,eye,nose,150,.66 if man else .80);sk=Skin(v,f);save(pre+'head',v,f);face(pre,sk,man)
    print(pre or 'woman',len(f),v.min(0).round(),v.max(0).round())
