import sys, subprocess
from shapes import NAMES
def svg(i, c='#e9e4f2'):
    p=lambda s,z: 'M'+'L'.join(f'{x:.2f} {y:.2f}' for x,y in s)+('Z' if z else '')
    o=''.join(f'<path d="{p(f,True)}" fill="{c}" stroke="{c}" stroke-width="1" stroke-linejoin="round"/>' for f in i.fills)
    return o+''.join(f'<path d="{p(s,z)}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>' for s,z,w in i.strokes)
seen={}; 
for n,i in NAMES.items():
    k=svg(i)
    if k not in seen: seen[k]=n
its=[(n,k) for k,n in seen.items()]; print(len(its))
C=14; W=76; H=74
for part in range(2):
    sub=its[part*len(its)//2:(part+1)*len(its)//2]
    R=(len(sub)+C-1)//C
    s=f'<svg xmlns="http://www.w3.org/2000/svg" width="{C*W}" height="{R*H}"><rect width="100%" height="100%" fill="#15121b"/>'
    for j,(n,k) in enumerate(sub):
        x,y=j%C*W,j//C*H
        s+=f'<g transform="translate({x+18},{y+8}) scale(1.67)">{k}</g><text x="{x+W/2}" y="{y+64}" font-size="8.5" font-family="sans-serif" fill="#9a93a8" text-anchor="middle">{n[:16]}</text>'
    open(f'/tmp/sheet{part}.svg','w').write(s+'</svg>'); subprocess.run(['rsvg-convert','-z','1.6',f'/tmp/sheet{part}.svg','-o',f'/tmp/sheet{part}.png'],check=True)
