; Mario Tennis (GBC, USA) — New Game+ patch
; Build: rgbasm -o build/ngplus.o src/ngplus.asm
;        rgblink -O base.gbc -o out.gbc build/ngplus.o ; rgbfix -v out.gbc

DEF NGP_FLAG      EQU $C88A   ; tour block +08A: unused by the game (not cleared by match setup); 0 = normal, 1+ = NG+ count
DEF CUR_SLOT      EQU $C36C   ; current tour slot (0-2), 3 = not in Mario Tour
DEF JOY_NEW       EQU $FF94   ; buttons newly pressed this frame (A=1, B=2, SELECT=4, START=8)
DEF ARM          EQU $CCA0   ; NG+ arming latch (WRAM, unused by the game)
DEF ARM1         EQU $A1     ; SELECT pressed once
DEF ARM2         EQU $A2     ; SELECT x2: armed, NG+ with stats-only boost
DEF ARM3         EQU $A3     ; SELECT x3: armed, NG+ with stats + AI boost
DEF ARM_SEEN     EQU $CCA1   ; last latch state the main menu chimed for (WRAM, unused by the game)
DEF SFX_OK       EQU $5F     ; the menu's "decide" sound (3B:565A)
DEF SFX_CANCEL   EQU $62     ; the menu's "back" sound (3B:5696)
DEF NGP_AI        EQU $C88B   ; tour block +08B: bit 0 = AI boost on (set when NG+ starts)
DEF STAT_MAX      EQU 9       ; raw stat ceiling (shown as 10)
DEF STAT_BUMP     EQU 3       ; per NG+ cycle (raw)
DEF MAX_CYCLES    EQU 5       ; by cycle 5 every stat and AI field sits at its cap for every opponent
DEF NGP_EXPK      EQU $C88C   ; tour block +08C: NG+ EXP multiplier in eighths (0 or 8 = x1), set when NG+ starts
DEF EXP_P1        EQU $C92C   ; player working record +2C: total EXP, 24-bit LE
DEF EXP_P2        EQU $C96C   ; partner working record +2C
DEF EXP_TWO_MAX   EQU 55338   ; 2 x 27669 = both characters at Lv99 (table 02:4E7A, 3 bytes per level)
DEF EXPK_MAX      EQU 128     ; cap: x16

; ---------------------------------------------------------------
; Hook 0: end of the joypad routine (00:0343, was: ldh [$91],a / ret)
; SELECT taps cycle the latch A1 -> A2 -> A3 -> A1; any other new press except A disarms.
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
    cp ARM1
    jr z, .to2
    cp ARM2
    jr z, .to3
    ld a, ARM1
    jr .st
.to2
    ld a, ARM2
    jr .st
.to3
    ld a, ARM3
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
    cp MAX_CYCLES + 1
    jr c, .cyc
    ld a, MAX_CYCLES
.cyc
    ld b, a             ; b = cycles (1..3)
    add a
    add b               ; a = 3 * cycles
    ld c, a
    ld hl, $0020
    add hl, de          ; hl = stats (11 bytes)
    push bc
    ld b, 11
.loop
    ld a, [hl]
    add c
    cp STAT_MAX + 1
    jr c, .ok
    ld a, STAT_MAX
.ok
    ld [hl+], a
    dec b
    jr nz, .loop
    pop bc
    ld a, [NGP_AI]
    bit 0, a
    jr z, .done
    ; AI: record +1B/+1C/+1D are CPU reaction delays (lower = sharper),
    ; +1E is a hit/approach chance (higher = more). Per cycle, move each toward
    ; the strongest story opponent's value (08 07 03 FF) and never past it.
    push de
    ld hl, $001B
    add hl, de
    ld c, 6
    ld e, $08
    call DecField
    inc hl
    ld c, 5
    ld e, $07
    call DecField
    inc hl
    ld c, 3
    ld e, $03
    call DecField
    inc hl
    ld c, $40
    ld e, $FF
    call IncField
    pop de
.done
    pop bc
    ld a, b
    jp $4C58            ; original call, returns to 02:40E6

; [hl] = max(floor e, [hl] - c*b); never raises a value already at/below the floor
DecField:
    ld a, [hl]
    cp e
    ret c
    ret z
    push bc
.l
    sub c
    jr c, .fl
    cp e
    jr nc, .n
.fl
    ld a, e
.n
    dec b
    jr nz, .l
    ld [hl], a
    pop bc
    ret

; [hl] = min(cap e, [hl] + c*b); never lowers a value already at/above the cap
IncField:
    ld a, [hl]
    cp e
    ret nc
    push bc
.l
    add c
    jr c, .cp
    cp e
    jr c, .n
.cp
    ld a, e
.n
    dec b
    jr nz, .l
    ld [hl], a
    pop bc
    ret

; SELECT x2 (stats boost) or x3 (stats + AI boost), then A on a Mario Tour
; file: restart the story keeping both character records and the file ID,
; then bump the NG+ count and record the AI choice.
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
    jr z, .go
    cp ARM3
    jr nz, .done
.go
    ld b, a             ; ARM2 / ARM3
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
    cp ARM3
    ld a, 0
    jr nz, .ai
    inc a
.ai
    ld [NGP_AI], a      ; AI boost choice
    call CalcExpK
.done
    pop hl
    pop de
    pop bc
    pop af
    ret

; NGP_EXPK = clamp(ceil(10 * (EXP_TWO_MAX - E) / E), 8, EXPK_MAX), E = player + partner
; total EXP. In eighths, that is 1.25x the EXP still needed for both to reach Lv99,
; divided by what one story run paid the first time (E). 8 = no boost.
CalcExpK:
    ld hl, EXP_P1
    ld a, [hl+]
    ld e, a
    ld a, [hl+]
    ld d, a
    ld c, [hl]          ; c:de = player EXP
    ld hl, EXP_P2
    ld a, [hl+]
    add e
    ld e, a
    ld a, [hl+]
    adc d
    ld d, a
    ld a, [hl]
    adc c               ; a:de = E
    ld b, 8
    jr nz, .store       ; E >= 65536: already past both-at-99
    ld a, e
    sub LOW(EXP_TWO_MAX)
    ld l, a
    ld a, d
    sbc HIGH(EXP_TWO_MAX)
    ld h, a             ; hl = E - max (borrow if E < max)
    jr nc, .store       ; E >= max: no boost
    ld a, e
    or d
    ld b, EXPK_MAX
    jr z, .store        ; E = 0
    ; hl = -(max - E) -> D = max - E
    xor a
    sub l
    ld l, a
    ld a, 0
    sbc h
    ld h, a             ; hl = D
    ; c:hl = 10 * D  (24-bit)
    push de
    ld d, h
    ld e, l
    ld c, 0
    add hl, hl
    rl c                ; 2D
    add hl, hl
    rl c                ; 4D
    add hl, de
    jr nc, .n1
    inc c               ; 5D
.n1
    add hl, hl
    rl c                ; 10D
    pop de              ; de = E
    ld b, 0
.div                    ; b = ceil(c:hl / de), stopping at EXPK_MAX
    inc b
    ld a, b
    cp EXPK_MAX
    jr z, .store
    ld a, l
    sub e
    ld l, a
    ld a, h
    sbc d
    ld h, a
    ld a, c
    sbc 0
    ld c, a
    jr c, .lo           ; went negative: done
    or h
    or l
    jr nz, .div         ; still positive: keep going
.lo
    ld a, b
    cp 8
    jr nc, .store
    ld b, 8
.store
    ld a, b
    ld [NGP_EXPK], a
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

; hl = hl * NGP_EXPK / 8 (capped at $FFFF) on NG+ story files; exits with a = h|l, nz
BoostHL:
    ld a, [CUR_SLOT]
    cp 3
    jr nc, .out         ; Exhibition: untouched
    ld a, [NGP_EXPK]
    cp 9
    jr c, .out          ; 0..8 = x1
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
; one "decide" beep = NG+, two = NG+ with the AI boost, "back" = disarmed.
SECTION "hook_menu", ROMX[$564D], BANK[$3B]
    call MenuSel
    jr $5626
    nop
    nop
    nop

SECTION "menu_code", ROMX[$7EC0], BANK[$3B]
MenuSel:
    ld a, [$CB0D]       ; buttons this frame, as the menu loop read them
    bit 2, a
    ret z
    ld a, [$CB05]       ; cursor row: 1 = the three Mario Tour files
    cp 1
    ret nz
    ld a, [ARM_SEEN]
    ld c, a
    ld a, [ARM]
    ld [ARM_SEEN], a
    cp ARM2
    jr z, .one
    cp ARM3
    jr z, .two
    cp ARM1
    ret nz
    ld a, c
    cp ARM3
    ret nz
    rst $08             ; wrapped around from x3: disarmed
    db SFX_CANCEL
    ret
.one
    rst $08
    db SFX_OK
    ret
.two
    rst $08
    db SFX_OK
    ld b, 10
.wait
    call $2631          ; one frame
    dec b
    jr nz, .wait
    rst $08
    db SFX_OK
    ret
