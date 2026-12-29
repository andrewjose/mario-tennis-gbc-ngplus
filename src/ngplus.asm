; Mario Tennis (GBC, USA) — New Game+ patch
; Build: rgbasm -o build/ngplus.o src/ngplus.asm
;        rgblink -O base.gbc -o out.gbc build/ngplus.o ; rgbfix -v out.gbc

DEF NGP_FLAG      EQU $C88A   ; tour block +08A: unused by the game (not cleared by match setup); 0 = normal, 1+ = NG+ count
DEF CUR_SLOT      EQU $C36C   ; current tour slot (0-2), 3 = not in Mario Tour
DEF JOY_NEW       EQU $FF94   ; buttons newly pressed this frame (A=1, B=2, SELECT=4, START=8)
DEF ARM          EQU $CCA0   ; NG+ arming latch (WRAM, unused by the game)
DEF ARM1         EQU $A1     ; SELECT pressed once
DEF ARM2         EQU $A2     ; SELECT x2: armed, NG+ with stats-only boost
DEF ARM3         EQU $A3     ; SELECT x3: armed, maxed stats + AI from cycle 1
DEF ARM4         EQU $A4     ; SELECT x4: armed, vanilla AI, stats raised keeping their shape
DEF ARM5         EQU $A5     ; SELECT x5: armed, vanilla AI, maxed stats from cycle 1
DEF ARM6         EQU $A6     ; SELECT x6: cancelled (the next SELECT starts over at x2, like ARM1)
DEF ARM_SEEN     EQU $CCA1   ; last latch state the main menu chimed for (WRAM, unused by the game)
DEF LBL_SEEN     EQU $CCA2   ; latch state the on-screen label was last drawn for (WRAM, unused by the game)
DEF SFX_OK       EQU $5F     ; the menu's "decide" sound (3B:565A)
DEF SFX_CANCEL   EQU $62     ; the menu's "back" sound (3B:5696)
DEF CLEAR_FLAGS  EQU $C9DB   ; event flags 216-223; bits 5/4 = flags 218/219 (Island Open won)
DEF CLEAR_MASK   EQU $30
DEF NGP_MODE      EQU $C88B   ; tour block +08B = ARM - ARM2: bit 0 = max from cycle 1, bit 1 = vanilla AI
DEF STAT_MAX      EQU 9       ; raw stat ceiling (shown as 10)
DEF MAX_CYCLES    EQU 2       ; stats and AI fully maxed at NG++ (cycle 2)
DEF EXP_STEP8     EQU 2       ; EXP multiplier step per NG+ cycle, in eighths: +0.25x
DEF EXP_MAX_CYC   EQU 12      ; cap: 1 + 12 x 0.25 = x4

; ---------------------------------------------------------------
; Hook 0: end of the joypad routine (00:0343, was: ldh [$91],a / ret)
; SELECT taps move the latch A1 -> A2 -> ... -> A6 -> A2; any other new press except A disarms.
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
    ld [ARM_SEEN], a
    jr .out
.sel
    ld a, [ARM]
    cp ARM6
    jr c, .low
    ld a, ARM1          ; x7 = x2 again
.low
    cp ARM1
    jr nc, .inc
    ld a, ARM1 - 1      ; idle: first tap
.inc
    inc a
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

SECTION "tramp", ROM0[$00B0]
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
    cp MAX_CYCLES
    jr c, .cyc
    ld a, MAX_CYCLES    ; everything is maxed at NG++ (cycle 2)
.cyc
    ld b, a
    ld a, [NGP_MODE]
    and 3
    cp 2
    jr z, .shape        ; SELECT x4: raise stats, keep their shape, leave AI alone
    bit 0, a
    jr z, .grad
    ld b, MAX_CYCLES    ; SELECT x3 mode: max from cycle 1
.grad                   ; b = effective cycles, 1..2
    push de
    ld hl, $0020
    add hl, de          ; hl = stats (11 bytes)
    ld c, 11
.loop                   ; each stat halfway to 9 at b = 1, all the way at b = 2
    push bc
    ld e, STAT_MAX
    call TowardUp
    pop bc
    inc hl
    dec c
    jr nz, .loop
    pop de
    ld a, [NGP_MODE]
    bit 1, a
    jr nz, .done        ; SELECT x5: vanilla AI
    ; AI: record +1B/+1C/+1D are CPU reaction delays (lower = sharper),
    ; +1E is a hit/approach chance (higher = more). Each effective cycle moves
    ; them halfway to the strongest story opponent's values (08 07 03 FF);
    ; at b = 2 they reach them.
    push de
    ld hl, $001B
    add hl, de
    ld e, $08
    call TowardDown
    inc hl
    ld e, $07
    call TowardDown
    inc hl
    ld e, $03
    call TowardDown
    inc hl
    ld e, $FF
    call TowardUp
    pop de
.done
    pop bc
    ld a, b
    jp $4C58            ; original call, returns to 02:40E6

; each stat closes part of its distance d to 9: round(d/3) at cycle 1,
; floor(d/2) from cycle 2. Order between an opponent's stats is preserved.
.shape                  ; b = cycles, 1..2
    push de
    ld hl, $0020
    add hl, de
    ld c, 11
.sloop
    ld a, STAT_MAX
    sub [hl]            ; a = d
    jr c, .snext
    ld e, a
    ld a, b
    cp MAX_CYCLES
    ld a, e
    jr nc, .half
    inc a               ; (d + 1) / 3
    ld e, $FF
.third
    inc e
    sub 3
    jr nc, .third
    ld a, e
    jr .sadd
.half
    srl a
.sadd
    add [hl]
    ld [hl], a
.snext
    inc hl
    dec c
    jr nz, .sloop
    pop de
    jr .done

; a = step for distance a with b effective cycles: b = 1 ceil(a/2), b >= 2 a
AIStep:
    push bc
    ld c, a
    ld a, b
    cp MAX_CYCLES
    ld a, c
    jr nc, .x           ; b >= 2: whole distance
    srl a
    adc 0               ; ceil(d/2)
.x
    pop bc
    ret

; [hl] moves down toward floor e by AIStep(distance); never raised
TowardDown:
    ld a, [hl]
    cp e
    ret c
    ret z
    sub e               ; distance
    call AIStep
    push bc
    ld c, a
    ld a, [hl]
    sub c
    ld [hl], a
    pop bc
    ret

; [hl] moves up toward cap e by AIStep(distance); never lowered
TowardUp:
    ld a, [hl]
    cp e
    ret nc
    ld c, a
    ld a, e
    sub c               ; distance
    call AIStep
    add [hl]
    ld [hl], a
    ret

; SELECT x2..x5 (see the ARM constants), then A on a Mario Tour
; file: restart the story keeping both character records and the file ID,
; then bump the NG+ count and record the difficulty mode.
NewGamePlus:
    push af
    push bc
    push de
    push hl
    ld a, [ARM]
    push af
    xor a
    ld [ARM], a         ; one-shot
    ld [ARM_SEEN], a
    pop af
    cp ARM2
    jr c, .done
    cp ARM5 + 1
    jr nc, .done
    ld b, a
    ld a, [CLEAR_FLAGS] ; only on a completed story (Island Open won, singles or doubles)
    and CLEAR_MASK
    ld a, b
    jr z, .done
    ld b, a             ; ARM2..ARM5
    ld a, [NGP_FLAG]    ; previous NG+ count (inside the reset range)
    ld c, a
    push bc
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
    pop bc
    ld a, c
    inc a
    jr nz, .store
    dec a               ; saturate at $FF
.store
    ld [NGP_FLAG], a    ; NG+ cycle count
    ld a, b
    sub ARM2
    ld [NGP_MODE], a    ; difficulty mode 0..3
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

; ---------------------------------------------------------------
; EXP boost on NG+ files. Two payout sites feed the EXP-share screen (farcall 1D:[4006]):
;  Hook 3, 1E:6695: match payout (ranking/story matches). hl = pool. Original:
;     ld a,h / or l / jr z,$66A9
;  Hook 4, 1E:6B40: payout of the C8B1/C8B3 accumulators plus Transfer Pak EXP
;     (1E:6AFD). hl = pool. Original: ld a,h / or l / jp z,$6BFA
SECTION "hook_exp_match", ROMX[$6695], BANK[$1E]
    call ExpBoostMatch
    nop

SECTION "hook_exp_acc", ROMX[$6B40], BANK[$1E]
    call ExpBoostAcc
    nop
    nop

SECTION "exp_code", ROMX[$7B60], BANK[$1E]
ExpBoostMatch:
    ld a, h
    or l
    jr nz, BoostHL
    pop af              ; empty pool: drop our return, take the original jr z
    jp $66A9

ExpBoostAcc:
    ld a, h
    or l
    jr nz, BoostHL
    pop af              ; empty pool: drop our return, take the original jp z
    jp $6BFA

; hl = hl * (8 + 2 * min(cycle, 12)) / 8 (capped at $FFFF) on NG+ story files:
; x1.25 at cycle 1, x1.5 at cycle 2, ... x4 from cycle 12. Exits with a = h|l, nz.
BoostHL:
    ld a, [CUR_SLOT]
    cp 3
    jr nc, .out         ; Exhibition: untouched
    ld a, [NGP_FLAG]
    and a
    jr z, .out          ; not NG+
    cp EXP_MAX_CYC + 1
    jr c, .cyc
    ld a, EXP_MAX_CYC
.cyc
    add a               ; x EXP_STEP8 (= 2)
    add 8
    push bc
    push de
    ld b, a
    ld d, h
    ld e, l
    ld hl, 0
    ld c, 0             ; c:hl = pool * b
    ld a, 8
.mul
    add hl, hl
    rl c
    sla b
    jr nc, .skip
    add hl, de
    jr nc, .skip
    inc c
.skip
    dec a
    jr nz, .mul
    ld a, 3
.shr                    ; / 8
    srl c
    rr h
    rr l
    dec a
    jr nz, .shr
    ld a, c
    and a
    jr z, .fits
    ld hl, $FFFF
.fits
    pop de
    pop bc
.out
    ld a, h
    or l                ; nz: pool is not empty
    ret

; ---------------------------------------------------------------
; Hook 5: main menu loop (bank 3B). SELECT did nothing there; original:
;   564D: bit 2,a / jr nz,$5653 / jr $5626 / jr $5626
; Now SELECT on the tour-file row (CB05 = 1) chimes the arming state:
; SELECT xN = N-1 "decide" beeps (N = 2..5), "back" = disarmed.
SECTION "hook_menu", ROMX[$564D], BANK[$3B]
    call MenuSel
    jr $5626
    nop
    nop
    nop

SECTION "menu_code", ROMX[$7EC0], BANK[$3B]
MenuSel:
    ld a, [ARM]         ; runs every frame of the menu loop: redraw the label
    ld hl, LBL_SEEN     ; whenever the latch changed (START can disarm too)
    cp [hl]
    call nz, LblMain
    ld a, [$CB0D]       ; buttons this frame, as the menu loop read them
    bit 2, a
    ret z
    ld a, [$CB05]       ; cursor row: 1 = the three Mario Tour files
    cp 1
    ret nz
; a new SELECT during a chime restarts here with the new count
.state
    ld a, [ARM]
    ld [ARM_SEEN], a
    call LblMain        ; show the new choice before the beeps
    cp ARM6
    jr z, .notclear     ; cancelled
    cp ARM2
    ret c               ; first tap: silent
    sub ARM1            ; 1..4 = number of beeps
    ld b, a
    call FileCleared
    jr z, .notclear     ; not a finished story: NG+ won't happen, say so
.beep
    rst $08
    db SFX_OK
    dec b
    ret z
    ld c, 10
.wait
    push bc
    call $2631          ; one frame
    pop bc
    ldh a, [JOY_NEW]
    bit 0, a
    jr nz, .pressa      ; don't lose an A press during the chime
    bit 2, a
    jr nz, .state
    dec c
    jr nz, .wait
    jr .beep
.pressa
    pop hl              ; drop our return: go straight to the menu's A handler
    jp $5655
.notclear
    rst $08
    db SFX_CANCEL
    ret

; z = the Mario Tour file under the cursor (CB04 = 0..2) has not finished the story.
; Reads tour block 2n straight from SRAM: directory entry at A060 + 32n
; (+0 used, +1 bank, +2 offset from A000), flags byte at block +1DB.
FileCleared:
    push bc
    push hl
    ld a, $0A
    ld [$0000], a       ; SRAM on
    xor a
    ld [$4000], a       ; SRAM bank 0 (directory)
    ld a, [$CB04]
    cp 3
    jr nc, .no
    swap a
    add a               ; 32 * n
    ld l, a
    ld h, $A0
    ld bc, $0060
    add hl, bc          ; directory entry for block 2n
    ld a, [hl+]
    and a
    jr z, .no           ; slot not in use
    ld a, [hl+]
    ld [$4000], a       ; block's SRAM bank
    ld a, [hl+]
    ld c, a
    ld b, [hl]          ; bc = offset
    ld hl, $A000 + $1DB
    add hl, bc
    ld a, [hl]
    and CLEAR_MASK
    jr .out
.no
    xor a
.out
    push af
    xor a
    ld [$4000], a
    ld [$0000], a       ; SRAM off
    pop af
    pop hl
    pop bc
    ret

; ---------------------------------------------------------------
; Hook 6: Transfer Pak content always unlocked. The main menu setup (3B:5617,
; was: call $5968) now sets the global flags the Transfer Pak receive code
; (03:56C0) sets: 62 (court) and 10-13 (Yoshi, Wario, Waluigi, Bowser).
; Global flags live in the SRAM header at A040 (03:4D86 check, 03:4DB6 set,
; which also refreshes the header checksum). Only written once: skipped if
; flag 10 is already set.
SECTION "hook_tp", ROMX[$5617], BANK[$3B]
    call TpUnlock

SECTION "tp_code", ROMX[$7F60], BANK[$3B]
TpUnlock:
    push de
    ld de, $0140        ; global flag 10
    rst $18             ; farcall 03:4D86 (check)
    db $1C, $03
    jr nz, .done
    ld de, $07C0        ; flag 62
    rst $18
    db $1E, $03         ; farcall 03:4DB6 (set)
    ld de, $0140        ; 10
    rst $18
    db $1E, $03
    ld de, $0160        ; 11
    rst $18
    db $1E, $03
    ld de, $0180        ; 12
    rst $18
    db $1E, $03
    ld de, $01A0        ; 13
    rst $18
    db $1E, $03
.done
    pop de
    jp $5968            ; the call we replaced

; ---------------------------------------------------------------
; NG+ label (v0.9). The menus' text box is rows 15-17 of the BG map, text in row 16,
; tile number = ASCII code. WRAM bank 3 holds the shadow map: tiles D000 + 32*row,
; attributes D400 + 32*row. When there is something to say the box grows one row
; upward: border in row 14, label in row 15. Nothing in the game sends row 14 again,
; so DrawLabel also puts the stadium back.
;  Hook 7, 3B:5A05: end of the main menu redraw (3B:5968, every cursor move)
;  Hook 8, 3E:531C: end of the Mario Tour "Play Alone / Play Doubles" screen redraw (3E:52B7)
;  Both were: call $0480 with hl = D1E0, de = 99E0, c = 4 (rows 15-16).
SECTION "hook_lbl_main", ROMX[$5A05], BANK[$3B]
    call LblMain

SECTION "lbl_main", ROMX[$7FA8], BANK[$3B]
LblMain:
    ld b, 0
    jp TrampLbl

SECTION "hook_lbl_tour", ROMX[$531C], BANK[$3E]
    call LblTour

SECTION "lbl_tour", ROMX[$7810], BANK[$3E]
LblTour:
    ld b, 1
    jp TrampLbl

SECTION "tramp_lbl", ROM0[$00C8]
; call DrawLabel (bank 02) from any bank, then restore the bank. Keeps all registers.
TrampLbl:
    push af
    ldh a, [$FF95]
    push af
    ld a, 2
    ldh [$FF95], a
    ld [$2000], a
    call DrawLabel
    pop af
    ldh [$FF95], a
    ld [$2000], a
    pop af
    ret

DEF ROW14  EQU $D1C0
DEF ROW15  EQU $D1E0
DEF ATTR14 EQU $D5C0

SECTION "lbl_code", ROMX[$6220], BANK[2]
; b = 0: main menu (file under the cursor, read from SRAM, plus the arming latch)
; b = 1: after loading a file (C800 block)
DrawLabel:
    push af
    push bc
    push de
    push hl
    ldh a, [$FF96]      ; WRAM bank shadow
    push af
    ld a, 3
    ldh [$FF96], a
    ldh [$FF70], a
    ld a, b
    and a
    jr nz, .loaded
    ld a, [ARM]
    ld [LBL_SEEN], a
    ld b, a
    ld a, [$CB05]
    cp 1                ; the row of Mario Tour files
    jp nz, .none
    call FileInfo       ; c = NG+ count, d = mode, e = story-finished flags
    jp c, .none
    ld a, b
    sub ARM1            ; 0 = one tap, 1..4 = x2..x5, 5 = cancelled
    jr c, .active
    ld b, a
    ld a, e
    and a
    ld a, b
    jr z, .unfinished
    ld hl, TxtAgain
    and a
    jr z, .fixed
    ld hl, TxtCancel
    cp 5
    jr nc, .fixed
    dec a
    ld d, a             ; chosen mode
    inc c               ; the cycle that A would start
    jr nz, .pend
    dec c
.pend
    ld b, "?"
    jr .show
.unfinished             ; NG+ will be refused
    and a
    jr z, .active
    cp 5
    jr nc, .active
    ld hl, TxtUnfinished
.fixed
    push hl
    call OpenBox
    pop de
    ld hl, ROW15 + 1
    call PutStr
    jp .send

.loaded
    ld a, [CUR_SLOT]
    cp 3
    jp nc, .none        ; not a Mario Tour file
    ld a, [NGP_FLAG]
    ld c, a
    ld a, [NGP_MODE]
    ld d, a
.active
    ld a, c
    and a
    jp z, .none
    ld b, " "
.show                   ; b = "?" pending / " " active, c = cycle, d = mode
    push de
    call OpenBox
    ld de, TxtNGP
    ld hl, ROW15 + 1
    call PutStr
    ld a, c
    call PutNum
    ld a, b
    cp "?"
    jr nz, .sp
    ld [hl+], a
    ld a, c
    cp 100
    jr nc, .name        ; 18 columns: no room for the space at NG+100 and up
.sp
    inc hl
.name
    pop de
    ld a, d
    and 3
    push af
    add a
    ld e, a
    ld d, 0
    push hl
    ld hl, ModeNames
    add hl, de
    ld a, [hl+]
    ld d, [hl]
    ld e, a
    pop hl
    call PutStr
    pop af
    ld de, TxtBoost
    ld hl, ROW15 + 16   ; right-aligned
    bit 1, a
    jr z, .ai
    ld de, TxtOrig
    ld hl, ROW15 + 14
.ai
    call PutStr
    jr .send

.none                   ; plain box; give row 14 back if the label had it
    ld hl, ROW15
    call BoxTop
    ld a, [ROW14]
    cp $02
    jr nz, .send
    ld hl, ROW14
    ld de, Stadium14
    ld c, 20
    call CopyDE
    ld hl, ATTR14
    ld c, 10
    ld a, $09
    call Fill
    ld c, 10
    ld a, $29
    call Fill
.send
    ld hl, ATTR14
    ld de, $B9C0        ; 99C0 in VRAM bank 1
    ld c, 2
    call $0480          ; queue a VBlank copy, c x 16 bytes
    ld hl, ROW14
    ld de, $99C0
    ld c, 6             ; rows 14-16
    call $0480
    pop af
    ldh [$FF96], a
    ldh [$FF70], a
    pop hl
    pop de
    pop bc
    pop af
    ret

; border in row 14, empty text line in row 15. Keeps bc.
OpenBox:
    push bc
    ld hl, ATTR14
    ld c, 20
    xor a
    call Fill
    ld hl, ROW14
    call BoxTop
    ld hl, ROW15
    ld a, $05
    ld [hl+], a
    ld c, 18
    ld a, " "
    call Fill
    ld [hl], $06
    pop bc
    ret

; top border of the box at hl
BoxTop:
    ld a, $02
    ld [hl+], a
    ld c, 18
    ld a, $03
    call Fill
    ld [hl], $04
    ret

Fill:
    ld [hl+], a
    dec c
    jr nz, Fill
    ret

CopyDE:
    ld a, [de]
    inc de
    ld [hl+], a
    dec c
    jr nz, CopyDE
    ret

; copy the 0-terminated string at de to hl
PutStr:
    ld a, [de]
    and a
    ret z
    ld [hl+], a
    inc de
    jr PutStr

; a in decimal at hl, no leading zeros. Keeps bc.
PutNum:
    push bc
    ld b, a
    ld c, 0             ; nonzero once a digit was written
    ld d, 100
    call .digit
    ld d, 10
    call .digit
    ld a, b
    add "0"
    ld [hl+], a
    pop bc
    ret
.digit
    ld a, b
    ld e, "0"
.sub
    cp d
    jr c, .got
    sub d
    inc e
    jr .sub
.got
    ld b, a
    ld a, e
    cp "0"
    jr nz, .put
    inc c
    dec c
    ret z               ; leading zero
.put
    ld [hl+], a
    inc c
    ret

; Mario Tour file under the cursor (CB04 = 0..2), from SRAM (layout: see FileCleared).
; carry = empty slot; else c = NG+ count, d = mode, e = finished flags (0 = not finished).
; Keeps b.
FileInfo:
    ld a, $0A
    ld [$0000], a       ; SRAM on
    xor a
    ld [$4000], a
    ld a, [$CB04]
    cp 3
    jr nc, .empty
    swap a
    add a
    add $60
    ld l, a
    ld h, $A0           ; directory entry for block 2n
    ld a, [hl+]
    and a
    jr z, .empty
    ld a, [hl+]
    ld [$4000], a
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    ld de, $A000 + $08A
    add hl, de
    ld a, [hl+]
    ld c, a             ; +08A
    ld a, [hl]          ; +08B
    push af
    ld de, $1DB - $08B
    add hl, de
    ld a, [hl]
    and CLEAR_MASK
    ld e, a
    pop af
    ld d, a
    and a               ; no carry
    jr .off
.empty
    scf
.off
    push af
    xor a
    ld [$4000], a
    ld [$0000], a       ; SRAM off
    pop af
    ret

; row 14 of the menu background (its attributes are 09 x10, 29 x10)
Stadium14:
    db $2D,$2E,$2F,$30,$31,$32,$32,$32,$32,$3B,$3B,$32,$32,$32,$32,$31,$30,$2F,$2E,$2D

ModeNames:
    dw .stepped, .maxed, .shape, .maxed
.stepped  db "STEPPED", 0
.maxed    db "MAXED", 0
.shape    db "SHAPE", 0
TxtNGP:        db "NG+", 0
TxtBoost:      db "AI+", 0
TxtOrig:       db "OG AI", 0
TxtAgain:      db "NG+? SELECT AGAIN", 0
TxtCancel:     db "NG+ CANCELLED", 0
TxtUnfinished: db "FINISH STORY FIRST", 0
