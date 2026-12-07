; The SD card in SPI mode (spec 11; spec 16, section 11, step 3): starting
; the card and reading 512-byte blocks. From retro-spectrum's
; firmware/lib/sd.c (at 4c9fb39; itself from mod-player's), on retro-z80's SD card
; unit: SDCON0, SDCON1, SDSTAT and SDDATA (port 0x5B with any high byte).
;
;   sd_init   start the card: slot 0 (CS0), then slot 1 (CS1) if nothing
;             answers there. The KS3's card is normally in its internal
;             slot, on CS1 (#25); the KS2 has one slot, on CS0
;   sd_read   DE:HL = block number (DE the high word), IX = a 512-byte
;             buffer: read one block (READBLOCK, spec 16, section 7.3)
;
; Both return carry clear and A = 0 on success, or carry set and A = an
; error code (SD_E_*). They keep every other register but F.
;
; The calls need SD_WS, 4 bytes of workspace (sd_state below). The waits
; are counted in exchanges, not timed: about a second for ACMD41 at
; 400 kHz, and 65,536 exchanges (about 100 ms at 25 MHz) for a block's
; start token.

SD_E_NOCARD     equ     1               ; nothing answers CMD0 in either slot
SD_E_NOTREADY   equ     2               ; ACMD41 never says ready
SD_E_UNSUPP     equ     3               ; an answer this code does not handle
SD_E_READ       equ     4               ; a block read failed
SD_E_NOTSTARTED equ     5               ; sd_read before a good sd_init

SD_SLOW         equ     125             ; CLKDIV: 400 kHz, for the start-up
SD_FAST         equ     2               ; 25 MHz

; Workspace (SD_WS must be defined by the includer)
sd_slot         equ     SD_WS           ; SDCON_CS0_M or SDCON_CS1_M
sd_hc           equ     SD_WS + 1       ; 1: SDHC/SDXC (block addresses), 0: byte addresses
sd_started      equ     SD_WS + 2       ; 1 after a good sd_init
sd_last         equ     SD_WS + 3       ; after an error: the R1 or token that failed (0xFF: none came)

; ---------------------------------------------------------------- the byte level
; A out, A in: one exchange. Keeps every other register.
sd_xfer:
        out     (SDDATA_PORT),a           ; starts the exchange (any high byte)
        push    bc
        ld      bc,SDSTAT_P
.wait:  in      a,(c)
        rra                             ; BUSY into carry
        jr      c,.wait
        pop     bc
        in      a,(SDDATA_PORT)           ; the byte received
        ret

; A = SDCON0's selects: 0 to release, or sd_slot. The card enabled, AUTO off.
sd_sel:
        push    bc
        ld      bc,SDCON0_P
        or      SDCON_EN_M
        out     (c),a
        pop     bc
        ret

; A = CLKDIV
sd_clk:
        push    bc
        ld      bc,SDCON1_P
        out     (c),a
        pop     bc
        ret

; Release the card, then 8 clocks so it lets go of MISO
sd_release:
        xor     a
        call    sd_sel
        ld      a,0xFF
        jr      sd_xfer

; A = command index, DE:HL = its argument, C = CRC. Selects the card, sends
; the 6 bytes, and waits up to 8 bytes for R1 (bit 7 clear): A = R1, or
; 0xFF if none came. Leaves the card selected.
sd_cmd:
        push    bc
        push    af
        ld      a,(sd_slot)
        call    sd_sel
        ld      a,0xFF
        call    sd_xfer
        pop     af
        or      0x40
        call    sd_xfer
        ld      a,d
        call    sd_xfer
        ld      a,e
        call    sd_xfer
        ld      a,h
        call    sd_xfer
        ld      a,l
        call    sd_xfer
        ld      a,c
        call    sd_xfer
        ld      b,8
.r1:    ld      a,0xFF
        call    sd_xfer
        bit     7,a
        jr      z,.done
        djnz    .r1
.done:  pop     bc
        ret

; Four bytes from the card into DE:HL, the first the highest
sd_get32:
        ld      a,0xFF
        call    sd_xfer
        ld      d,a
        ld      a,0xFF
        call    sd_xfer
        ld      e,a
        ld      a,0xFF
        call    sd_xfer
        ld      h,a
        ld      a,0xFF
        call    sd_xfer
        ld      l,a
        ret

; ---------------------------------------------------------------- start-up
sd_init:
        push    bc
        push    de
        push    hl
        ld      a,SDCON_CS0_M
        ld      (sd_slot),a
        call    sd_start
        jr      nc,.out                 ; started in slot 0
        cp      SD_E_NOCARD
        jr      nz,.err                 ; something answered: that is the result
        ld      a,SDCON_CS1_M
        ld      (sd_slot),a
        call    sd_start
        jr      nc,.out
.err:   scf
.out:   pop     hl
        pop     de
        pop     bc
        ret

; Start the card in sd_slot. Carry and A = error, or carry clear and A = 0.
sd_start:
        xor     a
        ld      (sd_hc),a
        ld      (sd_started),a
        ld      a,SD_SLOW
        call    sd_clk
        xor     a
        call    sd_sel                  ; deselected: at least 74 clocks with MOSI high
        ld      b,10
.clocks:
        ld      a,0xFF
        call    sd_xfer
        djnz    .clocks

        ld      b,3                     ; CMD0, up to three times, until idle
.cmd0:  ld      de,0
        ld      hl,0
        ld      c,0x95
        xor     a
        call    sd_cmd
        push    af
        call    sd_release
        pop     af
        cp      0x01
        jr      z,.idle
        djnz    .cmd0
        cp      0xFF
        ld      a,SD_E_NOCARD
        scf
        ret     z                       ; nothing answered
        ld      a,SD_E_UNSUPP
        ret

.idle:  ld      de,0                    ; CMD8 0x1AA: version 2 cards echo it
        ld      hl,0x01AA
        ld      c,0x87
        ld      a,8
        call    sd_cmd
        cp      0x01
        jr      nz,.v1
        call    sd_get32
        call    sd_release
        ld      a,h
        and     0x0F
        cp      0x01
        jp      nz,.unsupp
        ld      a,l
        cp      0xAA
        jp      nz,.unsupp
        ld      d,0x40                  ; ACMD41's HCS: SDHC and SDXC welcome
        jr      .acmd

.v1:    push    af
        call    sd_release
        pop     af
        and     0x04                    ; a version 1 card says "illegal command"
        jp      z,.unsupp
        ld      d,0

.acmd:  ld      b,0                     ; up to 256 x 16 tries, about a second at 400 kHz
        ld      c,16
.acmd41:
        push    bc
        push    de
        ld      de,0
        ld      hl,0
        ld      c,0x01
        ld      a,55                    ; CMD55: an application command follows
        call    sd_cmd
        call    sd_release
        pop     de
        push    de
        ld      e,0
        ld      hl,0
        ld      c,0x01
        ld      a,41                    ; ACMD41
        call    sd_cmd
        push    af
        call    sd_release
        pop     af
        pop     de
        pop     bc
        or      a
        jr      z,.ready
        cp      0x01
        jr      nz,.unsupp
        djnz    .acmd41
        dec     c
        jr      nz,.acmd41
        ld      a,SD_E_NOTREADY
        scf
        ret

.ready: ld      a,d
        or      a
        jr      z,.sdsc                 ; version 1: byte addresses
        ld      de,0                    ; CMD58: the OCR, CCS in bit 30
        ld      hl,0
        ld      c,0x01
        ld      a,58
        call    sd_cmd
        push    af
        call    sd_get32
        call    sd_release
        pop     af
        or      a
        jr      nz,.unsupp
        bit     6,d
        jr      z,.sdsc
        ld      a,1
        ld      (sd_hc),a
        jr      .fast

.sdsc:  ld      de,0                    ; CMD16 512: the block length
        ld      hl,512
        ld      c,0x01
        ld      a,16
        call    sd_cmd
        push    af
        call    sd_release
        pop     af
        or      a
        jr      nz,.unsupp

.fast:  ld      a,SD_FAST
        call    sd_clk
        ld      a,1
        ld      (sd_started),a
        xor     a
        ret

.unsupp:
        ld      a,SD_E_UNSUPP
        scf
        ret

; ---------------------------------------------------------------- reading a block
sd_read:
        push    bc
        push    de
        push    hl
        ld      a,(sd_started)
        or      a
        ld      a,SD_E_NOTSTARTED
        scf
        jr      z,.out
        ld      a,(sd_hc)
        or      a
        jr      nz,.addr                ; SDHC: the block number is the address
        ld      d,e                     ; SDSC: a byte address, block x 512
        ld      e,h
        ld      h,l
        ld      l,0
        sla     h
        rl      e
        rl      d
.addr:  ld      c,0x01
        ld      a,17                    ; CMD17: read one block
        call    sd_cmd
        ld      (sd_last),a
        or      a
        jr      nz,.fail

        ld      de,0                    ; the start token, after up to 65,536 tries
.token: ld      a,0xFF
        call    sd_xfer
        cp      0xFF
        jr      nz,.got
        dec     de
        ld      a,d
        or      e
        jr      nz,.token
        ld      a,0xFF
        ld      (sd_last),a
        jr      .fail
.got:   ld      (sd_last),a
        cp      0xFE
        jr      nz,.fail                ; an error token

        ; The data with AUTO: each read of SDDATA returns the last byte and
        ; starts the next 0xFF exchange (spec 11, section 5.1)
        ld      a,(sd_slot)
        or      SDCON_AUTO_M
        call    sd_sel
        in      a,(SDDATA_PORT)           ; the token again; starts byte 0
        push    ix
        pop     hl
        ld      bc,SDDATA_PORT            ; B = 0: 256 bytes; C = SDDATA
        inir
        inir
        in      a,(SDDATA_PORT)           ; the CRC (not checked in SPI mode)
        in      a,(SDDATA_PORT)           ; and a spare exchange
        ld      bc,SDSTAT_P
.idle:  in      a,(c)
        rra
        jr      c,.idle
        call    sd_release
        xor     a
        jr      .out

.fail:  call    sd_release
        ld      a,SD_E_READ
        scf
.out:   pop     hl
        pop     de
        pop     bc
        ret
