; The SD card (spec 11): start the card and read block 0.
; Uses the boot ROM's card driver (firmware/boot/sd.asm), included here
; until the ROM has it: it tries slot 0, then slot 1 (the KS3's internal
; slot). Prints which slot answered, the card's type, block 0's first 16
; bytes and its last two, which are 55 AA on a card with an MBR or a FAT
; boot sector. Then RET goes back to the monitor.

        device  zxspectrum48            ; sjasmplus writes source lines (--sld) only inside a DEVICE
        org     0x8000

        include "hw.inc"

PUTHEX  equ     0x06                    ; RST 28h functions (boot ROM spec, section 7.3)

start:  ld      hl,s_start
        rst     0x18                    ; PUTS
        call    sd_init
        jr      c,error
        ld      hl,s_slot0
        ld      a,(sd_slot)
        cp      SDCON_CS0_M
        jr      z,.slot
        ld      hl,s_slot1
.slot:  rst     0x18
        ld      hl,s_sdsc
        ld      a,(sd_hc)
        or      a
        jr      z,.type
        ld      hl,s_sdhc
.type:  rst     0x18

        ld      de,0                    ; block 0
        ld      hl,0
        ld      ix,buffer
        call    sd_read
        jr      c,error
        ld      hl,s_block
        rst     0x18
        ld      hl,buffer
        ld      b,16
.first: ld      a,(hl)
        rst     0x28
        db      PUTHEX
        ld      a,' '
        rst     0x08                    ; PUTC
        inc     hl
        djnz    .first
        ld      hl,s_end
        rst     0x18
        ld      a,(buffer + 510)
        rst     0x28
        db      PUTHEX
        ld      a,(buffer + 511)
        rst     0x28
        db      PUTHEX
        ld      hl,s_nl
        rst     0x18
        ret

error:  ld      hl,s_error
        rst     0x18
        rst     0x28
        db      PUTHEX
        ld      hl,s_last
        rst     0x18
        ld      a,(sd_last)
        rst     0x28
        db      PUTHEX
        ld      hl,s_nl
        rst     0x18
        ret

s_start:  db      "SD card: ", 0
s_slot0:  db      "slot 0 (CS0), ", 0
s_slot1:  db      "slot 1 (CS1), ", 0
s_sdsc:   db      "SDSC", 13, 10, 0
s_sdhc:   db      "SDHC/SDXC", 13, 10, 0
s_block:  db      "Block 0: ", 0
s_end:    db      "... ", 0
s_error:  db      "error ", 0
s_last:   db      ", last byte ", 0
s_nl:     db      13, 10, 0

SD_WS     equ     sd_ws
        include "../../firmware/boot/sd.asm"

sd_ws:    ds      4
buffer:   ds      512
