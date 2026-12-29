"""On-screen NG+ label test. usage (from the repo): python3 tools/test/label.py ROM OLD_ROM BASE_ROM SAVEDIR OUTDIR"""
from pyboy import PyBoy
from PIL import Image
import shutil,sys,os,io
sys.path.insert(0,'tools'); from mtsave import Save
rom,old,base,sd,out=sys.argv[1:6]; os.makedirs(out,exist_ok=True)
bad=0
def start(r,save):
    shutil.copy(r,'/tmp/l.gbc')
    p=PyBoy('/tmp/l.gbc',window='null',cgb=True,sound_emulated=False,ram_file=open(save,'rb') if isinstance(save,str) else io.BytesIO(save))
    p.tick(600); return p
def press(p,b,t=150): p.button(b,4); p.tick(t)
def row(p,y): return bytes(p.memory[0,0x9800+32*y:0x9814+32*y])
def label(p):
    r=row(p,15)
    return r[1:19].decode('ascii').rstrip() if r[0]==5 else None
def chk(name,got,exp,p=None):
    global bad
    ok=got==exp; bad+=not ok
    print('ok ' if ok else 'BAD',name,repr(got),'' if ok else 'expected %r'%exp)
    if p: p.screen.image.convert('RGB').save(f'{out}/{name}.png')
def edit(save,slot=0,cyc=None,mode=None):
    s=Save.load(save); m,_=s.tour_blocks(slot); b=bytearray(s.block(m))
    if cyc is not None: b[0x8a]=cyc
    if mode is not None: b[0x8b]=mode
    s.set_block(m,b); s.set_block(m+0x1b,bytearray(b)); s.fix(); assert not s.verify(); 
    s.save('/tmp/l.sav'); return open('/tmp/l.sav','rb').read()
F=sd+'/full100.sav'
STAD=bytes.fromhex('2d2e2f3031323232323b3b3232323231302f2e2d')
# 1. live label, normal finished file
p=start(rom,F); press(p,'start'); press(p,'start'); chk('01-exhibition-row',label(p),None,p)
press(p,'down'); chk('02-finished-file-no-ngplus',label(p),None,p); chk('row14',row(p,14),STAD)
L=['NG+? SELECT AGAIN','NG+1? STEPPED  AI+','NG+1? MAXED    AI+','NG+1? SHAPE  OG AI','NG+1? MAXED  OG AI','NG+ CANCELLED','NG+1? STEPPED  AI+']
for i,e in enumerate(L):
    press(p,'select',12); chk('fast-x%d'%(i+1),label(p),e)
    p.tick(60); chk('1%d-select-x%d'%(i+1,i+1),label(p),e,p)
press(p,'start'); chk('start-disarms',label(p),None); chk('row14 back',row(p,14),STAD)
press(p,'select');press(p,'select'); press(p,'right'); chk('move-disarms',label(p),None,None)
press(p,'left'); chk('back-on-file',label(p),None); p.stop(save=False)
# 2. arm + A: next screen, back, power cycle, each mode
A=['NG+1 STEPPED   AI+','NG+1 MAXED     AI+','NG+1 SHAPE   OG AI','NG+1 MAXED   OG AI']
for k in range(4):
    p=start(rom,F)
    for b in ('start','start','down'): press(p,b)
    for i in range(k+2): press(p,'select',30)
    press(p,'a',300); chk('2%d-after-A-x%d'%(k,k+2),label(p),A[k],p)
    press(p,'right'); chk('doubles',label(p),A[k])
    press(p,'b',300); chk('back-to-menu',label(p),A[k])
    m=p.memory; m[0]=10; ram=b''
    for bk in range(4): m[0x4000]=bk; ram+=bytes(m[0xa000:0xc000])
    m[0]=0; p.stop(save=False)
    p=start(rom,ram)
    for b in ('start','start','down'): press(p,b)
    chk('3%d-next-session-x%d'%(k,k+2),label(p),A[k],p)
    press(p,'down'); chk('row3',(label(p),row(p,14)),(None,STAD),p if k==0 else None); press(p,'up')
    press(p,'select'); press(p,'select'); chk('unfinished',label(p),'FINISH STORY FIRST',p if k==0 else None)
    for i in range(4): press(p,'select',30)
    chk('x6-active',label(p),A[k])
    press(p,'b',400); press(p,'start'); chk('via-title',label(p),None)
    press(p,'down'); chk('via-title2',label(p),A[k])
    press(p,'a',300); press(p,'a',900); p.screen.image.convert('RGB').save(f'{out}/4{k}-in-game.png'); p.stop(save=False)
# 3. big numbers
for cyc,mode,act,pend in ((9,0,'NG+9 STEPPED   AI+','NG+10? STEPPED AI+'),(10,2,'NG+10 SHAPE  OG AI','NG+11? STEPPED AI+'),(98,3,'NG+98 MAXED  OG AI','NG+99? STEPPED AI+'),(99,0,'NG+99 STEPPED  AI+','NG+100?STEPPED AI+'),(100,1,'NG+100 MAXED   AI+','NG+101?STEPPED AI+'),(255,2,'NG+255 SHAPE OG AI','NG+255?STEPPED AI+')):
    p=start(rom,edit(F,0,cyc,mode))
    for b in ('start','start','down'): press(p,b)
    chk('5-cycle%d'%cyc,label(p),act,p); press(p,'select'); press(p,'select'); chk('pend%d'%cyc,label(p),pend); p.stop(save=False)
# 4. exhibition with an NG+ file present; empty slot
s=edit(F,0,3,1); b=Save.load('/tmp/l.sav'); print('slots',[b.tour_used(i) for i in range(3)])
p=start(rom,s); q=start(old,s)
def same(n):
    a=p.screen.image.convert('RGB'); c=q.screen.image.convert('RGB'); chk('same-as-v0.8 '+n,a.tobytes()==c.tobytes(),True)
    if a.tobytes()!=c.tobytes(): w=Image.new('RGB',(324,144),'red'); w.paste(a,(0,0)); w.paste(c,(164,0)); w.save(f'{out}/diff-{n}.png')
n=0
for b in ('start','start','a','a','b','b','b','right','a','b','right','a','b'):
    press(p,b,200); press(q,b,200); n+=1; same('ex%d-%s'%(n,b)); chk('no label','NG+' in (label(p) or ''),False)
p.stop(save=False); q.stop(save=False)
# 5. non-NG+ files: every screen and every frame as v0.8, all four VRAM quarters too
for nm in ('aj.sav','full100.sav'):
    p=start(rom,sd+'/'+nm); q=start(old,sd+'/'+nm); nd=0; vd=0
    for b in ('start','start','down','right','right','right','down','right','right','right','up','a','right','b','down','a','b','up','a','a','a'):
        p.button(b,4); q.button(b,4)
        for i in range(200):
            p.tick(); q.tick(); nd+=p.screen.image.tobytes()!=q.screen.image.tobytes()
        vd+=any(bytes(p.memory[k,0x8000:0x9fff])!=bytes(q.memory[k,0x8000:0x9fff]) for k in (0,1))
    chk('frames differing '+nm,(nd,vd),(0,0)); p.stop(save=False); q.stop(save=False)
# 6. several files, new file, frame-by-frame against the old ROM on an NG+ file
s=Save.load(F); A1='NG+1 MAXED     AI+'
a=bytearray(s.block(0)); x=bytearray(s.block(1))
for slot,(c,m) in enumerate(((0,0),(2,2),(1,1))):
    b=bytearray(a); b[0x8a]=c; b[0x8b]=m; b[0x80+3]^=slot
    s.set_block(2*slot,b); s.set_block(2*slot+1,bytearray(x))
    for i in (0,1): s.set_block(2*slot+i+0x1b,bytearray(s.block(2*slot+i)))
s.fix(); s.save('/tmp/3.sav'); three=open('/tmp/3.sav','rb').read()
p=start(rom,three)
for b in ('start','start','down'): press(p,b)
chk('file1',label(p),None); press(p,'right'); chk('60-file2',label(p),'NG+2 SHAPE   OG AI',p); press(p,'right'); chk('61-file3',label(p),'NG+1 MAXED     AI+',p)
for i in range(3): press(p,'select',20)
chk('62-file3-arm',label(p),'NG+2? MAXED    AI+',p); press(p,'right'); chk('file1 again',label(p),None)
# 1.gone back to exhibition after an NG+ file was loaded into C800
p.stop(save=False); s=Save.load('/tmp/3.sav')  # the real file has unspent EXP, which opens the EXP screen first; an NG+ start clears it
p=start(rom,F)
for b in ('start','start','down','select','select','select'): press(p,b)
press(p,'a',300); chk('sub',label(p),A1); press(p,'b',300); press(p,'up'); press(p,'a',300); chk('63-exhibition after NG+','NG+' in (label(p) or ''),False,p); p.stop(save=False)
# new file in an empty slot while NG+ data is in C800
p=start(rom,edit(F,0,1,1))
for b in ('start','start','down','right'): press(p,b,300)
chk('empty slot',label(p),None,p); press(p,'a',300)
for i in range(40):
    if 'NG+' in (label(p) or ''): chk('creation',label(p),None,p)
    press(p,'a',60)
p.screen.image.convert('RGB').save(out+'/64-new-file.png'); chk('new file C88A',p.memory[0xc88a],0); p.stop(save=False)
# frame by frame on an NG+ file: above the box identical to v0.8, box area only whole states
sv=edit(F,0,1,0); p=start(rom,sv); q=start(old,sv); nd=0; vd=set(); seen={}; pal=0; trans=0; full=same_n=0
for b in ('start','start','down','select','select','select','select','select','select','start','right','left','down','up','a','right','left','b','down','up','b'):
    p.button(b,4); q.button(b,4)
    for i in range(150):
        p.tick(); q.tick(); A=p.screen.image.convert('RGB'); B=q.screen.image.convert('RGB')
        nd+=A.crop((0,0,160,112)).tobytes()!=B.crop((0,0,160,112)).tobytes()
        if not label(p) and not (label_prev:=globals().get('lp')): full+=A.tobytes()!=B.tobytes(); same_n+=1
        lp=label(p)
        k=A.crop((0,112,160,144)).tobytes()
        if k not in seen: seen[k]=[0,A.crop((0,112,160,144))]
        seen[k][0]+=1
    for bk in (0,1):
        P=bytes(p.memory[bk,0x8000:0x9fff]); Q=bytes(q.memory[bk,0x8000:0x9fff])
        vd|={(bk,hex(0x8000+i)) for i in range(0x1fff) if P[i]!=Q[i]}
print('frames differing above the box',nd,'; VRAM bytes ever differing',len(vd),min(vd),max(vd), {v[1][:-1] for v in vd}); bad+=nd>0
print('frames without a label:',same_n,'differing',full); bad+=full>0
print('distinct box pictures',len(seen),sorted(v[0] for v in seen.values()))
im=[v for v in seen.values()]; W=Image.new('RGB',(164*4,36*((len(im)+3)//4)),'red')
for i,(n,x) in enumerate(im): W.paste(x,((i%4)*164,(i//4)*36))
W.save(out+'/_box-states.png'); print('label test: bad',bad)
