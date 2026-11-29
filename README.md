# colibri-verilog

Verilog port of CERN's [Colibri](https://gitlab.cern.ch/colibri/colibri) HDL library.

> **Note:** `colibri-verilog` is an independent community project. It is not affiliated with, maintained by, or endorsed by CERN, the LHCb collaboration, or the original Colibri authors.

## Current Scope

This repository is currently focused on porting the `src/memory` modules from the original VHDL library to Verilog/SystemVerilog, so they can be synthesized and simulated in open-source EDA toolchains like Yosys and Verilator.

## Progress

**colibri.memory:** `[████████░░░░░] 8/13`

## Modules

| File | Description |
|---|---|
| `rom.v` | Read-only memory, with hex file initialization |
| `ram.v` | Single-port RAM with optional input/output registers and write-first/read-first mode |
| `simple_dpram.v` | Simple dual-port RAM wrapper. Picks the Xilinx or Altera version with `g_IMPL_STYLE` (`` `VIVADO `` or `` `QUARTUS ``) |
| `simple_dpram_xilinx.v` | Xilinx-style simple dual-port RAM, separate read/write clocks, optional mixed port widths |
| `simple_dpram_altera.v` | Altera-style simple dual-port RAM, separate read/write clocks, optional mixed port widths |
| `simple_dpram_be.v` | Simple dual-port RAM with per-byte write enable |
| `true_dpram.v` | True dual-port RAM wrapper. Picks the Xilinx or Altera version with `g_IMPL_STYLE` (`` `VIVADO `` or `` `QUARTUS ``) |
| `true_dpram_xilinx.v` | Xilinx-style true dual-port RAM, two independent read/write ports with separate clocks, optional mixed port widths and write-first/read-first mode |
| `true_dpram_altera.v` | Altera-style true dual-port RAM, two independent read/write ports with separate clocks, optional mixed port widths |
| `ring_buffer.sv` | RAM-based simple ring buffer (SystemVerilog) |
| `fifo.v` | Single-clock FIFO with optional first-word-fall-through and input/output width conversion (up and down) |
| `gearbox.v` | Valid/ready stream width converter, used by `fifo.v` for width conversion. Helper module, not one of the 13 memory modules |

## Status

All 13 modules of the original `src/memory` directory:

| Module | Ported | Tested |
|---|:---:|:---:|
| `rom` | ✅ | ✅ |
| `ram` | ✅ | ❌ |
| `simple_dpram` | ✅ | ❌ |
| &nbsp;&nbsp;↳ `simple_dpram_xilinx` | ✅ | ❌ |
| &nbsp;&nbsp;↳ `simple_dpram_altera` | ✅ | ❌ |
| `simple_dpram_be` | ✅ | ❌ |
| `true_dpram` | ✅ | ❌ |
| &nbsp;&nbsp;↳ `true_dpram_xilinx` | ✅ | ❌ |
| &nbsp;&nbsp;↳ `true_dpram_altera` | ✅ | ❌ |
| `bicam` | ✅ | ❌ |
| `fifo` | ✅ | ❌ |
| `cc_fifo` | ❌ | ❌ |
| `cc_ram_fifo` | ❌ | ❌ |
| `packet_fifo` | ❌ | ❌ |
| `packet_cc_fifo` | ❌ | ❌ |
| `packet_cc_ram_fifo` | ❌ | ❌ |
| `ring_buffer` | ✅ | ❌ |

Ported: 8/13. Tested: 1/13. The indented `↳` rows are implementation variants of the wrapper above them and are not counted separately.

`mem_pkg` (the VHDL helper package for memory initialization) is not ported as a module. Its job is covered by `$readmemh` and localparams inside each Verilog file.

`gearbox` is not part of `src/memory`, so it is not counted in the progress numbers. It is ported only because `fifo` instantiates it when the input and output widths differ.

## Notes

- `simple_dpram.v` needs both `simple_dpram_xilinx.v` and `simple_dpram_altera.v` in the project. `true_dpram.v` likewise needs `true_dpram_xilinx.v` and `true_dpram_altera.v`. These four files live in `src/memory/optimized/`.
- The Xilinx and Altera variants use SystemVerilog features (`$error`/`$info` in generate blocks, and packed arrays in the Altera ones). Set your tool to SystemVerilog mode, or rename the files to `.sv`.
- `fifo.v` needs `gearbox.v` in the project, even when both widths are equal (the instance is only elaborated when the widths differ, but some tools still want the file present).
- `fifo.v` replaces the VHDL shared-variable memory with an explicit write-first bypass, so a read of the address being written in the same cycle returns the new data, matching the VHDL behavior. It requires `g_NUM_WORDS >= 2`.
- Memory init files are hex, one word per line. For the Xilinx versions a word is the narrower port's width. For the Altera versions a word is the full wider-port width.
- Only `rom.v` has a testbench so far (`sim/memory/tb_rom.v`). The other ports, including `fifo.v` and `gearbox.v`, have not been verified against the original VHDL yet, and testbenches are still to be added.

## Attribution & License

This project is a derivative work based on the Colibri library developed by Alberto Perro, Mitja Vodnik, and contributors at CERN.

* **Original Work:** Copyright © CERN
* **License:** CERN-OHL-W-2.0
* All original copyright headers and SPDX identifiers are retained within the translated source files. See the `LICENSE` file for the full legal text.
