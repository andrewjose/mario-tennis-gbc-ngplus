# every sound call (rst 08 id) with its frame, v0.8 vs v0.9, same inputs
from pyboy import PyBoy
import shutil
def run(rom,save,n,gap,tail):
    shutil.copy(rom,'/tmp/x.gbc'); p=PyBoy('/tmp/x.gbc',window='null',cgb=True,sound_emulated=False,ram_file=open(save,'rb'))
    p.tick(600)
    for b in ('start','start','down'): p.button(b,4); p.tick(150)
    log=[]; f0=p.frame_count
    def h(_):
        sp=p.register_file.SP; a=p.memory[sp]|p.memory[sp+1]<<8
        log.append((p.frame_count-f0,p.memory[a]))
    p.hook_register(0,8,h,None)
    for i in range(n): p.button('select',4); p.tick(gap)
    if tail: p.button(tail,4)
    p.tick(120); p.stop(save=False); return log
d=0
for save in ('../in/full100.sav','../in/aj.sav'):
    for n in range(1,9):
        for gap in (5,6,8,14,30,60):
            for t in (None,'a','down'):
                a=run('build/Mario Tennis NG+ v0.8.gbc',save,n,gap,t); b=run('build/Mario Tennis NG+ v0.9.gbc',save,n,gap,t)
                if a!=b: d+=1; d<=12 and print(save[6:],n,gap,t,'\n ',a,'\n ',b)
print('sound logs differing:',d,'of',2*8*6*3)
