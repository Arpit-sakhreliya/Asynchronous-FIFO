# Parameterized Asynchronous FIFO — UVM Verification Environment

---

## 1. Overview

This project implements a complete **UVM-based functional verification environment** for a parameterized Asynchronous FIFO (First-In First-Out) buffer designed in SystemVerilog. The DUT supports independent read and write clock domains, making it a classic Clock Domain Crossing (CDC) design challenge.

**Verification Objective:**  
Ensure the DUT correctly stores and retrieves data in FIFO order across asynchronous clock domains, handles boundary conditions (full/empty), protects against overflow/underflow, and recovers cleanly from asynchronous reset — all verified through a structured UVM environment with 100% functional coverage closure.

---

## 2. DUT — Design Under Test

### Functional Description

`async_fifo` is a parameterized dual-clock FIFO that transfers data safely between two unrelated clock domains using **Gray-code pointer synchronization** (Clifford Cummings methodology). Binary write and read pointers are encoded to Gray code before crossing clock domains via **2-flop metastability synchronizers**. Full and empty flags are registered outputs, ensuring glitch-free status signaling.

### Parameters

| Parameter | Default | Description |
|-----------|---------|-------------|
| `WIDTH` | 8 | Data bus width in bits |
| `DEPTH` | 8 | FIFO depth in entries (must be power of 2) |

### Port Interface

| Port | Direction | Domain | Description |
|------|-----------|--------|-------------|
| `wr_clk` | Input | Write | Write clock |
| `wr_en` | Input | Write | Write enable |
| `data_in[WIDTH-1:0]` | Input | Write | Write data bus |
| `full` | Output | Write | FIFO full flag (registered) |
| `wr_ack` | Output | Write | Write acknowledge — pulses 1 cycle after successful write |
| `rd_clk` | Input | Read | Read clock |
| `rd_en` | Input | Read | Read enable |
| `data_out[WIDTH-1:0]` | Output | Read | Read data bus (registered, 1-cycle latency) |
| `empty` | Output | Read | FIFO empty flag (registered) |
| `valid_out` | Output | Read | Read valid — pulses 1 cycle after successful read |
| `reset` | Input | Both | Active-low asynchronous reset |

### Key Design Behaviors Verified

- **Gray-code CDC:** Pointers cross clock domains encoded in Gray code with 2-flop synchronizers
- **Full detection:** Write Gray pointer with top 2 bits inverted matches synchronized read Gray pointer (Cummings 2-bit inversion rule)
- **Empty detection:** Read Gray pointer exactly matches synchronized write Gray pointer
- **Overflow protection:** Writes silently blocked when `full=1`; `wr_ack` de-asserted
- **Underflow protection:** Reads silently blocked when `empty=1`; `valid_out` de-asserted
- **Asynchronous reset:** Both pointer domains reset independently; FIFO clears to empty

---

## 3. UVM Testbench Architecture

```
fifo_tb_top  (SystemVerilog top-level module)
│
├── fifo_if           (SystemVerilog interface — dual clocking blocks)
├── async_fifo DUT
│
└── UVM Root
    └── fifo_env  (uvm_env)
        ├── fifo_agent  (uvm_agent — active)
        │   ├── uvm_sequencer #(fifo_transaction)
        │   ├── fifo_driver
        │   └── fifo_monitor
        ├── fifo_scoreboard
        └── fifo_coverage
```

### Component Descriptions

**`fifo_if`**  
SystemVerilog interface bundling all DUT signals. Contains two clocking blocks (`wr_cb` @ `wr_clk`, `rd_cb` @ `rd_clk`) with `input #1step / output #1` skew to eliminate setup/hold races at the TB boundary. Passed via `uvm_config_db` with wildcard path `"*"` so all components including the test class itself can retrieve it.

**`fifo_transaction` (uvm_sequence_item)**  
Carries both stimulus fields (`trans_type`, `data_in`, `wr_en`, `rd_en`, `delay_cycles`) and response/observed fields (`data_out`, `full`, `empty`, `wr_ack`, `valid_out`). Four transaction types: `WRITE`, `READ`, `WRITE_READ`, `IDLE`. All fields declared before `uvm_object_utils_begin` for UVM 1.1d/1.2 macro compatibility.

**`fifo_driver`**  
Receives transactions from the sequencer and drives them to the DUT via the interface clocking blocks. Applies initial reset for 8 `wr_clk` cycles. For `WRITE_READ` transactions, spawns parallel threads via `fork/join` to drive both clock domains simultaneously. Drives `wr_en`/`data_in` on `wr_cb` and `rd_en` on `rd_cb`.

**`fifo_monitor`**  
Runs two independent threads via `fork/join_none`:
- **Write monitor:** Samples `@(posedge wr_clk)` in the Active region (zero delay) — before the NBA region updates `full` and before the clocking block releases `data_in`. Triggers on `wr_en=1 && full=0`.
- **Read monitor:** Samples `@(posedge rd_clk) + #1` (post-NBA) — triggers on `valid_out=1` when `data_out` is stable. Both threads broadcast to `wr_ap` and `rd_ap` analysis ports.

**`fifo_agent`**  
Active agent composing driver, monitor, and sequencer. Exposes `wr_ap` and `rd_ap` forwarded from the monitor for environment-level connections.

**`fifo_scoreboard`**  
Implements a software reference model as a `logic[$]` queue. `write_write()` pushes `data_in` when a write is observed. `write_read()` pops the expected value and compares against `data_out`. Reports per-transaction PASS/FAIL and a final summary. Provides a `flush()` method for post-reset ref-model synchronization.

**`fifo_coverage`**  
Four covergroups sampling observed transactions. Covergroup instances are constructed after non-null dummy handles are assigned to `wr_trans`/`rd_trans` — required for QuestaSim to avoid SIGSEGV during bin expression evaluation at construction time.

### Data Flow

```
Sequences → Sequencer → Driver → DUT (via fifo_if)
                                    ↓
                             Monitor (passive sampling)
                             ↙               ↘
                      wr_ap                 rd_ap
                     ↙    ↘              ↙      ↘
              Scoreboard  Coverage  Scoreboard  Coverage
              (write_write)         (write_read)
```

---

## 4. Verification Strategy

### Stimulus Approach

| Stimulus Type | Applied In |
|---|---|
| **Directed** | `fifo_directed_cov_seq` — explicitly writes `0x00`, `0xFF`, `0xAA`, `0x55`, `0x7F/0x80`, boundary range values |
| **Constrained Random** | `fifo_stress_seq` — 500 randomized transactions with weighted `trans_type` distribution (35% write, 35% read, 20% R/W, 10% idle) |
| **Scenario-directed** | Fill/drain, overflow, underflow, and reset sequences targeting specific corner cases |

### Monitor Sampling — Critical Design Decision

The write monitor samples at `@(posedge wr_clk)` with **zero delay** (Active region). This is architecturally necessary because:
- `full` is a registered DUT output updated in the **NBA region**
- `data_in` is released by the clocking block at `posedge + 1ns`
- Sampling after either event causes missed or corrupted observations

### Checking Mechanism

- **Scoreboard:** Reference model queue mirrors expected FIFO state. Every observed read is checked against the popped expected value. Detects data corruption, ordering violations, and spurious reads.
- **Overflow guard:** Scoreboard flags if ref-model size exceeds `FIFO_DEPTH` — indicates RTL wrote past full.
- **Underflow guard:** Scoreboard flags reads observed when ref-model is empty — indicates RTL read past empty.
- **Reset synchronization:** `flush()` discards stale ref-model entries after reset assertion, preventing false mismatches.

---

## 5. Test Cases

| Test | Objective | Functionality Verified |
|------|-----------|----------------------|
| `fifo_write_only_test` | 16 back-to-back writes | Write path, pointer increment, `wr_ack` assertion |
| `fifo_read_only_test` | 8 reads on empty FIFO | Underflow protection, `valid_out` stays low, `empty` flag |
| `fifo_fill_drain_test` | 3× fill-to-full then drain-to-empty cycles + directed coverage | FIFO ordering, pointer wraparound, full/empty transitions, all data bins |
| `fifo_simultaneous_test` | 24 concurrent read+write ops after half-fill | Simultaneous R/W in dual clock domains, pointer consistency under concurrent access |
| `fifo_full_cond_test` | Fill to full, attempt 4 overflow writes, drain | Overflow protection — no data corruption after blocked writes |
| `fifo_empty_cond_test` | Write half capacity, drain, attempt 4 underflow reads | Underflow protection — `valid_out` blocked, no spurious data |
| `fifo_reset_test` | Write 4 entries, assert reset mid-operation, write+read 8 fresh entries | Asynchronous reset clears both pointer domains; clean recovery verified |
| `fifo_stress_test` | 500 constrained-random transactions + directed coverage pass | Broad random coverage, data integrity under varied traffic patterns, all coverage bins |

---

## 6. Coverage

### Functional Covergroups

**`cg_write`** — Samples on every successful write (`wr_en=1 && full=0`)

| Coverpoint | Bins |
|---|---|
| `cp_data_in` | `zeros(0x00)`, `all_ones(0xFF)`, `alt_aa(0xAA)`, `alt_55(0x55)`, `low[0x01:0x3F]`, `mid[0x40:0xBF]`, `high[0xC0:0xFE]` |
| `cp_wr_ack` | `ack_asserted` |
| `cp_write_not_full` | `normal_write` |

**`cg_read`** — Samples on every successful read (`valid_out=1`)

| Coverpoint | Bins |
|---|---|
| `cp_data_out` | Same 7 bins as `cp_data_in` |
| `cp_valid` | `valid_asserted` |
| `cp_empty_at_read` | `fifo_had_data(0)`, `fifo_now_empty(1)` |

**`cg_data_boundary`** — Verifies special patterns written AND read back

| Coverpoint | Bins |
|---|---|
| `cp_special_wr` | `zero_byte`, `max_byte`, `walk_aa`, `walk_55`, `mid_val(0x7F/0x80)` |
| `cp_special_rd` | Same 5 bins — confirms data integrity through the FIFO |

**`cg_fifo_fullness`** — Covers FIFO boundary state transitions

| Coverpoint | Bins |
|---|---|
| `cp_write_state` | `write_when_not_full` |
| `cp_read_state` | `read_with_data`, `read_last_item` |

> **Note on removed bins:** `full_hit` in the write covergroup and `WRITE_READ/IDLE` transaction type bins were removed as structurally unreachable — the monitor only fires when `full=0` (by design), and assigns `WRITE` or `READ` to all transactions it creates.

### Coverage Results

| Covergroup | Status |
|---|---|
| `cg_write` | **100%** |
| `cg_read` | **100%** |
| `cg_data_boundary` | **100%** |
| `cg_fifo_fullness` | **100%** |
| **TOTAL** | **100%** |

---

## 7. Simulation Results

### Per-Test Summary

| Test | Writes | Reads | Passes | Errors | Status |
|------|--------|-------|--------|--------|--------|
| `fifo_stress_test` | 281 | 281 | 281 | 0 | ✅ PASSED |
| `fifo_full_cond_test` | 32 | 32 | 32 | 0 | ✅ PASSED |
| `fifo_empty_cond_test` | 28 | 28 | 28 | 0 | ✅ PASSED |
| `fifo_simultaneous_test` | 48 | 48 | 48 | 0 | ✅ PASSED |
| `fifo_reset_test` | 36 | 32 | 32 | 0 | ✅ PASSED |
| `fifo_fill_drain_test` | 24 | 24 | 24 | 0 | ✅ PASSED |

> Reset test: 36 writes counted (4 pre-reset + 8 post-reset + 24 directed) vs 32 reads (8 post-reset + 24 directed). The 4 pre-reset writes are discarded on reset — correct and expected behavior.

### Key Observations

- **Gray-code CDC verified:** 100MHz write clock / 73MHz read clock (truly asynchronous ratio) with zero data corruption across all tests
- **FIFO ordering intact:** Every `write_write → write_read` comparison matched through all 3 fill-drain cycles and 500 stress transactions
- **Boundary conditions clean:** Overflow and underflow attempts produced zero spurious writes/reads in the DUT
- **Reset recovery clean:** Post-reset FIFO behaves as freshly initialized — pointers reset in both domains confirmed by subsequent correct fill-drain operation
- **UVM_ERROR: 0, UVM_FATAL: 0** across all 8 test runs

### Bugs Found and Resolved During Development

| Bug | Root Cause | Fix |
|---|---|---|
| Monitor missing 8th write | `#1` delay placed monitor in NBA region — `full` already updated, `data_in` released | Moved write monitor to Active region (zero delay) |
| Fill sequence writing `0,1,0,1` | `logic'(i)` is a 1-bit cast — truncates `int i` | Changed to `do_write(i)` — int auto-promotes to `logic[FIFO_WIDTH-1:0]` |
| SIGSEGV in coverage | Covergroups constructed before `wr_trans/rd_trans` initialized | Allocate dummy transaction objects before `cg = new()` |
| `fifo_reset_test: vif not found` | `config_db::set` used path `"uvm_test_top.*"` — excludes the test class itself | Changed to wildcard path `"*"` |
| Post-reset scoreboard mismatches | Pre-reset ref-model entries not flushed after reset | Added `flush()` method; called explicitly in reset test |
| UVM 1.1d macro errors | `-L questa_uvm_pkg` resolves to `mtiUvm (UVM 1.1d)` on this server | Compile UVM 1.2 from source as Step 0 in Makefile |

---

## 8. How to Run

### Requirements

- **Simulator:** QuestaSim 2023.2 (Linux x86_64)
- **Language:** SystemVerilog + UVM 1.2 (compiled from source — included in QuestaSim installation)
- QuestaSim must be on `$PATH` (`which vsim` must resolve correctly)

### Directory Structure

```
async_fifo_uvm/
├── design/
│   └── async_fifo.sv          ← RTL (DUT)
├── verification/
│   ├── fifo_if.sv             ← SystemVerilog interface
│   ├── fifo_pkg.sv            ← UVM package (includes all components)
│   ├── fifo_transaction.sv
│   ├── fifo_sequences.sv
│   ├── fifo_driver.sv
│   ├── fifo_monitor.sv
│   ├── fifo_agent.sv
│   ├── fifo_coverage.sv
│   ├── fifo_scoreboard.sv
│   ├── fifo_env.sv
│   ├── fifo_tests.sv
│   └── fifo_tb_top.sv
├── do_files/
│   └── run_sim.do
└── Makefile
```

### Compile

```bash
cd async_fifo_uvm
make compile
```

Compilation order: UVM 1.2 source → RTL → Interface → UVM Package → TB Top.

### Run Individual Tests

```bash
make run TEST=fifo_fill_drain_test
make run TEST=fifo_stress_test
make run TEST=fifo_full_cond_test
make run TEST=fifo_empty_cond_test
make run TEST=fifo_simultaneous_test
make run TEST=fifo_reset_test
make run TEST=fifo_write_only_test
make run TEST=fifo_read_only_test
```

### Run All Tests

```bash
make run_all
```

### Additional Options

```bash
# Increase verbosity
make run TEST=fifo_stress_test VERB=UVM_HIGH

# Fix random seed for reproducibility
make run TEST=fifo_stress_test SEED=42

# Open waveform GUI
make gui TEST=fifo_fill_drain_test

# Full rebuild
make clean && make compile
```

### Available Tests

| Make Target | Description |
|---|---|
| `fifo_write_only_test` | Back-to-back writes |
| `fifo_read_only_test` | Reads on empty FIFO |
| `fifo_fill_drain_test` | Fill/drain cycles + directed coverage |
| `fifo_simultaneous_test` | Concurrent read+write |
| `fifo_full_cond_test` | Overflow protection |
| `fifo_empty_cond_test` | Underflow protection |
| `fifo_reset_test` | Mid-operation reset recovery |
| `fifo_stress_test` | 500 random transactions + directed coverage |

---

*Verification environment developed and validated on QuestaSim 2023.2 — UVM 1.2 compiled from source.*
