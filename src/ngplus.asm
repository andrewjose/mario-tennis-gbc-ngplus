; Mario Tennis (GBC, USA) — New Game+ patch
; Build: rgbasm -o build/ngplus.o src/ngplus.asm
;        rgblink -O base.gbc -o out.gbc build/ngplus.o ; rgbfix -v out.gbc

DEF NGP_FLAG      EQU $C88A   ; tour block +08A: unused by the game (not cleared by match setup); 0 = normal, 1+ = NG+ count
DEF CUR_SLOT      EQU $C36C   ; current tour slot (0-2), 3 = not in Mario Tour
DEF JOY_NEW       EQU $FF94   ; buttons newly pressed this frame (A=1, B=2, SELECT=4, START=8)
DEF ARM          EQU $CCA0   ; NG+ arming latch (WRAM, unused by the game)
DEF ARM1         EQU $A1     ; SELECT pressed once
DEF ARM2         EQU $A2     ; SELECT pressed twice: armed
DEF STAT_MAX      EQU 9       ; raw stat ceiling (shown as 10)
DEF STAT_BUMP     EQU 3       ; fixed NG+ opponent bump (raw)

; ---------------------------------------------------------------
; Hook 0: end of the joypad routine (00:0343, was: ldh [$91],a / ret)
; Tapping SELECT twice arms NG+; any other new press except A disarms.
SECTION "hook_joy", ROM0[$0343]
    jp JoyLatch

SECTION "joy_latch", ROM0[$0063]
JoyLatch:
    ldh [$FF91], a
    push af
    ldh a, [JOY_NEW]
    and a
    jr z, .out
    cp $04              ; SELECT alone
    jr z, .sel
    cp $01              ; A alone keeps the state
    jr z, .out
    xor a
    ld [ARM], a         ; anything else disarms
    jr .out
.sel
    ld a, [ARM]
    cp ARM1
    ld a, ARM2
    jr z, .st
    ld a, ARM1
.st
    ld [ARM], a
.out
    pop af
    ret

; Hook 1: opponent record built from the bank 02 table (02:4066)
; original at 40E3:  pop de / ld a,b / call $4C58
SECTION "hook_opp", ROMX[$40E3], BANK[2]
    call OppBump
    nop
    nop

; Hook 2: main menu loaded an existing Mario Tour file (10:4FE9)
; original:  rst $18 / db $06,$1E   (farcall 1E:[4006])
SECTION "hook_load", ROMX[$4FE9], BANK[$10]
    call Hook10

SECTION "hook10_code", ROMX[$7E40], BANK[$10]
Hook10:
    call Tramp02        ; NewGamePlus in bank 02, if armed
    rst $18             ; the original farcall, args inline
    db $06, $1E
    ret

SECTION "tramp", ROM0[$0090]
; call NewGamePlus (bank 02) from any bank, then restore the bank
Tramp02:
    push af
    ldh a, [$FF95]      ; current ROM bank (shadow)
    push af
    ld a, 2
    ldh [$FF95], a
    ld [$2000], a
    call NewGamePlus
    pop af
    ldh [$FF95], a
    ld [$2000], a
    pop af
    ret

SECTION "ngp_code", ROMX[$5EFB], BANK[2]
; in: stack = [ret][saved de], b = character id
OppBump:
    pop hl              ; our return address (02:40E6)
    pop de              ; record base, as the original pop de
    push hl
    push bc
    ld a, [CUR_SLOT]
    cp 3
    jr nc, .done        ; Exhibition etc.: leave alone
    ld a, [NGP_FLAG]
    and a
    jr z, .done
    ld hl, $0020
    add hl, de          ; hl = stats (11 bytes)
    ld c, 11
.loop
    ld a, [hl]
    add STAT_BUMP
    cp STAT_MAX + 1
    jr c, .ok
    ld a, STAT_MAX
.ok
    ld [hl+], a
    dec c
    jr nz, .loop
.done
    pop bc
    ld a, b
    jp $4C58            ; original call, returns to 02:40E6

; SELECT, SELECT, then A on a Mario Tour file: restart the story,
; keeping both character records and the file ID; then mark NG+.
NewGamePlus:
    push af
    push bc
    push de
    push hl
    ld a, [ARM]
    push af
    xor a
    ld [ARM], a         ; one-shot
    pop af
    cp ARM2
    jr nz, .done
    ld a, [NGP_FLAG]    ; previous NG+ count (inside the reset range)
    push af
    ld hl, TemplateSegs
    ld de, $C884
    ld c, $0BB - $084
    call CopyC
    ld de, $C8BE
    ld c, $100 - $0BE
    call CopyC
    ld de, $C980
    ld bc, $300 - $180
.big
    ld a, [hl+]
    ld [de], a
    inc de
    dec bc
    ld a, b
    or c
    jr nz, .big
    pop af
    inc a
    jr nz, .store
    dec a               ; saturate at $FF
.store
    ld [NGP_FLAG], a    ; NG+ cycle count
.done
    pop hl
    pop de
    pop bc
    pop af
    ret

CopyC:
    ld a, [hl+]
    ld [de], a
    inc de
    dec c
    jr nz, CopyC
    ret

TemplateSegs:
    INCBIN "src/template_segs.bin"
