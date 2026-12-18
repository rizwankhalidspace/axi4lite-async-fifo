# Parameterized AXI4-Lite Asynchronous FIFO (CDC)

A synthesizable, clock-domain crossing (CDC) Asynchronous FIFO wrapped in an AMBA AXI4-Lite slave interface, verified with formal mathematical proofs (`SymbiYosys` + `Z3`), strict static linting (`Verilator -Wall`), and self-checking SystemVerilog simulation.

## Architecture
- **`rtl/sync_2ff.sv`**: Parameterized 2-flip-flop CDC synchronizer with `ASYNC_REG` synthesis attributes.
- **`rtl/async_fifo.sv`**: Dual-clock Gray-code pointer FIFO with registered `wfull` and `rempty` flags (loop-free synthesis).
- **`rtl/axi4_lite_fifo.sv`**: AMBA AXI4-Lite memory-mapped peripheral wrapper with automatic write backpressure and `SLVERR` decoding.

## Register Map

| Offset | Name | Access | Description |
| :--- | :--- | :--- | :--- |
| `0x00` | `TX_DATA` | WO | Push 32-bit word into write domain (stalls `AWREADY`/`WREADY` when `wfull == 1`). |
| `0x04` | `RX_DATA` | RO | Pop oldest 32-bit word from read domain (`0x0` if `rempty == 1`). |
| `0x08` | `STATUS` | RO | Bit `[1]`: `wfull`, Bit `[0]`: `rempty`. |

## Verification Results
- **Formal Verification (`sby -f formal/async_fifo.sby`)**: `PASS` (`prove` & `cover`) — mathematically proves `$onehot0` single-bit Gray pointer transitions and bounded occupancy `(wbin - rbin) <= DEPTH` across unconstrained asynchronous clocks.
- **Static Linting (`Verilator 5.055 -Wall`)**: 0 errors, 0 warnings.
- **AXI4-Lite Simulation (`Icarus Verilog`)**: Verified reset status, burst writes/reads, pointer synchronization latency, and `SLVERR` (`2'b10`) responses.
"# axi4lite-async-fifo" 
