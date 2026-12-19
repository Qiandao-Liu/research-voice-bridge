"""Run from teaser/ on macOS. See README for dependencies."""
from math import pi, sin, cos, exp
from functools import lru_cache
import subprocess as sp
import sys
import numpy as np
import skia as sk
import soundfile as sf

FPS, W, H, END = 24, 1920, 1080, 26.5
starts = [0,6,9.5,13,17.5,21.5]
ink, blue, paper, orange, peach, light = '141932','2448F6','F8F6EE','FF622F','FFBE91','DCE3FF'
R=48000
music=np.zeros(int(END*R))
voice=np.zeros_like(music)
def tone(t,f,d,a,decay):
    x=np.arange(int(d*R))/R
    sound=a*(np.sin(2*pi*f*x)+.17*np.sin(4*pi*f*x))*np.exp(-decay*x)*np.minimum(1,x*65)*np.minimum(1,(d-x)*18)
    j=int(t*R)
    music[j:j+len(x)]+=sound[:len(music)-j]
for i,t0 in enumerate(starts):
    s,r=sf.read(f'audio/{i}.wav')
    assert r==24000
    j=int((t0+.34)*R)
    voice[j:j+2*len(s)]=np.repeat(s,2)*.76/max(abs(s))
    tone(t0+.04, 440 if i in [1,3] else 660, .55,.034,7)
    tone(t0+.16, 660 if i in [1,3] else 880, .62,.03,7)
for b in range(13):
    chord=[[50,57,61,64,69],[45,52,59,61,64],[47,54,57,62,66],[43,50,57,59,62]][b%4]
    for k,n in enumerate(chord):
        tone(b*2+k*.06,440*2**((n-69)/12),2.4,.025 if k else .045,1.7)
    for k in [0.75,1.5]:
        tone(b*2+k,440*2**((chord[2 if k<1 else 3]-57)/12),.48,.013,6)
for k in range(3):tone(16.5+k*.2,554*2**(k/6),.52,.046,7)
sf.write('/tmp/voice-bridge-mix.wav',music+voice,R)
surface=sk.Surface(W,H)
c=surface.getCanvas()
def color(h):return int('ff'+h,16)
def paint(h,w=0):
    p=sk.Paint(Color=color(h),AntiAlias=True)
    if w:
        p.setStyle(sk.Paint.kStroke_Style)
        p.setStrokeWidth(w)
        p.setStrokeCap(sk.Paint.kRound_Cap)
        p.setStrokeJoin(sk.Paint.kRound_Join)
    return p
def oval(x,y,a,b,h,w=0):c.drawOval(sk.Rect.MakeLTRB(x-a,y-b,x+a,y+b),paint(h,w))
def dot(x,y,r,h,w=0):oval(x,y,r,r,h,w)
def line(x,y,u,v,h,w):c.drawLine(x,y,u,v,paint(h,w))
def rect(x,y,a,b,r,h,w=0):c.drawRoundRect(sk.Rect.MakeXYWH(x,y,a,b),r,r,paint(h,w))
def path(h,start,*seq,w=0):
    p=sk.Path().moveTo(*start)
    for s in seq:
        {2:p.lineTo,4:p.quadTo,6:p.cubicTo}[len(s)](*s)
    c.drawPath(p,paint(h,w))
@lru_cache(None)
def face(k):
    f,i=[('HelveticaNeue.ttc',1),('HelveticaNeue.ttc',0),('Menlo.ttc',1),('NewYorkItalic.ttf',0)][k]
    return sk.Typeface.MakeFromName(['Helvetica Neue','Helvetica Neue','Menlo','New York'][k],sk.FontStyle.Bold() if i else sk.FontStyle.Normal())
def text(s,x,y,size,h,k=0,center=False):
    f=sk.Font(face(k),size)
    f.setSubpixel(True)
    if center:x-=f.measureText(s)/2
    c.drawString(s,x,y,f,paint(h))
def ease(x):return 1-(1-min(1,max(0,x)))**3
def star(x,y,r,h):
    c.save();c.translate(x,y);c.rotate(8*sin(t*1.8))
    path(h,(0,-r),(1,-3, r,0),(2,3,0,r),(-2,3,-r,0),(-1,-3,0,-r))
    c.restore()
def wave(x,y,h,n=17,scale=1):
    j=int(t*R)
    vol=min(1,np.sqrt(np.mean(voice[j:j+1700]**2))*10)
    for i in range(n):
        d=i-(n-1)/2
        a=scale*(4+(10+vol*38)*(.54+.46*sin(i*1.2+t*10))*exp(-d*d/(n*n*.1)))
        line(x+d*16*scale,y-a,x+d*16*scale,y+a,h,8*scale)
def logo(x,y,h):
    for i,a in enumerate([5,14,21,14,5]):line(x+i*10,y-a,x+i*10,y+a,h,6)
def portrait():
    # Coffee, headphones and a moving skyline
    c.save()
    c.translate(1195,466)
    dot(0,0,312,light)
    c.save()
    c.clipPath(sk.Path().addCircle(0,0,312),doAntiAlias=True)
    dot(174,-132,80,orange)
    for j in range(12):
        x=(j*95-t*19)%1140-480
        y=26+45*sin(j*32)
        rect(x,y,91,400,2,'B4C3FF')
        for u in range(3):
            for v in range(4):rect(x+14+u*25,y+19+v*32,11,17,0,light)
    c.translate(-22,8*sin(4*t))
    # Hair and profile
    dot(-159,-132,75,ink)
    dot(-200,-95,62,ink)
    oval(-59,-90,132,141,ink)
    path(peach,(-88,-80),(-7,-204,55,-169),(84,-143,89,-77),(115,-37),(92,-32),(88,41,48,41),(6,40),(3,95),(-120,81),(-98,-53))
    path(ink,(-164,-81),(-153,-230,-24,-224),(46,-224,98,-168,64,-144),(18,-147,-20,-120,-42,-62),(-85,6))
    line(44,-96,65,-100,ink,6)
    oval(62,-75,5,8 if t%3.4>.14 else 1,ink)
    path(ink,(61,-8),(73,2,88,-7),w=4)
    oval(34,-43,19,9,'F69171')
    path(blue,(-293,356),(-287,130,-181,73),(-127,31,1,61),(124,93,153,296),(155,371))
    path(blue,(-149,105),(-235,33,-185,7),(-97,-14,11,58),(40,88,29,112))
    path(ink,(-185,56),(-103,67,-51,131),w=5)
    line(25,97,42,186,paper,5)
    path(paper,(-130,-83),(-147,-251,-4,-243),(42,-238,60,-201),w=15)
    oval(-112,-62,47,61,paper)
    oval(-115,-62,34,48,blue)
    logo(-134,-61,paper)
    # Bent arm, coffee and handle
    c.translate(0,6*sin(t*3))
    rect(206,97,64,57,25,ink,12)
    path(paper,(127,73),(228,73),(220,169),(208,183,152,183),(137,177,127,73))
    oval(178,74,51,10,ink)
    for j in range(2):
        x=170+j*23
        path(paper,(x,49),(x+18,26,x-19,19,x+4,3+9*sin(t*3+j)),w=5)
    path(peach,(66,238),(118,136),(147,106,167,118),(191,122,190,145),(182,180,152,193),(128,246))
    line(165,134,190,140,ink,3)
    path(blue,(-144,206),(-64,142,37,229),(102,161),(178,223),(110,344),(-95,360))
    path(ink,(-151,181),(-67,150,29,215),(96,159),(165,213),w=5)
    c.restore()
    star(275,-210,41,blue);star(-252,202,32,orange)
    c.restore()
def data():
    c.save();c.translate(1190,455)
    # Two populations converge into the overlapping region
    z=ease((local-.25)/1.45) if idx==2 else 1
    d=172-52*z
    for k in [-1,1]:
        x=k*d
        dot(x,0,183,blue if k<0 else ink,5)
        text('TRAIN' if k<0 else 'TEST',k*188,-219,25,ink,2,True)
        for j in range(12):
            a=j*2.4+.06*t*k
            px=x+k*64+cos(a)*(26+6*j)
            py=sin(a)*(26+6*j)
            dot(px,py,10,blue if k<0 else ink)
    for j in range(3):
        y=(j-1)*73
        if idx==4:
            dot(0,y,16,orange);dot(0,y,23+4*sin(t*4+j),orange,2)
        else: dot(0,y,7,orange,3)
    if idx==4:text('3 SHARED SAMPLES',0,254,25,ink,2,True)
    else:text('OVERLAP?',0,254,25,ink,2,True)
    c.restore()
def computer():
    c.save();c.translate(1190,450+7*sin(t*2.5))
    rect(-249,-187,498,339,25,ink)
    rect(-234,-172,468,306,14,paper)
    rect(-307,144,614,31,16,ink)
    rect(-61,144,122,10,5,paper)
    text('SPLIT CHECK',0,-98,25,ink,2,True)
    for i in range(10):
        x=-171+38*i
        rect(x,-38,26,72,9,light)
        h=ease((local-.25-i*.29)/.4)
        if h:rect(x,34-h*72,26,72*h,9,blue)
    text('RUNNING' if local<3.45 else 'COMPLETE',0,92,21,blue,2,True)
    star(-267,-199,41,orange);star(279,-143,28,ink)
    c.restore()
def frame(time):
    global t,idx,local
    t=time;idx=max(i for i,s in enumerate(starts) if t>=s);local=t-starts[idx]
    dark=idx==5
    bg=blue if dark else paper
    c.clear(color(bg));c.save();c.scale(W/1600,H/900)
    if dark:
        wave(800,239,paper,23,1.18)
        text('Research Voice Bridge',800,427,114,paper,0,True)
        text('Talk it through. Put Codex to work.',800,525,54,paper,1,True)
        text('OPEN SOURCE   /   VS CODE   /   APPLE SILICON MAC',800,695,25,paper,2,True)
        text('github.com/Qiandao-Liu/research-voice-bridge',800,775,26,paper,2,True)
    else:
        logo(79,74,blue)
        text('Research Voice Bridge',143,85,32,ink)
        text('VS CODE   /   macOS',1521-sk.Font(face(2),23).measureText('VS CODE   /   macOS'),83,23,ink,2)
        line(80,132,1520,132,ink,2)
        if idx in [0,1]:portrait()
        elif idx==3:computer()
        else:data()
        block=[
            ['Talk research','with Codex.'],
            ['Why is our test','accuracy so high?'],
            ['Maybe training','samples leaked','into the test set.'],
            ['Run a smoke test.','Check for overlap.'],
            ['Three matches.','Let’s fix the split','and test again.']][idx]
        label=['HANDS-FREE','YOU','CODEX','YOU','CODEX'][idx]
        accent=blue if idx in [0,2,4] else ink
        wave(141,249,accent,11,.76)
        text(label,223,258,26,accent,2)
        size=[104,84,84,81,85][idx]
        for i,s in enumerate(block):
            y=405+i*(size+7)+20*(1-ease((local-i*.09)/.38))
            text(s,76,y,size,blue if i==0 and idx in [0,4] else ink)
        if idx==0:
            text('Choose a top reasoning model.',80,616,42,ink,1)
            text('Then ask your agent to run a test.',80,675,42,ink,1)
        text('AIRPODS  +  A NEARBY MAC' if idx==0 else 'ILLUSTRATIVE CONVERSATION',80,824,22,ink,2)
        line(946,816,1518,816,'D4D5DE',5);line(946,816,946+572*t/21.5,816,blue,5)
    c.restore()
    return surface.makeImageSnapshot()
if 'check' in sys.argv:
    from PIL import Image
    sheet=Image.new('RGB',(1200,1014))
    for i,s in enumerate(starts):
        sheet.paste(Image.fromarray(frame(s+2).toarray(colorType=sk.ColorType.kRGBA_8888_ColorType)).resize((600,338)),(i%2*600,i//2*338))
    sheet.save('/tmp/teaser-check.jpg',quality=94)
else:
    with sp.Popen(['ffmpeg','-loglevel','error','-y','-f','rawvideo','-pix_fmt','rgba','-s','1920x1080','-r',str(FPS),'-i','-','-i','/tmp/voice-bridge-mix.wav','-c:v','libx264','-crf','17','-pix_fmt','yuv420p','-af','loudnorm=I=-16:TP=-1.5:LRA=8','-ar','48000','-c:a','aac','-b:a','160k','-movflags','+faststart','research-voice-bridge.mp4'],stdin=sp.PIPE) as p:
        for i in range(int(FPS*END)):p.stdin.write(frame(i/FPS).tobytes())
    if p.returncode:sys.exit(p.returncode)
