// orthographic textured triangle rasteriser with z-buffer and supersampling: bakes plant geometry down to pictures
#include <math.h>
#include <stdlib.h>
#include <string.h>
// v: nv*[x,y,z, nx,ny,nz, u,v, r,g,b]  tri: nt*[a,b,c,mat]  tex list: RGBA float images
#ifdef _WIN32
__declspec(dllexport)
#endif
void bake(const float*v,const int*tri,int nt,const float**tex,const int*tw,const int*th,int W,int H,float x0,float y0,float x1,float y1,float cut,float*out /*W*H*8: rgb a n z*/){
  float sx=W/(x1-x0), sy=H/(y1-y0);
  for(int i=0;i<W*H;i++) out[i*8+7]=-1e9f;
  for(int t=0;t<nt;t++){
    const float*A=v+11*tri[t*4],*B=v+11*tri[t*4+1],*C=v+11*tri[t*4+2]; int m=tri[t*4+3];
    float ax=(A[0]-x0)*sx,ay=(y1-A[1])*sy,bx=(B[0]-x0)*sx,by=(y1-B[1])*sy,cx=(C[0]-x0)*sx,cy=(y1-C[1])*sy;
    float ar=(bx-ax)*(cy-ay)-(cx-ax)*(by-ay); if(fabsf(ar)<1e-9f) continue;
    int l=(int)floorf(fminf(ax,fminf(bx,cx))),r=(int)ceilf(fmaxf(ax,fmaxf(bx,cx))),u=(int)floorf(fminf(ay,fminf(by,cy))),d=(int)ceilf(fmaxf(ay,fmaxf(by,cy)));
    if(l<0)l=0; if(u<0)u=0; if(r>W-1)r=W-1; if(d>H-1)d=H-1;
    for(int y=u;y<=d;y++)for(int x=l;x<=r;x++){
      float px=x+.5f,py=y+.5f; float w0=((bx-px)*(cy-py)-(cx-px)*(by-py))/ar,w1=((cx-px)*(ay-py)-(ax-px)*(cy-py))/ar,w2=1-w0-w1;
      if(w0<0||w1<0||w2<0) continue; float z=w0*A[2]+w1*B[2]+w2*C[2]; float*o=out+(y*W+x)*8; if(z<=o[7]) continue;
      float q[11]; for(int k=3;k<11;k++) q[k]=w0*A[k]+w1*B[k]+w2*C[k];
      float cr=q[8],cg=q[9],cb=q[10];
      if(m>=0){ float uu=q[6]-floorf(q[6]),vv=q[7]-floorf(q[7]); int i=(int)(uu*tw[m]),j=(int)(vv*th[m]); if(i>=tw[m])i=tw[m]-1; if(j>=th[m])j=th[m]-1; const float*p=tex[m]+(j*tw[m]+i)*4; if(p[3]<cut) continue; cr*=p[0];cg*=p[1];cb*=p[2]; }
      float s=(w0*A[5]+w1*B[5]+w2*C[5])<0?-1:1; float n=sqrtf(q[3]*q[3]+q[4]*q[4]+q[5]*q[5])+1e-9f;
      o[0]=cr;o[1]=cg;o[2]=cb;o[3]=1;o[4]=s*q[3]/n;o[5]=s*q[4]/n;o[6]=s*q[5]/n;o[7]=z;
    }
  }
}
