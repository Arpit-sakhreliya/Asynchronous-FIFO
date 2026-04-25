// =============================================================================
// File        : fifo_transaction.sv
// Description : UVM Sequence Item for Async FIFO.
//
// COMPATIBILITY FIX (UVM 1.1d built-in in QuestaSim 2023.2):
//   `uvm_field_enum has a broken macro expansion in UVM 1.1d that produces
//   an unexpected '#' token. Replaced with `uvm_field_int — enums are
//   integral types in SystemVerilog so this is functionally identical.
//
// RULE: All field declarations MUST appear before `uvm_object_utils_begin.
// =============================================================================

class fifo_transaction extends uvm_sequence_item;

    // =========================================================================
    // Field declarations — must come BEFORE uvm_object_utils_begin
    // =========================================================================

    // --- Stimulus (driven by driver) -----------------------------------------
    rand trans_type_e           trans_type;    // operation type enum
    rand logic [FIFO_WIDTH-1:0] data_in;       // write data
    rand logic                  wr_en;         // write enable
    rand logic                  rd_en;         // read enable
    rand int unsigned           delay_cycles;  // idle cycles between transactions

    // --- Response (sampled by monitor) ---------------------------------------
    logic [FIFO_WIDTH-1:0]      data_out;      // read data
    logic                       full;          // full flag
    logic                       empty;         // empty flag
    logic                       wr_ack;        // write acknowledge
    logic                       valid_out;     // read valid

    // =========================================================================
    // UVM factory registration + field automation
    // NOTE: `uvm_field_int used for trans_type (enum) — compatible with
    //       both UVM 1.1d and UVM 1.2. `uvm_field_enum is broken in 1.1d.
    // =========================================================================
    `uvm_object_utils_begin(fifo_transaction)
        `uvm_field_int(trans_type,  UVM_ALL_ON)
        `uvm_field_int(data_in,     UVM_ALL_ON)
        `uvm_field_int(wr_en,       UVM_ALL_ON)
        `uvm_field_int(rd_en,       UVM_ALL_ON)
        `uvm_field_int(delay_cycles,UVM_ALL_ON)
        `uvm_field_int(data_out,    UVM_ALL_ON | UVM_NOCOMPARE)
        `uvm_field_int(full,        UVM_ALL_ON | UVM_NOCOMPARE)
        `uvm_field_int(empty,       UVM_ALL_ON | UVM_NOCOMPARE)
        `uvm_field_int(wr_ack,      UVM_ALL_ON | UVM_NOCOMPARE)
        `uvm_field_int(valid_out,   UVM_ALL_ON | UVM_NOCOMPARE)
    `uvm_object_utils_end

    // =========================================================================
    // Constraints
    // =========================================================================

    constraint c_trans_dist {
        trans_type dist {
            WRITE      := 35,
            READ       := 35,
            WRITE_READ := 20,
            IDLE       := 10
        };
    }

    constraint c_enables {
        if (trans_type == WRITE)      { wr_en == 1'b1; rd_en == 1'b0; }
        if (trans_type == READ)       { wr_en == 1'b0; rd_en == 1'b1; }
        if (trans_type == WRITE_READ) { wr_en == 1'b1; rd_en == 1'b1; }
        if (trans_type == IDLE)       { wr_en == 1'b0; rd_en == 1'b0; }
    }

    constraint c_delay {
        delay_cycles dist { 0 := 60, [1:3] := 30, [4:8] := 10 };
    }

    // =========================================================================
    // Constructor
    // =========================================================================
    function new(string name = "fifo_transaction");
        super.new(name);
    endfunction

    // =========================================================================
    // convert2string
    // =========================================================================
    function string convert2string();
        string s;
        case (trans_type)
            WRITE:      s = "WRITE";
            READ:       s = "READ";
            WRITE_READ: s = "WRITE_READ";
            IDLE:       s = "IDLE";
            default:    s = "UNKNOWN";
        endcase
        return $sformatf(
            "[%s] data_in=0x%02h data_out=0x%02h full=%0b empty=%0b wr_ack=%0b valid=%0b delay=%0d",
            s, data_in, data_out, full, empty, wr_ack, valid_out, delay_cycles
        );
    endfunction

endclass : fifo_transaction
