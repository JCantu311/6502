.segment "ZEROPAGE"
.segment "STACK"
.segment "RAM"
.segment "CODE"
main:
    LDX #$00
    STX $00
    LDX #$01
    STX $01
    LDX #$02
    STX $02
loop:
    LDX $00
    LDY $01
    LDA #$00
    LDA #$65
    STA $0200,X
    LDA #$02
    STA $0200,Y
    LDA $02
    INC $00
    INC $01
    CMP $00
    BEQ exit
    INC $00
    INC $01
    CMP $00
    BEQ exit
    JMP loop
exit:
    BRK
.segment "RESET"
    .word "CODE"
    .word "CODE"
    .word "CODE"