// =============================================================================
// File        : fifo_monitor.sv
// Description : UVM Monitor for Async FIFO.
//
// WRITE MONITOR — ROOT CAUSE AND FIX:
//
//   Previous approach used @(posedge wr_clk); #1; then checked wr_en/full/data_in.
//   Two problems with #1 delay:
//
//   Problem 1 — data_in is wrong:
//     QuestaSim clocking block outputs (wr_en, data_in) are driven at
//     posedge + 1ns (output skew) and RELEASED at the next posedge.
//     At posedge + #1ps, the clocking block has already released data_in → 0.
//     Pipeline captures 0 instead of the real written data.
//
//   Problem 2 — 8th write is missed:
//     DUT's 'full' is a registered signal updated in the NBA region at posedge.
//     At posedge + #1ps, NBA has already run → full=1 for the write that filled
//     the FIFO. Monitor sees wr_en=1 && full=1 → skips the 8th write.
//
//   FIX: Sample at @(posedge wr_clk) with ZERO delay — in the Active region,
//   BEFORE the NBA region fires (so full is still old/pre-write value) and
//   BEFORE the clocking block releases data_in for the current cycle.
//
//   SystemVerilog execution order at posedge:
//     Active region:  our monitor samples  ← data_in valid, full = old value ✓
//     NBA region:     always_ff updates    ← full, wr_ack, etc. update
//     posedge + 1ns:  clocking block drives new values / releases old ones
//
// READ MONITOR: valid_out is a registered DUT output. Sampling at posedge+#1
//   after NBA has run is correct — valid_out=1 means data_out is stable.
// =============================================================================

class fifo_monitor extends uvm_monitor;
    `uvm_component_utils(fifo_monitor)

    virtual fifo_if #(FIFO_WIDTH) vif;

    uvm_analysis_port #(fifo_transaction) wr_ap;
    uvm_analysis_port #(fifo_transaction) rd_ap;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual fifo_if #(FIFO_WIDTH))::get(
                this, "", "vif", vif))
            `uvm_fatal("CFG_ERR", "fifo_monitor: vif not found")
        wr_ap = new("wr_ap", this);
        rd_ap = new("rd_ap", this);
    endfunction

    task run_phase(uvm_phase phase);
        fork
            observe_write_domain();
            observe_read_domain();
        join_none
    endtask

    // =========================================================================
    // observe_write_domain
    //
    // Samples at @(posedge wr_clk) with ZERO delay (Active region).
    // At this exact point:
    //   - wr_en    : holds value driven at prev_posedge + 1ns  → correct ✓
    //   - data_in  : holds value driven at prev_posedge + 1ns  → correct ✓
    //   - full     : flip-flop output, NBA not yet run         → old/pre-write ✓
    //   - reset    : direct signal                             → current value ✓
    //
    // This is identical to what the DUT samples at this posedge — zero skew.
    // =========================================================================
    task observe_write_domain();
        fifo_transaction trans;
        forever begin
            @(posedge vif.wr_clk);
            // --- NO #delay here — sample in Active region ---

            if (vif.reset  === 1'b1 &&
                vif.wr_en  === 1'b1 &&
                vif.full   === 1'b0)        // full = old value (pre-write) ✓
            begin
                trans = fifo_transaction::type_id::create("mon_wr_trans");
                trans.trans_type = WRITE;
                trans.wr_en      = 1'b1;
                trans.data_in    = vif.data_in;   // valid before clk_block releases ✓
                trans.full       = 1'b0;
                trans.empty      = vif.empty;
                trans.wr_ack     = 1'b1;
                trans.valid_out  = 1'b0;

                `uvm_info(get_type_name(),
                    $sformatf("[WR_MON] Write detected: data=0x%02h", trans.data_in),
                    UVM_HIGH)

                wr_ap.write(trans);
            end
        end
    endtask

    // =========================================================================
    // observe_read_domain
    //
    // Samples at posedge + #1 (after NBA). valid_out is a registered DUT
    // output — it is stable and correct after the NBA region runs. ✓
    // =========================================================================
    task observe_read_domain();
        fifo_transaction trans;
        forever begin
            @(posedge vif.rd_clk);
            #1; // wait for NBA: registered outputs (valid_out, data_out) stable

            if (vif.reset     === 1'b1 &&
                vif.valid_out === 1'b1)
            begin
                trans = fifo_transaction::type_id::create("mon_rd_trans");
                trans.trans_type = READ;
                trans.rd_en      = vif.rd_en;
                trans.data_out   = vif.data_out;
                trans.empty      = vif.empty;
                trans.full       = vif.full;
                trans.wr_ack     = 1'b0;
                trans.valid_out  = 1'b1;

                `uvm_info(get_type_name(),
                    $sformatf("[RD_MON] Read  detected: data=0x%02h", trans.data_out),
                    UVM_HIGH)

                rd_ap.write(trans);
            end
        end
    endtask

endclass : fifo_monitor
