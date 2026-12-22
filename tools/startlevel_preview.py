import os, sys
from PIL import Image, ImageDraw
import re
# Draws the layout in maps/trail.txt as a picture: python3 tools/startlevel_preview.py [out.png]
txt=open(os.path.join(os.path.dirname(__file__),'..','maps','trail.txt')).read()
lay=txt.split('\nlayout\n')[1].split()
S=14
COL={'F':(30,58,36),'.':(140,166,96),'V':(80,40,50),'T':(26,92,40),'W':(120,118,126),'~':(60,110,190),'=':(150,110,60),
     'a':(140,166,96),'s':(140,166,96),'K':(140,166,96),'C':(140,166,96),'f':(140,166,96)}
im=Image.new('RGB',(len(lay[0])*S,len(lay)*S))
d=ImageDraw.Draw(im)
for r,row in enumerate(lay):
    for c,ch in enumerate(row):
        d.rectangle([c*S,r*S,c*S+S-1,r*S+S-1],fill=COL.get(ch,(255,0,255)))
        if ch=='a': d.ellipse([c*S+2,r*S+3,c*S+S-3,r*S+S-2],fill=(90,220,70))
        if ch=='s': d.ellipse([c*S+2,r*S+3,c*S+S-3,r*S+S-2],fill=(230,230,60))
        if ch=='K': d.ellipse([c*S-3,r*S-3,c*S+S+3,r*S+S+3],fill=(220,60,60))
        if ch=='C': d.rectangle([c*S+2,r*S+3,c*S+S-3,r*S+S-3],fill=(255,200,40))
        if ch=='f': d.ellipse([c*S+1,r*S+1,c*S+S-2,r*S+S-2],fill=(255,120,20))
for c in range(0,len(lay[0]),10): d.text((c*S+2,1),str(c),fill=(255,255,255))
im.save(sys.argv[1] if len(sys.argv)>1 else 'startlevel.png')
