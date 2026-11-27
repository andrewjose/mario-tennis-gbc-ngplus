# expmatch.py ROM STATE CYC AI OUTCOME TAG
# Copied from the self-playtest of v0.3 (2026-11-26). Needs PyBoy 2.x and a save state parked at a
# "play a ranking match? Yes/No" prompt. Example: python3 -I expmatch.py ngplus.gbc jc5.state 5 1 win W5
# outcome 'win': hook 08:5C14 (point award) and force point winner C8EB=+1 (player side).
# Plays a story ranking match with score steering until the orange "Calculating EXP Pts" screen,
# then stops input and screenshots the EXP tally; logs opponent/AI bytes seen in-match.
import sys, random
from pyboy import PyBoy
rom,state,cyc,ai,outcome,tag=sys.argv[1:7]
random.seed(7)
pb=PyBoy(rom,window='null',sound_emulated=False); pb.set_emulation_speed(0)
pb.load_state(open(state,'rb'))
pb.memory[0xC88A]=int(cyc); pb.memory[0xC88B]=int(ai)
for kv in (sys.argv[7].split(',') if len(sys.argv)>7 and sys.argv[7] else []):
    k,v=kv.split('='); pb.memory[int(k,16)]=int(v,16)
WIN=(outcome=='win')
def force(ctx):
    if pb.memory[0xC8EB]: pb.memory[0xC8EB]=1
if WIN: pb.hook_register(8,0x5C14,force,None)
pb.button_press('a'); pb.tick(6,False); pb.button_release('a'); pb.tick(400,False)
mine,theirs=(0xC8E2,0xC8E4),(0xC8E3,0xC8E5)
w_g,w_p=(theirs if outcome=='lose' else mine); l_g,l_p=(mine if outcome=='lose' else theirs)
def orange():
    pb.tick(1,True); return pb.screen.image.convert('RGB').getpixel((4,4))==(248,80,0)
f=0; shot=0
while f<30000:
    if not WIN:
        pb.memory[w_g]=max(pb.memory[w_g],5)
        if pb.memory[w_p]<3: pb.memory[w_p]=3
        pb.memory[l_p]=0
    b=random.choice(['a','b','left','right','up','down',None,None])
    if b: pb.button_press(b)
    pb.tick(10,False); f+=10
    if b: pb.button_release(b)
    if f==1500:
        pb.tick(1,True); pb.screen.image.save('%s_match.png'%tag)
        d=bytes(pb.memory[0xC000:0xD000])
        for bk in range(1,8): d+=bytes(pb.memory[bk,0xD000:0xDFFF])+bytes([pb.memory[bk,0xDFFF]])
        open(tag+'.wram','wb').write(d)
    if f>1000 and orange(): break
print(tag,'EXP screen at frame',f)
for k in range(14):
    pb.tick(30,True); pb.screen.image.save('%s_x%02d.png'%(tag,k))
with open(tag+'_exp.state','wb') as fh: pb.save_state(fh)
pb.stop(save=False)
