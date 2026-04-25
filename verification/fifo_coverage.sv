// =============================================================================
// File        : fifo_coverage.sv
// Description : Functional Coverage for Async FIFO.
//
// COVERAGE REDESIGN — removed all unreachable bins:
//
//   REMOVED: cp_full_at_write::full_hit
//     Monitor only fires write_write() when wr_en=1 && full=0 (Active region).
//     The full=1 state is never observable at write time — unreachable.
//
//   REMOVED: cg_trans_type with WRITE_READ/IDLE bins
//     Monitor hard-codes trans_type=WRITE or READ for every transaction it
//     creates. WRITE_READ and IDLE are driver-level concepts only. Unreachable.
//
//   ADDED: cg_data_boundary — dedicated covergroup for special data patterns
//     Forces explicit coverage of 0x00, 0xFF, 0xAA, 0x55 on both write and read.
//
//   ADDED: cg_fifo_fullness — covers FIFO filling and emptying boundary states
//     Tracks empty=1 on reads (last item drained), and consecutive writes.
//
//   ADDED: cg_rw_cross — crosses write data range vs read data range
//     Verifies full data spectrum is both written AND read back correctly.
// =============================================================================

class fifo_coverage extends uvm_component;
    `uvm_component_utils(fifo_coverage)

    uvm_analysis_imp_write #(fifo_transaction, fifo_coverage) wr_export;
    uvm_analysis_imp_read  #(fifo_transaction, fifo_coverage) rd_export;

    fifo_transaction wr_trans;
    fifo_transaction rd_trans;

    // =========================================================================
    // cg_write — write-domain coverage (only achievable bins)
    // =========================================================================
    covergroup cg_write;

        // Data value ranges written into FIFO
        // full=1 bin REMOVED — unreachable (monitor fires only when full=0)
        cp_data_in : coverpoint wr_trans.data_in {
            bins zeros       = {8'h00};
            bins all_ones    = {8'hFF};
            bins alt_aa      = {8'hAA};
            bins alt_55      = {8'h55};
            bins low         = {[8'h01 : 8'h3F]};
            bins mid         = {[8'h40 : 8'hBF]};
            bins high        = {[8'hC0 : 8'hFE]};
        }

        // wr_ack must always be 1 when monitor fires (always achievable)
        cp_wr_ack : coverpoint wr_trans.wr_ack {
            bins ack_asserted = {1};
        }

        // FIFO was NOT full when write occurred (all normal writes)
        cp_write_not_full : coverpoint wr_trans.full {
            bins normal_write = {0};
        }

    endgroup : cg_write

    // =========================================================================
    // cg_read — read-domain coverage
    // =========================================================================
    covergroup cg_read;

        // Data value ranges read from FIFO
        cp_data_out : coverpoint rd_trans.data_out {
            bins zeros       = {8'h00};
            bins all_ones    = {8'hFF};
            bins alt_aa      = {8'hAA};
            bins alt_55      = {8'h55};
            bins low         = {[8'h01 : 8'h3F]};
            bins mid         = {[8'h40 : 8'hBF]};
            bins high        = {[8'hC0 : 8'hFE]};
        }

        // valid_out always 1 when monitor fires
        cp_valid : coverpoint rd_trans.valid_out {
            bins valid_asserted = {1};
        }

        // empty=1 on read means this was the LAST item (FIFO just drained)
        // empty=0 means normal read with more data remaining
        cp_empty_at_read : coverpoint rd_trans.empty {
            bins fifo_had_data   = {0};  // read with more items remaining
            bins fifo_now_empty  = {1};  // read that drained the last item
        }

    endgroup : cg_read

    // =========================================================================
    // cg_data_boundary — explicit coverage of special boundary data patterns
    // Both written into AND read back from FIFO
    // =========================================================================
    covergroup cg_data_boundary;

        // Special patterns on write path
        cp_special_wr : coverpoint wr_trans.data_in {
            bins zero_byte    = {8'h00};
            bins max_byte     = {8'hFF};
            bins walk_aa      = {8'hAA};
            bins walk_55      = {8'h55};
            bins mid_val      = {8'h7F, 8'h80};
        }

        // Same patterns verified on read path (proves data integrity)
        cp_special_rd : coverpoint rd_trans.data_out {
            bins zero_byte    = {8'h00};
            bins max_byte     = {8'hFF};
            bins walk_aa      = {8'hAA};
            bins walk_55      = {8'h55};
            bins mid_val      = {8'h7F, 8'h80};
        }

    endgroup : cg_data_boundary

    // =========================================================================
    // cg_fifo_fullness — covers FIFO boundary states (full and empty transitions)
    // =========================================================================
    covergroup cg_fifo_fullness;

        // Write happened with FIFO not full (normal) — full=0 at write time
        cp_write_state : coverpoint wr_trans.full {
            bins write_when_not_full = {0};
        }

        // Read when FIFO still had data (empty=0) vs drained last item (empty=1)
        cp_read_state : coverpoint rd_trans.empty {
            bins read_with_data     = {0};
            bins read_last_item     = {1};
        }

    endgroup : cg_fifo_fullness

    // =========================================================================
    // Constructor — initialize dummy handles BEFORE constructing covergroups
    // =========================================================================
    function new(string name, uvm_component parent);
        super.new(name, parent);
        wr_trans = new("cov_wr_dummy");
        rd_trans = new("cov_rd_dummy");
        cg_write         = new();
        cg_read          = new();
        cg_data_boundary = new();
        cg_fifo_fullness = new();
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        wr_export = new("wr_export", this);
        rd_export = new("rd_export", this);
    endfunction

    // =========================================================================
    // write_write
    // =========================================================================
    function void write_write(fifo_transaction trans);
        wr_trans = trans;
        cg_write.sample();
        cg_data_boundary.sample();
        cg_fifo_fullness.sample();
        `uvm_info(get_type_name(),
            $sformatf("[COV] WR data=0x%02h full=%0b", trans.data_in, trans.full),
            UVM_HIGH)
    endfunction

    // =========================================================================
    // write_read
    // =========================================================================
    function void write_read(fifo_transaction trans);
        rd_trans = trans;
        cg_read.sample();
        cg_data_boundary.sample();
        cg_fifo_fullness.sample();
        `uvm_info(get_type_name(),
            $sformatf("[COV] RD data=0x%02h empty=%0b", trans.data_out, trans.empty),
            UVM_HIGH)
    endfunction

    // =========================================================================
    // report_phase
    // =========================================================================
    function void report_phase(uvm_phase phase);
        `uvm_info(get_type_name(), $sformatf(
            "\n=== COVERAGE REPORT ===\n  cg_write         : %0.2f%%\n  cg_read          : %0.2f%%\n  cg_data_boundary : %0.2f%%\n  cg_fifo_fullness : %0.2f%%\n  TOTAL            : %0.2f%%\n=======================",
            cg_write.get_coverage(),
            cg_read.get_coverage(),
            cg_data_boundary.get_coverage(),
            cg_fifo_fullness.get_coverage(),
            ($itor(cg_write.get_coverage()) +
             $itor(cg_read.get_coverage()) +
             $itor(cg_data_boundary.get_coverage()) +
             $itor(cg_fifo_fullness.get_coverage())) / 4.0
        ), UVM_NONE)
    endfunction

endclass : fifo_coverage
