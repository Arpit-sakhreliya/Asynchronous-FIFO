# ==============================================================================
# Makefile : Async FIFO UVM Testbench — QuestaSim 2023.2
#
# ROOT CAUSE FIX:
#   "-L questa_uvm_pkg" on this server resolves to mtiUvm (UVM 1.1d built-in).
#   UVM 1.1d has different macro APIs — record_field_int, print_field_int,
#   and uvm_analysis_imp_decl do not exist or have different signatures.
#
#   SOLUTION: Compile UVM 1.2 from source as Step 0.
#   The UVM 1.2 source tree is already on the server at:
#   $(QUESTA_HOME)/verilog_src/uvm-1.2/src/uvm_pkg.sv
#
#   After compiling UVM 1.2 into the local work library, all subsequent
#   vlog and vsim commands find UVM 1.2 there — no -L flag needed.
# ==============================================================================

VLOG := vlog
VSIM := vsim
VLIB := vlib

# ---------------------------------------------------------------------------
# Auto-detect QuestaSim root from PATH
# ---------------------------------------------------------------------------
QUESTA_HOME := $(shell dirname $$(dirname $$(which vsim)))

# UVM 1.2 source — compile this ourselves into work
UVM_SRC  := $(QUESTA_HOME)/verilog_src/uvm-1.2/src
UVM_PKG  := $(UVM_SRC)/uvm_pkg.sv

# ---------------------------------------------------------------------------
# Project paths
# ---------------------------------------------------------------------------
DESIGN_DIR := design
VERIF_DIR  := verification
SIM_DIR    := sim_out

# ---------------------------------------------------------------------------
# Test configuration
# ---------------------------------------------------------------------------
TEST ?= fifo_stress_test
VERB ?= UVM_MEDIUM
SEED ?= random

# ---------------------------------------------------------------------------
# Compile flags
#   +define+UVM_NO_DPI  : skip DPI calls (safer on shared servers)
#   NO -L questa_uvm_pkg : we compile UVM 1.2 ourselves into work
# ---------------------------------------------------------------------------
UVM_DEFINES  := +define+UVM_NO_DPI
UVM_INCDIRS  := +incdir+$(UVM_SRC)
VERIF_INCDIR := +incdir+$(VERIF_DIR)

VLOG_FLAGS := -sv \
              -suppress 2583 -suppress 2181 -suppress 2218 \
              $(UVM_DEFINES) \
              $(UVM_INCDIRS) \
              $(VERIF_INCDIR)

# vsim: no -L questa_uvm_pkg, no -sv_lib uvm_dpi (UVM 1.2 is in work library)
VSIM_FLAGS := -c \
              +UVM_NO_RELNOTES \
              +UVM_TESTNAME=$(TEST) \
              +UVM_VERBOSITY=$(VERB)

# ===========================================================================
.PHONY: all compile run run_all gui clean help

all: compile run

# ---------------------------------------------------------------------------
# compile — 5 steps: UVM source → RTL → IF → PKG → TB
# ---------------------------------------------------------------------------
compile:
	@echo "============================================================"
	@echo " QUESTA_HOME : $(QUESTA_HOME)"
	@echo " UVM 1.2 src : $(UVM_SRC)"
	@echo "============================================================"

	@mkdir -p $(SIM_DIR)

	@# Copy modelsim.ini locally (avoids write-permission error on AFS)
	@if [ ! -f $(SIM_DIR)/modelsim.ini ]; then \
	    cp $(QUESTA_HOME)/modelsim.ini $(SIM_DIR)/modelsim.ini; \
	    chmod +w $(SIM_DIR)/modelsim.ini; \
	fi

	@# Fresh work library
	@cd $(SIM_DIR) && rm -rf work && $(VLIB) work

	@echo "--- [0/4] Compiling UVM 1.2 from source (fixes mtiUvm 1.1d issue) ---"
	cd $(SIM_DIR) && $(VLOG) -sv \
	    -suppress 2583 -suppress 2181 \
	    $(UVM_DEFINES) \
	    $(UVM_INCDIRS) \
	    $(UVM_PKG)

	@echo "--- [1/4] RTL ---"
	cd $(SIM_DIR) && $(VLOG) $(VLOG_FLAGS) ../$(DESIGN_DIR)/async_fifo.sv

	@echo "--- [2/4] Interface ---"
	cd $(SIM_DIR) && $(VLOG) $(VLOG_FLAGS) ../$(VERIF_DIR)/fifo_if.sv

	@echo "--- [3/4] UVM Package ---"
	cd $(SIM_DIR) && $(VLOG) $(VLOG_FLAGS) ../$(VERIF_DIR)/fifo_pkg.sv

	@echo "--- [4/4] TB Top ---"
	cd $(SIM_DIR) && $(VLOG) $(VLOG_FLAGS) ../$(VERIF_DIR)/fifo_tb_top.sv

	@echo "============================================================"
	@echo " Compilation COMPLETE"
	@echo "============================================================"

# ---------------------------------------------------------------------------
# run
# ---------------------------------------------------------------------------
run:
	@echo "============================================================"
	@echo " Test : $(TEST)   Verb : $(VERB)"
	@echo "============================================================"
	cd $(SIM_DIR) && $(VSIM) $(VSIM_FLAGS) \
	    $(if $(filter random,$(SEED)),,-sv_seed $(SEED)) \
	    fifo_tb_top \
	    -do "run -all; quit -f" \
	    | tee ../$(TEST).log
	@echo "Log: $(TEST).log"

# ---------------------------------------------------------------------------
# run_all
# ---------------------------------------------------------------------------
run_all: compile
	@for t in \
	    fifo_write_only_test   \
	    fifo_read_only_test    \
	    fifo_fill_drain_test   \
	    fifo_simultaneous_test \
	    fifo_full_cond_test    \
	    fifo_empty_cond_test   \
	    fifo_reset_test        \
	    fifo_stress_test; do \
	    echo ""; echo ">>> $$t"; \
	    $(MAKE) run TEST=$$t VERB=UVM_MEDIUM; \
	done
	@echo "All tests complete."

# ---------------------------------------------------------------------------
# gui
# ---------------------------------------------------------------------------
gui: compile
	cd $(SIM_DIR) && $(VSIM) \
	    +UVM_NO_RELNOTES +UVM_TESTNAME=$(TEST) +UVM_VERBOSITY=$(VERB) \
	    fifo_tb_top \
	    -do " \
	        add wave -divider {CLOCKS / RESET}; \
	        add wave /fifo_tb_top/wr_clk; \
	        add wave /fifo_tb_top/rd_clk; \
	        add wave /fifo_tb_top/fifo_vif/reset; \
	        add wave -divider {WRITE DOMAIN}; \
	        add wave /fifo_tb_top/fifo_vif/wr_en; \
	        add wave -radix hex /fifo_tb_top/fifo_vif/data_in; \
	        add wave /fifo_tb_top/fifo_vif/full; \
	        add wave /fifo_tb_top/fifo_vif/wr_ack; \
	        add wave -divider {READ DOMAIN}; \
	        add wave /fifo_tb_top/fifo_vif/rd_en; \
	        add wave -radix hex /fifo_tb_top/fifo_vif/data_out; \
	        add wave /fifo_tb_top/fifo_vif/empty; \
	        add wave /fifo_tb_top/fifo_vif/valid_out; \
	        run -all \
	    "

# ---------------------------------------------------------------------------
# clean
# ---------------------------------------------------------------------------
clean:
	rm -rf $(SIM_DIR) *.log transcript vsim.wlf

# ---------------------------------------------------------------------------
# help
# ---------------------------------------------------------------------------
help:
	@echo ""
	@echo "make compile                    compile all (including UVM 1.2 from src)"
	@echo "make run                        run fifo_stress_test"
	@echo "make run TEST=fifo_fill_drain_test"
	@echo "make run TEST=<n> VERB=UVM_HIGH"
	@echo "make run TEST=<n> SEED=42"
	@echo "make run_all                    all 8 tests"
	@echo "make gui TEST=<n>"
	@echo "make clean"
	@echo ""
	@echo "Tests:"
	@echo "  fifo_write_only_test    fifo_read_only_test"
	@echo "  fifo_fill_drain_test    fifo_simultaneous_test"
	@echo "  fifo_full_cond_test     fifo_empty_cond_test"
	@echo "  fifo_reset_test         fifo_stress_test"
	@echo ""
