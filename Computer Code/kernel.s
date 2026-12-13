keyboard1 = $B001                   ; VIA0 port A: CYKEYBOARD (reading it clears the CA1 flag)
keyboard2 = $B000                   ; VIA0 port B: PS/2 keyboard (reading it clears the CB1 flag)
DDRkeyboard1 = $B003
DDRps2 = $B002
VIA0PCR = $B00C
VIA0IFR = $B00D
VIA0IER = $B00E
keyboard1_peek = $B00F              ; port A without handshake: reads the keys, leaves CA1 pending
IFR_CA1 = %00000010                 ; CYKEYBOARD key strobe
IFR_CB1 = %00010000                 ; PS/2 key strobe

; ---------------------------------------------------------------- reset
init:
    SEI
    CLD
    LDX #$FF
    TXS
    LDA #$00
    STA DDRkeyboard1                ; both keyboard ports are inputs
    STA DDRps2
    STA VIA0PCR                     ; CA1/CB1 on the falling edge (the keyboard IRQ line is active low)
    STA READ_PTR
    STA WRT_PTR
    STA BUFFER_SIZE
    LDA #%01111111                  ; disable every VIA0 interrupt...
    STA VIA0IER
    STA VIA0IFR                     ; ...clear anything already pending...
    LDA #(%10000000 | IFR_CA1 | IFR_CB1)
    STA VIA0IER                     ; ...then enable only the two keyboard strobes
    CLI
    JMP COLD_START

; ---------------------------------------------------------------- NMI: MON and BAS keys
; Both keys also send a normal key code, so MON types "M" and BAS types "B" through the IRQ.
; The port is read without handshake so that IRQ still buffers the character.
monbas:
    LDA keyboard1_peek
    AND #%00111111                  ; ignore the modifier bits
    TAX
    LDA kb1, X
    CMP #'M'
    BEQ JMP_WOZMON
    CMP #'B'
    BEQ JMP_COLD_START
    RTI                             ; no MON/BAS key down: spurious NMI
JMP_WOZMON:
    LDX #$FF                        ; leaving the interrupted program for good: fresh stack
    TXS
    CLI
    JMP WOZMON
JMP_COLD_START:
    LDX #$FF
    TXS
    CLI
    JMP COLD_START

; ---------------------------------------------------------------- IRQ: keyboards -> input buffer
irq:
    PHA
    PHX
    LDA VIA0IFR
    AND #IFR_CA1
    BEQ @not_kb1
    LDX keyboard1                   ; read the code (clears CA1)
    LDA kb1, X
    JSR buffer_put
@not_kb1:
    LDA VIA0IFR
    AND #IFR_CB1
    BEQ @done
    LDX keyboard2                   ; read the code (clears CB1)
    LDA kb2, X
    JSR buffer_put
@done:
    PLX
    PLA
    RTI

; The input buffer is a 128-byte ring at BUFFER; READ_PTR/WRT_PTR count 0-127.
BUFFER_MASK = $7F

; Append A to the input buffer; drops the character if the buffer is full. Uses A and X.
buffer_put:
    PHA
    LDA WRT_PTR
    INC A
    AND #BUFFER_MASK
    CMP READ_PTR
    BEQ @full                       ; one slot is kept empty so full != empty
    LDX WRT_PTR
    STA WRT_PTR
    PLA
    STA BUFFER, X
    SEC
    LDA WRT_PTR
    SBC READ_PTR
    AND #BUFFER_MASK
    STA BUFFER_SIZE
    RTS
@full:
    PLA
    RTS

; GETKEY: next ASCII character from the input buffer, without waiting.
;   Carry set: character in A.  Carry clear: buffer empty (A = 0). X and Y are preserved.
GETKEY:
    PHX
    LDX READ_PTR
    CPX WRT_PTR
    BEQ @empty
    LDA BUFFER, X
    PHA
    INX
    TXA
    AND #BUFFER_MASK
    STA READ_PTR
    PHP
    SEI                             ; BUFFER_SIZE is also written by the IRQ
    SEC
    LDA WRT_PTR
    SBC READ_PTR
    AND #BUFFER_MASK
    STA BUFFER_SIZE
    PLP
    PLA
    PLX
    SEC
    RTS
@empty:
    LDA #$00
    PLX
    CLC
    RTS

; MON_GETC: wait for a key, returned in A with lowercase letters made uppercase
;   (the monitor only understands uppercase hex). X and Y are preserved.
MON_GETC:
    JSR GETKEY
    BCC MON_GETC
    CMP #'a'
    BCC @done
    CMP #'z' + 1
    BCS @done
    AND #%11011111
@done:
    RTS
; CYKEYBOARD codes: bit7-6 = modifier (00 none, 01 SHIFT, 10 CYKA/TECH, 11 CTRL),
;   bit5-2 = column, bit1-0 = row (0 = number row ... 3 = bottom letter row). Modifiers alone send nothing.
; Commodore-style pairs: UP = SHIFT+DOWN, LEFT = SHIFT+RIGHT, F2/F4/F6/F8 = SHIFT+F1/F3/F5/F7.
; Keys without a character (left as "?"); add $40/$80/$C0 for the modified versions:
;   $01 SAVE/LOAD  $33 F1 ($73 F2)  $37 F3 ($77 F4)  $3B F5 ($7B F6)  $3F F7 ($7F F8)
;   $36 DOWN ($76 UP)  $3E RIGHT ($7E LEFT)  $38 HOME  $3A ALT
;   $3C MON = "M", $3D BAS = "B" (both also pull NMI; see monbas)
;   $02, $2F unused
kb1:
    ; $00-$3F: no modifier
    .byte "`?? 1qaz2wsx3edc"                           ;00-0F
    .byte "4rfv5tgb6yhn7ujm"                           ;10-1F
    .byte "8ik,9ol.0p;/-['?"                           ;20-2F
    .byte "=]",$0d,"?",$08,"\???",$7f,"??MB??"         ;30-3F
    ; $40-$7F: SHIFT (or SHIFT LOCK)
    .byte "~?? !QAZ@WSX#EDC"                           ;40-4F
    .byte "$RFV%TGB^YHN&UJM"                           ;50-5F
    .byte "*IK<(OL>)P:?_{",$22,"?"                     ;60-6F
    .byte "+}",$0d,"?",$08,"|???",$7f,"??MB??"         ;70-7F
    ; $80-$BF: CYKA/TECH (unassigned)
    .byte "????????????????"                           ;80-8F
    .byte "????????????????"                           ;90-9F
    .byte "????????????????"                           ;A0-AF
    .byte "????????????????"                           ;B0-BF
    ; $C0-$FF: CTRL
    .byte "???",$00,"?",$11,$01,$1a,"?",$17,$13,$18,"?",$05,$04,$03 ;C0-CF
    .byte "?",$12,$06,$16,"?",$14,$07,$02,"?",$19,$08,$0e,"?",$15,$0a,$0d ;D0-DF
    .byte "?",$09,$0b,"??",$0f,$0c,"??",$10,"???",$1b,"??" ;E0-EF
    .byte "?",$1d,$0d,"?",$08,$1c,"???",$7f,"??????"   ;F0-FF
kb2:
    .byte "????????????? `?"        ; 00-0F
    .byte "?????q1???zsaw2?"        ; 10-1F
    .byte "?cxde43?? vftr5?"        ; 20-2F
    .byte "?nbhgy6???mju78?"        ; 30-3F
    .byte "?,kio09??./l;p-?"        ; 40-4F
    .byte "??'?[=????",$0d,"]?\??"  ; 50-5F
    .byte "?????????1?47???"        ; 60-6F
    .byte "0.2568",$1b,"??+3-*9??"  ; 70-7F
    .byte "????????????????"        ; 80-8F
    .byte "????????????????"        ; 90-9F
    .byte "????????????????"        ; A0-AF
    .byte "????????????????"        ; B0-BF
    .byte "????????????????"        ; C0-CF
    .byte "????????????????"        ; D0-DF
    .byte "????????????????"        ; E0-EF
    .byte "????????????????"        ; F0-FF