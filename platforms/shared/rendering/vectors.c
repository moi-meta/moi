// Stroke a centerline with one connected mesh, so adjacent segments don't
// accumulate opacity at each joint. Public coordinates are logical pixels.
#include "rendering/geometry.h"
#include <math.h>

typedef SDL_FPoint Point;
static Point add(Point a, Point b) { return (Point){a.x+b.x,a.y+b.y}; }
static Point sub(Point a, Point b) { return (Point){a.x-b.x,a.y-b.y}; }
static Point mul(Point a, float s) { return (Point){a.x*s,a.y*s}; }
static float dot(Point a, Point b) { return a.x*b.x+a.y*b.y; }
static Point normal(Point d) { return (Point){d.y,-d.x}; }
static float length(Point d) { return hypotf(d.x,d.y); }
static Point unit(Point d) {
    float size = length(d);
    return size > 1e-8f ? mul(d,1/size) : (Point){0,0};
}
static Point polar(float angle) { return (Point){cosf(angle),sinf(angle)}; }

// Maximum 0.18 physical pixel sagitta until the bounded segment budget.
static int divisions(double radius, double angle, int limit) {
    double step = radius > 0.18 ? 2*acos(1-0.18/radius) : SDL_PI_D/2;
    return (int)SDL_clamp(ceil(fabs(angle)/SDL_min(step,SDL_PI_D/2)),1,limit);
}
static double scale_bound(const MoiPaint *p, double sx, double sy) {
    // Largest singular value, including rotated and nonuniform scales.
    double a=p->a*sx, b=p->b*sy, c=p->c*sx, d=p->d*sy;
    return (hypot(a+d,b-c)+hypot(a-d,b+c))/2;
}

typedef struct {
    SDL_Vertex *v;
    int *next, *indices;
    int n, count, left, right;
} Mesh;
static int vertex(Mesh *m, Point p) {
    int i=m->n++;
    m->v[i].position=p;
    m->v[i].tex_coord=(Point){0,0};
    m->next[i]=i;
    return i;
}
static void triangle(Mesh *m, int a, int b, int c) {
    int *out=m->indices+m->count;
    out[0]=a; out[1]=b; out[2]=c;
    m->count+=3;
}
// The outer and inner contours keep separate links on closed loops.
static void connect(Mesh *m, int l, int r) {
    if (m->left>=0) {
        if (l!=m->left) {
            triangle(m,m->left,l,m->right);
            m->next[m->left]=l;
        }
        if (r!=m->right) {
            triangle(m,l,r,m->right);
            m->next[r]=m->right;
        }
    }
    m->left=l; m->right=r;
}
static void section(Mesh *m, Point l, Point r) {
    int i=vertex(m,l), j=vertex(m,r);
    connect(m,i,j);
}
static void cap(Mesh *m, Point center, int a, int b, float r, int steps) {
    Point n=sub(m->v[a].position,center);
    float start=atan2f(n.y,n.x);
    int prev=a;
    for (int i=1;i<steps;i++) {
        int j=vertex(m,add(center,mul(polar(start+SDL_PI_F*i/steps),r)));
        if (i>1) triangle(m,a,prev,j);
        m->next[prev]=j;
        prev=j;
    }
    if (prev!=a) triangle(m,a,prev,b);
    m->next[prev]=b;
}

static void joint(Mesh *m, Point center, Point before, Point after, float r, double scale, int join) {
    Point d=sub(center,before), e=sub(after,center);
    Point u=normal(unit(d)), v=normal(unit(e));
    float product=SDL_clamp(dot(u,v),-1.f,1.f);
    float turn=u.x*v.y-u.y*v.x;
    Point direction=unit(add(u,v));
    float factor=1/SDL_max(0.001f,dot(direction,v));
    // Keep inside corners on their segments, even at a tight hairpin.
    float limit=SDL_min(length(d),length(e))*.5f;
    float reach=r*sqrtf(SDL_max(0.f,factor*factor-1));
    Point offset=mul(direction,r*factor);
    if ((join==2 && factor<=4 && reach<=limit) || (product>.998f && reach<=limit)) {
        section(m,add(center,offset),sub(center,offset));
        return;
    }
    float sign=turn<0 ? -1.f : 1.f;
    float angle=atan2f(turn,product);
    float start=atan2f(u.y,u.x);
    int steps=join==0 ? divisions(r*scale,angle,24) : 1;
    int inner=vertex(m,sub(center,mul(offset,sign*SDL_min(1.f,limit/SDL_max(.00001f,reach)))));
    for (int i=0;i<=steps;i++) {
        Point axis=i==0 ? u : i==steps ? v : polar(start+angle*i/steps);
        int outer=vertex(m,add(center,mul(axis,sign*r)));
        if (sign>0) connect(m,outer,inner);
        else connect(m,inner,outer);
    }
}

// Input stores centerline points, or one circular arc, or four cubic controls.
// Use the second derivative bound to select cubic intervals independently
// of animation time. The error of a chord is at most max|B''| * dt^2 / 8.
static int flatten(Point *points, const double *data, int count, int kind,
                   double scale, bool *closed) {
    if (kind==1) {
        Point center={(float)data[0],(float)data[1]};
        double radius=data[2], start=data[3], span=data[4]-start;
        if (!span) return 0;
        *closed=fabs(span)>=2*SDL_PI_D-1e-10;
        if (*closed) span=copysign(2*SDL_PI_D,span);
        int steps=divisions(radius*scale,span,1024);
        int n=steps+(*closed ? 0 : 1);
        for (int i=0;i<n;++i) {
            double angle=start+span*i/steps;
            points[i]=add(center,(Point){(float)(radius*cos(angle)),(float)(radius*sin(angle))});
        }
        return n;
    }
    if (kind==2) {
        double d=0;
        for (int i=0;i<=2;i+=2)
            d=SDL_max(d,hypot(data[i]-2*data[i+2]+data[i+4],data[i+1]-2*data[i+3]+data[i+5]));
        int steps=(int)SDL_clamp(ceil(sqrt(6*d*scale/(8*.18))),1,1024);
        for (int i=0;i<=steps;i++) {
            double t=(double)i/steps,s=1-t;
            double x=s*s*s*data[0]+3*s*s*t*data[2]+3*s*t*t*data[4]+t*t*t*data[6];
            double y=s*s*s*data[1]+3*s*s*t*data[3]+3*s*t*t*data[5]+t*t*t*data[7];
            points[i]=(Point){(float)x,(float)y};
        }
        return steps+1;
    }
    for (int i=0;i<count;i++) points[i]=(Point){(float)data[2*i],(float)data[2*i+1]};
    return count;
}

static Point device(const MoiPaint *p, Point delta, float sx, float sy) {
    return (Point){(float)(sx*(p->a*delta.x+p->c*delta.y)),
                   (float)(sy*(p->b*delta.x+p->d*delta.y))};
}

// Extrude only boundary edges. Compute normals in output pixels, including
// reflection, and transform their offsets back to the original local plane.
// Use the second vertex bank for offsets until every normal has been read.
int moi_fringe(const MoiPaint *p, SDL_Vertex *v, int n, const int *next,
               int *indices, int count, float sx, float sy, float width) {
    double det=p->a*p->d-p->b*p->c;
    if (p->blend==3 || fabs(det)<1e-10 || sx<=0 || sy<=0) return count;
    float sign=det<0 ? -1.f : 1.f;
    for (int i=0;i<n;++i) {
        int j=next[i], k=next[j];
        Point incoming=device(p,sub(v[j].position,v[i].position),sx,sy);
        Point outgoing=device(p,sub(v[k].position,v[j].position),sx,sy);
        Point a=unit(normal(incoming)), b=unit(normal(outgoing));
        Point m=unit(add(a,b));
        float d=sign/SDL_max(.5f,dot(m,b));
        double x=m.x*d/sx, y=m.y*d/sy;
        v[n+j].position=(Point){(float)((p->d*x-p->c*y)/det),(float)((p->a*y-p->b*x)/det)};
    }
    for (int i=0;i<n;++i) {
        int j=next[i];
        Point delta=v[n+i].position;
        v[n+i]=v[i];
        // Limit the inset on thin strokes. Reduce opacity below a pixel.
        float coverage=width>0 ? SDL_min(1.f,width) : 1.f;
        float inset=width>0 ? SDL_min(.55f,.49f*width) : .5f;
        v[n+i].position=add(v[i].position,mul(delta,1.1f-inset));
        v[n+i].color.a=0;
        v[i].position=sub(v[i].position,mul(delta,inset));
        v[i].color.a*=coverage;
        indices[count++]=i; indices[count++]=j; indices[count++]=n+j;
        indices[count++]=i; indices[count++]=n+j; indices[count++]=n+i;
    }
    return count;
}

int moi_stroke(const MoiPaint *p, const double *data, int count,
               int a, int b, int axis, const double *stops) {
    int kind=(int)data[0], end=(int)data[2], join=(int)data[3];
    float width=(float)data[1], r=width*.5f;
    bool closed=data[4]!=0;
    // A wrapping dash may add two cap points to the 512 input vertices.
    if (kind<0 || kind>2 || count<2 || count>514 || !(r>0))
        return SDL_SetError("Invalid stroke");
    float sx=1,sy=1;
    moi_vector_scale(&sx,&sy);
    double scale=scale_bound(p,sx,sy);
    if (scale<=0) return 1;
    Point points[1025];
    int total=flatten(points,data+5,count,kind,scale,&closed);
    int n=0;
    for (int i=0;i<total;i++)
        if (!n || length(sub(points[n-1],points[i]))>1e-6f) points[n++]=points[i];
    if (closed && n>1 && length(sub(points[n-1],points[0]))<=1e-6f) --n;
    if (n<2) return 1;
    if (n==2) closed=false;
    int steps=divisions(r*scale,SDL_PI_D,64);
    // Each joint adds one inside vertex and at most 25 outside vertices.
    // Two midpoint vertices close a loop, and each open end adds <=63.
    int capacity=n*(join==0 ? SDL_min(24,steps+1)+2 : 3)+2+2*steps;
    Mesh mesh={0}, *m=&mesh;
    m->left=m->right=-1;
    m->v=SDL_malloc(sizeof(SDL_Vertex)*2*capacity);
    m->next=SDL_malloc(sizeof(int)*capacity);
    m->indices=SDL_malloc(sizeof(int)*9*capacity);
    int ok=0;
    if (!m->v || !m->next || !m->indices) {
        SDL_SetError("Out of stroke memory");
        goto done;
    }
    Point start=points[0], finish=points[n-1];
    Point tangent=unit(sub(start,closed ? finish : points[1]));
    if (closed) start=mul(add(start,finish),.5f);
    else {
        tangent=mul(tangent,-1);
        if (end==2) start=sub(start,mul(tangent,r));
    }
    Point offset=mul(normal(tangent),r);
    section(m,add(start,offset),sub(start,offset));
    for (int i=closed ? 0 : 1;i<(closed ? n : n-1);i++)
        joint(m,points[i],points[(i+n-1)%n],points[(i+1)%n],r,scale,join);
    if (closed) connect(m,0,1);
    else {
        tangent=unit(sub(finish,points[n-2]));
        offset=mul(normal(tangent),r);
        if (end==2) finish=add(finish,mul(tangent,r));
        section(m,add(finish,offset),sub(finish,offset));
        if (end==0) {
            cap(m,start,1,0,r,steps);
            cap(m,finish,m->left,m->right,r,steps);
        } else {
            m->next[1]=0;
            m->next[m->left]=m->right;
        }
    }
    ok=moi_vector_finish(p,m->v,m->n,m->next,m->indices,m->count,(float)(width*scale),a,b,axis,stops);
done:
    SDL_free(m->v);
    SDL_free(m->next);
    SDL_free(m->indices);
    return ok;
}
