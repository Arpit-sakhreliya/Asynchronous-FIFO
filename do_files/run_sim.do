# ==============================================================================
# File : run_sim.do
# QuestaSim 2023.2 simulation script — Async FIFO UVM
#
# ROOT CAUSE FIX:
#   Do NOT compile uvm_pkg.sv from source.
#   QuestaSim 2023.2 ships UVM pre-compiled as 'questa_uvm_pkg'.
#   Use -L questa_uvm_pkg to link it and +incdir to find uvm_macros.svh.
#
# Run from the async_fifo_uvm/ directory:
#   vsim -do do_files/run_sim.do
#   vsim -do do_files/run_sim.do +UVM_TESTNAME=fifo_fill_drain_test
# ==============================================================================

# --- Configuration -----------------------------------------------------------
quietly set DESIGN_DIR  "../design"
quietly set VERIF_DIR   "../verification"
quietly set UVM_TEST    "fifo_stress_test"
quietly set UVM_VERB    "UVM_MEDIUM"

# Auto-detect QuestaSim root (same folder as the running vsim binary)
quietly set QUESTA_HOME [file dirname [file dirname [info nameofexecutable]]]
quietly set UVM_INCDIR  "+incdir+${QUESTA_HOME}/verilog_src/uvm-1.2/src"

# Override test from command-line +UVM_TESTNAME if present
# (vsim passes +args through to the do file environment)

# --- Create work library -----------------------------------------------------
if {[file exists work]} { vdel -all }
vlib work
vmap work work

# --- Shared compile flags ----------------------------------------------------
# -L questa_uvm_pkg  : link pre-compiled UVM (DO NOT compile uvm_pkg.sv)
# UVM_INCDIR         : find uvm_macros.svh
# +incdir+VERIF_DIR  : find fifo_*.sv `included in fifo_pkg.sv
quietly set VLOG_FLAGS "-sv -suppress 2583 -suppress 2181 -L questa_uvm_pkg \
    ${UVM_INCDIR} +incdir+${VERIF_DIR}"

# === Step 1 : RTL ============================================================
echo "--- \[1/4\] Compiling RTL"
eval vlog $VLOG_FLAGS ${DESIGN_DIR}/async_fifo.sv

# === Step 2 : Interface ======================================================
echo "--- \[2/4\] Compiling Interface"
eval vlog $VLOG_FLAGS ${VERIF_DIR}/fifo_if.sv

# === Step 3 : UVM Package ====================================================
echo "--- \[3/4\] Compiling UVM Package"
eval vlog $VLOG_FLAGS ${VERIF_DIR}/fifo_pkg.sv

# === Step 4 : TB Top =========================================================
echo "--- \[4/4\] Compiling TB Top"
eval vlog $VLOG_FLAGS ${VERIF_DIR}/fifo_tb_top.sv

echo "============================================================"
echo " Compilation complete"
echo "============================================================"

# === Simulate ================================================================
echo " Running test : $UVM_TEST"
echo " Verbosity    : $UVM_VERB"

vsim -c \
     -L questa_uvm_pkg \
     +UVM_NO_RELNOTES \
     +UVM_TESTNAME=${UVM_TEST} \
     +UVM_VERBOSITY=${UVM_VERB} \
     fifo_tb_top

run -all

echo "============================================================"
echo " Simulation complete"
echo "============================================================"

quit -f
