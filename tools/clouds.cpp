// Bake sunlit cumulus. This runs on the artist's machine only.
// Orthographic strip spanning -1.12 to +1.88 radians, 1024 texels/radian.
// Output is RGB8 (coverage, integrated direct light, high cirrus).
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <vector>
using namespace std;

static float noise_table[128*128*128];
static float random_value(int x,int y,int z) {
    return noise_table[(x&127) + ((y&127)<<7) + ((z&127)<<14)];
}
static float ease(float x) {return x*x*(3-2*x);}
static float sat(float x) {return min(1.f,max(0.f,x));}
static float mix(float a,float b,float t) {return a+(b-a)*t;}
static float noise(float x,float y,float z) {
    int i=floorf(x),j=floorf(y),k=floorf(z);
    x=ease(x-i); y=ease(y-j); z=ease(z-k);
    auto slice=[&](int h){
        return mix(mix(random_value(i,j,h),random_value(i+1,j,h),x),
                   mix(random_value(i,j+1,h),random_value(i+1,j+1,h),x),y);
    };
    return mix(slice(k),slice(k+1),z);
}
constexpr int W=3072,H=448;
struct Cluster {int x,base,width,height;};
static const Cluster clouds[] = {
    {27,56,272,149},{413,102,231,173},{636,45,115,55},{1026,35,142,54},
    {1350,61,195,161},{1635,82,292,225},{2020,39,184,111},
    {2296,68,124,62},{2594,65,191,148},{2890,52,155,84}
};
struct Puff {float x,y,z,r;};
int main(){
    uint32_t state=171;
    auto rand01=[&](){state=1664525u*state+1013904223u;return (state>>8)/16777216.f;};
    for(float& s:noise_table)s=rand01()*2-1;
    vector<float> cover(W*H),lit(W*H);
    // Each cloud occupies a local grid. Illuminate from high behind
    // using the previous depth plane as the incoming transmittance.
    for(auto c:clouds){
        int w=2*c.width+188,h=c.base+c.height+84,ox=c.x-w/2;
        vector<float> mass(w*h),trans(w*h,1),next(w*h,1);
        vector<Puff> puffs;
        for(int i=0;i<88;i++){
            float u=2*rand01()-1, peak=(1-u*u);
            float r=c.height*(.067f+.28f*rand01())*(1-.38f*abs(u));
            float y=c.base+(.15f+.85f*rand01())*peak*peak*(c.height-r);
            puffs.push_back({w*.5f+c.width*u,y,rand01()*c.height*.63f,r});
        }
        float dx=(c.x<834?-1:1)*1.25f;
        for(int z=-c.height/2;z<c.height*1.12f;z+=2){
            fill(mass.begin(),mass.end(),-1.f);
            for(auto p:puffs){
                float dz=(z-p.z)/p.r,q=1-dz*dz;
                if(q<-.56f)continue;
                int a=max(0,int(p.x-p.r*1.72f)),b=min(w,int(p.x+p.r*1.72f));
                for(int y=max(0,int(p.y-p.r*1.25f));y<min(h,int(p.y+p.r*1.25f));y++){
                    float v=(y-p.y)/p.r,k=q-v*v;
                    if(k<-.56f)continue;
                    for(int x=a;x<b;x++){
                        float u=(x-p.x)/p.r*.74f;
                        float& m=mass[x+y*w];
                        m=max(m,k-u*u);
                    }
                }
            }
            for(int y=0;y<h-4;y++){
                for(int x=max(2,-ox);x<min(w-2,W-ox);x++){
                    int i=y*w+x, pixel=y*W+ox+x;
                    int j=i+w*3+int(dx);
                    float incoming=.5f*trans[j]+.25f*(trans[j-1]+trans[j+1]);
                    next[i]=incoming;
                    float m=mass[i];
                    if(m<-.55f)continue;
                    float f=0, scale=.031f;
                    for(float a:{.53f,.31f,.18f,.095f,.052f,.033f}){
                        f+=a*noise((ox+x)*scale,y*scale,z*scale);
                        scale*=2.08f;
                    }
                    float d=sat((m+f-.12f)*2.6f)*sat(.11f*(y-c.base+17)+f*.95f);
                    if(d<=0)continue;
                    float alpha=.33f*d;
                    next[i]=incoming*(1-.24f*d);
                    float scatter=.12f+.54f*sat((y-c.base+14.f)/c.height)+.11f*f;
                    float sun=.76f*sqrtf(incoming)+.12f*d;
                    lit[pixel]=mix(lit[pixel],min(1.f,scatter+sun),alpha);
                    cover[pixel]=mix(cover[pixel],1,alpha);
                }
            }
            trans.swap(next);
        }
    }
    for(int y=H-1;y>=0;y--)for(int x=0;x<W;x++){
        int i=x+y*W;
        float v=y+17*noise(x*.004f,y*.006f,7)+.035f*x;
        float haze=.47f+.34f*noise(x*.009f,v*.056f,31)+.17f*noise(x*.018f,v*.19f,9)+.09f*noise(x*.037f,v*.45f,37);
        for(float a:{cover[i],lit[i],haze})putchar(int(sat(a)*255+.5f));
    }
}
