# Pipelined MIPS Processor with Dynamic Frequency Scaling

A fully functional **5-stage pipelined MIPS processor** written in SystemVerilog, extended with a custom **Dynamic Frequency Scaling (DFS)** system that throttles the clock based on how busy the pipeline actually is — saving power automatically when the workload drops.

Built as part of coursework (IE2025012). Simulated and verified with Icarus Verilog.

---

## What's Inside

The processor implements the classic MIPS pipeline — Fetch, Decode, Execute, Memory, Writeback — with full hazard handling and data forwarding. On top of that sits a DFS unit that watches the pipeline in real time and scales the clock down to 50% or 25% speed when it detects too many idle cycles.

**Supported instructions:** `add`, `sub`, `and`, `or`, `slt`, `addi`, `lw`, `sw`, `beq`, `j`

**Hazards handled:**
- Load-use stalls (detected and resolved with a 1-cycle pipeline freeze)
- Data hazards (resolved via EX/MEM and MEM/WB forwarding — no stall needed)
- Control hazards (branch/jump resolved with a 1-cycle flush bubble)

---

## Project Structure

```
├── High.txt                    # MIPS program: dense arithmetic, no stalls — triggers FULL mode (100% freq)
├── Med.txt                     # MIPS program: useful instructions interleaved with NOPs — triggers MED mode (~50% freq)
├── Low.txt                     # MIPS program: mostly NOPs + infinite loop — triggers LOW mode (~25% freq)
│
├── README.md                   # Project documentation and usage guide
│
├── ie2025012_controller.sv     # Instruction decoder: opcode → control signals (maindec + aludec)
├── ie2025012_datapath.sv       # Five-stage pipeline (IF/ID/EX/MEM/WB) with forwarding muxes and pipeline registers
├── ie2025012_dfs.sv            # Workload detector (8-cycle window), DFS FSM with hysteresis, latch-based clock gate
├── ie2025012_hazard.sv         # Load-use stall detection, branch/jump flush, EX/MEM and MEM/WB forwarding
├── ie2025012_memfile.dat       # Active instruction memory — replace with High/Med/Low.txt to switch DFS mode
├── ie2025012_mips.sv           # Top-level: wires processor, DFS, hazard unit, and performance monitor together
├── ie2025012_perf.sv           # Cycle counter, active-tick counter, idle-tick counter (runs on ungated clock)
├── ie2025012_primitives.sv     # ALU, register file, adder, sign-extender, shift-left-2, mux2, mux3
└── ie2025012_tb.sv             # Testbench: drives clock/reset, models instruction and data memory, prints DFS report
```

---

## How the DFS Works

Every clock cycle, a **workload detector** checks whether the pipeline did anything useful. A cycle is counted as *wasted* if:
- the pipeline stalled (load-use hazard), or
- a bubble was flushed (branch/jump taken), or
- the fetched instruction was a zero word (NOP).

It keeps a **sliding 8-cycle window** and counts how many of the last 8 cycles were wasted. That count maps to one of three load levels:

| Waste count (last 8 cycles) | Load level | Clock mode | Effective frequency |
|---|---|---|---|
| 0 – 2 | High | FULL | 100% |
| 3 – 5 | Medium | MED | 50% |
| 6 – 8 | Low | LOW | 25% |

A **hysteresis counter** (4 cycles) prevents the system from bouncing between modes on a single stall — the load level has to be stable for 4 consecutive cycles before the mode actually changes.

The **clock gate** is a latch-based AND gate. The enable signal is sampled only while the clock is low, so it can never create a glitch mid-pulse. In a real chip this maps to an ICG (Integrated Clock Gate) cell.

---

## Getting Started

### Requirements

- [Icarus Verilog](https://github.com/steveicarus/iverilog) `>= 11.0`
- (Optional) [GTKWave](https://gtkwave.sourceforge.net/) for waveform viewing

Install on Ubuntu/Debian:
```bash
sudo apt install iverilog gtkwave
```

Install on macOS (Homebrew):
```bash
brew install icarus-verilog gtkwave
```


### Running the program

```bash
iverilog -g2012 -o mpw_sim ie2025012_controller.sv ie2025012_datapath.sv ie2025012_dfs.sv ie2025012_hazard.sv ie2025012_mips.sv ie2025012_perf.sv ie2025012_primitives.sv ie2025012_tb.sv
```
The testbench reads the instructions from "ie2025012_memfile.dat", so make sure to update it before running the program.

> **Important:** the `-g2012` flag is required. The code uses `logic`, `always_ff`, and other SystemVerilog-2012 constructs that older flags won't accept.

---

## Test Results

Each workload program was loaded through `ie2025012_memfile.dat`, and the common testbench automatically printed the DFS statistics and final mode.

```text
==============================================
  FULL-mode DFS Report
==============================================
  Total cycles : 80
  Active ticks : 80
  Idle ticks   : 0
  Eff. freq    : 100.0%
  DFS mode     : 2  (2=FULL 1=MED 0=LOW)
----------------------------------------------
  RESULT: PASS -- DFS settled in FULL mode
==============================================

==============================================
  MED-mode DFS Report
==============================================
  Total cycles : 100
  Active ticks : 56
  Idle ticks   : 44
  Eff. freq    : 56.0%
  DFS mode     : 1  (2=FULL 1=MED 0=LOW)
----------------------------------------------
  RESULT: PASS -- DFS settled in MED mode
==============================================

==============================================
  LOW-mode DFS Report
==============================================
  Total cycles : 150
  Active ticks : 46
  Idle ticks   : 104
  Eff. freq    : 30.7%
  DFS mode     : 0  (2=FULL 1=MED 0=LOW)
----------------------------------------------
  RESULT: PASS -- DFS settled in LOW mode
==============================================
```

### How each workload program triggers its DFS mode

#### FULL workload → FULL mode (`dfs_mode = 2`)

The instruction memory is filled entirely with valid arithmetic instructions such as `add`, `sub`, `and`, `or`, and `slt`. Since there are no `NOP` instructions (`00000000`), the pipeline remains active almost every cycle. The workload detector therefore observes very few wasted cycles, causing the DFS controller to settle in FULL mode.

---

#### MED workload → MED mode (`dfs_mode = 1`)

The program alternates between a valid arithmetic instruction and a `NOP` (`00000000`). This creates a balanced active/idle pattern in the pipeline. Approximately half the cycles perform useful work while the remaining cycles are idle, producing a medium workload level that falls within the MED DFS threshold range.

---

#### LOW workload → LOW mode (`dfs_mode = 0`)

The program contains one valid arithmetic instruction followed by multiple consecutive `NOP`s. Most pipeline cycles are therefore idle. The workload detector records a high number of wasted cycles in each monitoring window, so the DFS controller reduces the operating frequency and settles in LOW mode.

---

The forwarding unit feeds EX/MEM and MEM/WB results back into the EX stage muxes, so back-to-back dependent instructions run at full speed. The only unavoidable stall is a `lw` followed immediately by a use of the loaded register — the data simply isn't out of memory yet.

---

## Module Reference

| Module | File | Purpose |
|---|---|---|
| `alu` | primitives | 32-bit ALU: AND, OR, ADD, SUB, SLT |
| `regfile` | primitives | 32×32-bit register file, $zero hardwired |
| `signext` | primitives | 16→32 bit sign extension |
| `sl2` | primitives | Left-shift by 2 (branch offset scaling) |
| `mux2` / `mux3` | primitives | Parameterised width multiplexers |
| `controller` | controller | Top-level decode: wraps maindec + aludec |
| `maindec` | controller | Opcode → control signals (9 signals from one case) |
| `aludec` | controller | Funct / aluop → 3-bit ALU control |
| `datapath` | datapath | All 5 pipeline stages and their registers |
| `hazard_unit` | hazard | Load-use stall detection + flush generation |
| `forward_unit` | hazard | EX/MEM and MEM/WB forwarding logic |
| `workload_detector` | dfs | 8-cycle sliding window waste counter |
| `dfs_controller` | dfs | Hysteresis FSM + skip counter → clk_enable |
| `clk_gate` | dfs | Latch-based glitch-free clock gate |
| `perf_monitor` | perf | Cycle, active-tick, and idle-tick counters |
| `mips` | mips | Top-level wiring: connects all modules |

---

## Notes

- Memory is word-addressed. The PC and ALU result are shifted right by 2 bits (`[31:2]`) when indexing instruction and data memory arrays in the testbench.
- The performance monitor runs on the **ungated** clock, so `total_cycles` counts real wall-clock cycles regardless of what DFS mode is active.
