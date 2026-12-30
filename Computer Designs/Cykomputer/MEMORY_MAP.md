# Cykomputer Memory Map


Updated 2026-12-27. The I/O area (`$B000-$BFFF`) is packed to use the space fully, so most blocks are not power-of-two aligned.

|     Range     |  Size   | Device |
|---------------|---------|--------|
| `$0000-$3FFF` | 16   KB | Low RAM: 62256 (U19), fixed, never banked                           |
| `$4000-$AFFF` | 28   KB | High RAM: 512K SRAM (U13), banked by U22 port B                     |
| `$B000-$B00F` | 16    B | VIA 1 (U4): keyboards                                               |
| `$B010-$B01F` | 16    B | VIA 2 (U22): ASCII terminal on port A, banking on port B            |
| `$B020-$B02F` | 16    B | VIA 3 (U9): SPI cartridge                                           |
| `$B030-$B04F` | 32    B | SID 6581 (U30)                                                      |
| `$B050-$B053` | 4     B | ACIA 1 (U5): serial port 1                                          |
| `$B054-$B057` | 4     B | ACIA 2 (U11): CH376S                                                |
| `$B058-$B05B` | 4     B | ACIA 3 (U6): serial port 2                                          |
| `$B05C-$B05D` | 2     B | Interrupt Status Registers (x2)                                     |
| `$B05E-$B05F` | 2     B | Interrupt Mask Registers (x2), bit n gates status bit n             |
| `$B060-$B45F` | 1,024 B | Parallel cartridge (J15)                                            |
| `$B460-$B46F` | 16    B | Graphics slot: registers (`/Video_registerCS`)                      |
| `$B470-$B85F` | 1,008 B | Graphics slot: driver ROM window (`/GraphicsDriversCS`, read-only)  |
| `$B860-$BBDF` | 896   B | Expansion slot 1 (J1)                                               |
| `$BBE0-$BF5F` | 896   B | Expansion slot 2 (J2)                                               |
| `$BF60-$BF6F` | 16    B | VIA 4: two DE15 drive ports                                         |
| `$BF70-$BF7F` | 16    B | Math coprocessor (ATF1508)                                          |
| `$BF80-$BF83` | 4     B | RNG engine (PLD): read for a random byte, write to seed             |
| `$BF84-$BF87` | 4     B | ADC results: controller 1 X, 1 Y, 2 X, 2 Y (read-only)              |
| `$BF88-$BF88` | 1     B | Controller buttons: 4 per port (read-only)                          |
| `$BF89-$BF8F` | 7     B | Unassigned                                                          |
| `$BF90-$BF9F` | 16    B | VIA 5: user port                                                    |
| `$BFA0-$BFAF` | 16    B | PSG: SN76489AN, one write-only register at `$BFA0`                  |
| `$BFB0-$BFDF` | 48    B | Unassigned                                                          |
| `$BFE0-$BFFF` | 32    B | RTC: DS1511 (32-byte window, 256 B battery-backed RAM inside)       |
| `$C000-$FFFF` | 16   KB | ROM: AT28C256, one 16K half visible at a time, chosen by U22 port B |

## Graphics slot (J3)

The slot window `$B460-$B85F` (`/Video_slotCS`) is split by the PLD into two parts:

- `$B460-$B46F`: 16 registers, selected by `/Video_registerCS`, register number on A0-A3.
- `$B470-$B85F`: driver ROM, selected by `/GraphicsDriversCS`. The host CPU reads it directly over D0-D7 and A0-A9. It is read-only; the `ROM_BANK` register pages a larger ROM through it.

The card's own CPU (the VPU) is a coprocessor. The host sends it commands and bulk data through a FIFO on the card, and the VPU owns VRAM. Text mode is compatible with the integrated terminal: the host writes ASCII to VIA 2 (U22) port A, and the card reads the same byte from the `VIDEO_BIT0-7` lines, with `CA2` as the strobe and `CA1` as the acknowledge.

Read and write at the same offset are different registers (R/W selects which). A `-` means the half is unused (reads as `$00`; writes ignored).

| Offset | Address  | Read             | Write                       |
|--------|----------|------------------|-----------------------------|
| `$0`   | `$B460`  | `STATUS`         | `DATA` (FIFO, tag = 0)      |
| `$1`   | `$B461`  | `REPLY`          | `CMD` (FIFO, tag = 1)       |
| `$2`   | `$B462`  | `IRQ_CAUSE`      | `IRQ_ENABLE`                |
| `$3`   | `$B463`  | `CARD_ID`        | `CONTROL`                   |
| `$4`   | `$B464`  | `ROM_BANK`       | `ROM_BANK`                  |
| `$5`   | `$B465`  | `MODE`           | `IRQ_ACK` (write 1 to clear)|
| `$6`   | `$B466`  | `ERROR_CODE`     | `RASTER_COMPARE`            |
| `$7`   | `$B467`  | `FIFO_COUNT`     | `PAL_INDEX`                 |
| `$8`   | `$B468`  | `SCANLINE`       | `PAL_DATA` (auto-increments `PAL_INDEX`) |
| `$9`   | `$B469`  | `FRAME_COUNT`    | -                           |
| `$A`   | `$B46A`  | `CAPS`           | -                           |
| `$B`   | `$B46B`  | `SCRATCH`        | `SCRATCH`                   |
| `$C`   | `$B46C`  | `VRAM_ADDR_L`    | `VRAM_ADDR_L`               |
| `$D`   | `$B46D`  | `VRAM_ADDR_M`    | `VRAM_ADDR_M`               |
| `$E`   | `$B46E`  | `VRAM_ADDR_H`    | `VRAM_ADDR_H`               |
| `$F`   | `$B46F`  | `VRAM_DATA`      | `VRAM_DATA`                 |

### Register descriptions

- **`STATUS`** (R): FIFO empty, FIFO half-full, FIFO full; reply ready; VPU busy; VPU ready (boot finished); mode change in progress; text mode active; error.
- **`DATA`** (W): pushes a data byte into the FIFO, tagged as data.
- **`REPLY`** (R): the VPU's reply byte. Reading it clears "reply ready".
- **`CMD`** (W): pushes a command byte into the FIFO, tagged as a command.
- **`IRQ_ENABLE`** (W) / **`IRQ_CAUSE`** (R): FIFO half-empty or empty, reply ready, VPU error, vertical blank, raster compare. `IRQ_CAUSE` returns the pending bits.
- **`IRQ_ACK`** (W): write 1 to a bit to clear that pending interrupt.
- **`CARD_ID`** (R): constant ID and version, so the kernel can tell which card is installed.
- **`CONTROL`** (W): VPU reset, FIFO flush, video output enable, VRAM address auto-increment enable. Mode changes are requested through `CMD`, not here.
- **`ROM_BANK`** (R/W): selects which page of the driver ROM appears in `$B470-$B85F`.
- **`MODE`** (R, VPU-owned): the mode the card is actually in. Bit 7 graphics/text, bits 6-4 colour depth, bits 3-0 resolution/timing preset. The host requests a mode with a command; the VPU updates this register when the change completes.
- **`ERROR_CODE`** (R): the last error (bad command, FIFO overflow, VRAM out of range).
- **`RASTER_COMPARE`** (W): scanline at which to raise the raster interrupt.
- **`FIFO_COUNT`** (R): number of bytes in the FIFO, so the host can send a block without polling `STATUS` per byte.
- **`PAL_INDEX`** / **`PAL_DATA`** (W): direct palette writes; the index auto-increments after each `PAL_DATA` write.
- **`SCANLINE`** (R): current raster line.
- **`FRAME_COUNT`** (R): free-running frame counter.
- **`CAPS`** (R): VRAM size and feature flags (sprites, hardware scroll, supported modes).
- **`SCRATCH`** (R/W): a byte with no side effects, for bus tests and card detection.
- **`VRAM_ADDR_L/M/H`** (R/W) and **`VRAM_DATA`** (R/W): direct 24-bit VRAM window; the address increments after each `VRAM_DATA` access when auto-increment is enabled.

Not given registers (use `CMD` and `REPLY`): scroll offsets, background and border colour, sprite and tile edits, screen geometry (width, height, columns, rows), cursor position.

### Signals on J3

Control signals: `/Video_slotCS`, `/GraphicsDriversCS`, `/Video_registerCS` (still to be added), `/GFXDisable`, `PHI2`, `R/W`, `/IRQ`, `/RST`, `CA1` and `CA2` of VIA 2. Address lines A0-A9 and data lines D0-D7 go to the card; A10-A15 are not needed unless the card decodes for itself.

## RAM, ROM and banking (proposed)

- **Low RAM** (`$0000-$3FFF`) is the 62256 and is always visible. Zero page, the stack, interrupt trampolines and the cartridge-overlay stub live here. The 62256 is 32 KB, so A14 is tied low and half the chip is unused.
- **High RAM** (`$4000-$AFFF`, 28 KB) comes from the 512K SRAM. SRAM address = `{bank, CPU A14-A0}`: 16 banks of 32 KB with 4 bank bits, using 28 KB of each 32 KB bank.
- **U22 port B** (proposed): PB0-PB3 RAM bank, PB4 ROM half, PB5 cartridge-ROM overlay. PB4 and PB5 need pull-downs so reset selects the boot half with no overlay. Write the output register before the direction register to avoid glitches.
- **Boot order:** the first ROM half initializes the hardware, tries a header read from the serial cartridge (no detect pin: signature, length, checksum, timeout), then checks the parallel cartridge detect pin, then sets the overlay and jumps through the cartridge's reset vector. The overlay latch clears on `/RST`.
- **Overlay:** the motherboard ROM's chip enable and the cartridge ROM enable are mutually exclusive, decided in the PLD. A cartridge must supply its own vectors at `$FFFA-$FFFF`.

## Controller ports, user port and sound (notes)

- **ADC results:** four ADC0804 readings (through a 74HC4052 mux, stepped by the PLD) are held in PLD registers, so reads are fast and never half-updated.
- **Button register:** bits 0-3 are controller 1 buttons 1-4, bits 4-7 are controller 2 buttons 1-4 (74HC244 inputs with pull-ups).
- **PSG:** the SN76489AN has no read-back, so one address is enough. It needs a fixed clock, not the switched CPU clock.
