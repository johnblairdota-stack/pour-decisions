"""assets/looks/brush.png: tiling brush strokes for the Painted look. R broad strokes, G short strokes, B bristle lines"""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
N=512; rng=np.random.default_rng(7)
def noise(s,seed):
    r=np.random.default_rng(seed).standard_normal((N,N)); g=gaussian_filter(r,s,mode='wrap'); return g/g.std()
def strokes(nx,ny,warp,ang,seed):
    """each stroke one flat value, long in one direction, its edges wandering, tiling both ways"""
    r=np.random.default_rng(seed); y,x=np.mgrid[0:N,0:N].astype(np.float32)/N
    x=x+warp*noise(26,seed+1)+warp*.35*noise(7,seed+3); y=y+warp*noise(26,seed+2)+warp*.35*noise(7,seed+4)
    best=np.full((N,N),1e9,np.float32); val=np.zeros((N,N),np.float32); ca,sa=np.cos(ang),np.sin(ang)
    for j in range(ny):
        for i in range(nx):
            px=(i+r.random())/nx; py=(j+r.random())/ny; v=r.random()
            dx=x-px; dy=y-py; dx-=np.round(dx); dy-=np.round(dy); a=(dx*ca+dy*sa)*nx*.55; b=(-dx*sa+dy*ca)*nx*1.5; d=a*a+b*b
            m=d<best; best[m]=d[m]; val[m]=v
    return val
A=strokes(7,7,.016,.45,1); B=strokes(17,17,.008,.75,20)
y,x=np.mgrid[0:N,0:N]; br=noise(1.0,50); br=gaussian_filter(br,(0.6,9),mode='wrap'); br=(br-br.min())/(br.max()-br.min())
A=gaussian_filter(A,.7,mode='wrap'); B=gaussian_filter(B,.6,mode='wrap')
Image.fromarray((np.dstack([A,B,br])*255).astype(np.uint8)).save('assets/looks/brush.png')
