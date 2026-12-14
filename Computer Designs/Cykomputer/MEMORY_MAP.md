# Cykomputer Memory Map


Final as of 2026-12-14. The I/O area (`$B000-$BFFF`) is packed to use the space fully, so most blocks are not power-of-two aligned.

| Range | Size | Device |
|---|---|---|
| `$0000-$AFFF` | 44K | RAM: one 128K SRAM, banked by U22 port B |
| `$B000-$B00F` | 16 B | VIA 1 (U4): keyboards |
| `$B010-$B01F` | 16 B | VIA 2 (U22): ASCII terminal on port A, banking on port B |
| `$B020-$B02F` | 16 B | VIA 3 (U9): SPI cartridge |
| `$B030-$B04F` | 32 B | SID 6581 (U30) |
| `$B050-$B053` | 4 B | ACIA 1 (U5): serial port 1 |
| `$B054-$B057` | 4 B | ACIA 2 (U11): CH376S |
| `$B058-$B05B` | 4 B | ACIA 3 (U6): serial port 2 |
| `$B05C-$B05F` | 4 B | Unassigned |
| `$B060-$B45F` | 1,024 B | Parallel cartridge (J15) |
| `$B460-$B85F` | 1,024 B | Graphics slot |
| `$B860-$BBDF` | 896 B | Expansion slot 1 (J1) |
| `$BBE0-$BF5F` | 896 B | Expansion slot 2 (J2) |
| `$BF60-$BF6F` | 16 B | VIA 4: two DE15 drive ports |
| `$BF70-$BF7F` | 16 B | Math coprocessor (ATF1508) |
| `$BF80-$BFFF` | 128 B | Unassigned |
| `$C000-$FFFF` | 16K | ROM: AT28C256, one 16K half visible at a time, chosen by U22 port B |

## Not decided yet

- **Bank switching:** the map only fixes that U22 port B does it, for both RAM and ROM. Which part of RAM is banked, the bank size, and what each port B bit does are still open.
- **`$B05C-$B05F`** (4 B) and **`$BF80-$BFFF`** (128 B) have no device.

## Notes

- **Address decoding:** two ATF22V10C PLDs decode the map. The math chip's CPLD may decode its own block.
- **Slots:** the expansion slots and the graphics slot are decoded as blocks. A card in a slot sees offsets from the start of its block, which is not on a 1K boundary for the cartridge and slots, so card designs must account for the shift.
- **Out of date:** `cykos.s`, `cykomputer.cfg` and `wozmon.s` still describe the old map. Wozmon writes characters to `$B011`, and the I/O size in the linker config is a single 4K block.
