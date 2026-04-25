// =============================================================================
// File        : fifo_scoreboard.sv
// Description : UVM Scoreboard — reference model + DUT output comparison.
//
// Added flush() method so reset test can clear ref_model after reset pulse.
// =============================================================================

class fifo_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(fifo_scoreboard)

    uvm_analysis_imp_write #(fifo_transaction, fifo_scoreboard) wr_export;
    uvm_analysis_imp_read  #(fifo_transaction, fifo_scoreboard) rd_export;

    logic [FIFO_WIDTH-1:0] ref_model[$];

    int unsigned wr_count;
    int unsigned rd_count;
    int unsigned pass_count;
    int unsigned error_count;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        wr_count = 0; rd_count = 0; pass_count = 0; error_count = 0;
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        wr_export = new("wr_export", this);
        rd_export = new("rd_export", this);
    endfunction

    // =========================================================================
    // flush — call after reset to clear ref_model
    // Without this, data written before reset stays in the model but the
    // DUT's FIFO has been cleared → every subsequent read is a false mismatch.
    // =========================================================================
    function void flush();
        int n = ref_model.size();
        ref_model.delete();
        `uvm_info(get_type_name(),
            $sformatf("[SCB] flush() called — cleared %0d stale entries from ref_model (reset occurred)",
                       n), UVM_MEDIUM)
    endfunction

    // =========================================================================
    // write_write
    // =========================================================================
    function void write_write(fifo_transaction trans);
        wr_count++;

        if (ref_model.size() >= FIFO_DEPTH) begin
            `uvm_error("SCB_OVERFLOW",
                $sformatf("[SCB] Ref model overflow (size=%0d >= DEPTH=%0d) data=0x%02h",
                           ref_model.size(), FIFO_DEPTH, trans.data_in))
            error_count++;
            return;
        end

        ref_model.push_back(trans.data_in);
        `uvm_info(get_type_name(),
            $sformatf("[SCB] PUSH 0x%02h → ref_model[%0d]",
                       trans.data_in, ref_model.size()-1), UVM_MEDIUM)
    endfunction

    // =========================================================================
    // write_read
    // =========================================================================
    function void write_read(fifo_transaction trans);
        logic [FIFO_WIDTH-1:0] expected;
        rd_count++;

        if (ref_model.size() == 0) begin
            `uvm_error("SCB_UNDERFLOW",
                $sformatf("[SCB] Ref model EMPTY on read! data_out=0x%02h", trans.data_out))
            error_count++;
            return;
        end

        expected = ref_model.pop_front();

        if (trans.data_out === expected) begin
            pass_count++;
            `uvm_info(get_type_name(),
                $sformatf("[SCB] PASS ✓  expected=0x%02h  got=0x%02h  (queue=%0d)",
                           expected, trans.data_out, ref_model.size()), UVM_MEDIUM)
        end else begin
            error_count++;
            `uvm_error("SCB_MISMATCH",
                $sformatf("[SCB] FAIL ✗  expected=0x%02h  got=0x%02h  (queue=%0d)",
                           expected, trans.data_out, ref_model.size()))
        end
    endfunction

    function void check_phase(uvm_phase phase);
        if (ref_model.size() != 0)
            `uvm_warning("SCB_LEFTOVER",
                $sformatf("[SCB] %0d items remain in ref model at end of sim",
                           ref_model.size()))
    endfunction

    function void report_phase(uvm_phase phase);
        string result = (error_count == 0) ? "*** PASSED ***" : "*** FAILED ***";
        `uvm_info(get_type_name(), $sformatf(
            "\n============================================\n  SCOREBOARD SUMMARY  %s\n============================================\n  Writes     : %0d\n  Reads      : %0d\n  Passes     : %0d\n  Errors     : %0d\n============================================",
            result, wr_count, rd_count, pass_count, error_count
        ), UVM_NONE)
        if (error_count > 0)
            `uvm_error("SCB_FAIL", $sformatf("%0d scoreboard errors!", error_count))
    endfunction

endclass : fifo_scoreboard
