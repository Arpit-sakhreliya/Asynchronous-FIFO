// =============================================================================
// File        : fifo_sequences.sv
// Description : UVM Sequences for Async FIFO verification.
//
// ADDED: fifo_directed_cov_seq — specifically targets all coverage bins:
//   Writes 0x00, 0xFF, 0xAA, 0x55, 0x7F, 0x80, + random low/mid/high values
//   then drains them all so data_out also hits all bins.
// =============================================================================

// =============================================================================
// Base Sequence
// =============================================================================
class fifo_base_seq extends uvm_sequence #(fifo_transaction);
    `uvm_object_utils(fifo_base_seq)

    function new(string name = "fifo_base_seq");
        super.new(name);
    endfunction

    task do_write(logic [FIFO_WIDTH-1:0] data);
        fifo_transaction trans;
        trans = fifo_transaction::type_id::create("write_trans");
        start_item(trans);
        if (!trans.randomize() with { trans_type == WRITE; data_in == data; delay_cycles == 0; })
            `uvm_fatal("RAND_FAIL", "Write randomization failed")
        finish_item(trans);
    endtask

    task do_read();
        fifo_transaction trans;
        trans = fifo_transaction::type_id::create("read_trans");
        start_item(trans);
        if (!trans.randomize() with { trans_type == READ; delay_cycles == 0; })
            `uvm_fatal("RAND_FAIL", "Read randomization failed")
        finish_item(trans);
    endtask

    task do_write_read(logic [FIFO_WIDTH-1:0] data);
        fifo_transaction trans;
        trans = fifo_transaction::type_id::create("rw_trans");
        start_item(trans);
        if (!trans.randomize() with { trans_type == WRITE_READ; data_in == data; delay_cycles == 0; })
            `uvm_fatal("RAND_FAIL", "Write-Read randomization failed")
        finish_item(trans);
    endtask

    task do_idle(int unsigned n = 1);
        fifo_transaction trans;
        trans = fifo_transaction::type_id::create("idle_trans");
        start_item(trans);
        if (!trans.randomize() with { trans_type == IDLE; delay_cycles == n; })
            `uvm_fatal("RAND_FAIL", "Idle randomization failed")
        finish_item(trans);
    endtask

endclass : fifo_base_seq


// =============================================================================
// Write-Only Sequence
// =============================================================================
class fifo_write_seq extends fifo_base_seq;
    `uvm_object_utils(fifo_write_seq)
    int unsigned num_writes = 8;

    function new(string name = "fifo_write_seq");
        super.new(name);
    endfunction

    task body();
        `uvm_info(get_type_name(),
            $sformatf("Starting: %0d back-to-back writes", num_writes), UVM_MEDIUM)
        for (int i = 0; i < num_writes; i++)
            do_write($urandom_range(0, 255));
        `uvm_info(get_type_name(), "Write sequence complete", UVM_MEDIUM)
    endtask
endclass : fifo_write_seq


// =============================================================================
// Read-Only Sequence
// =============================================================================
class fifo_read_seq extends fifo_base_seq;
    `uvm_object_utils(fifo_read_seq)
    int unsigned num_reads = 8;

    function new(string name = "fifo_read_seq");
        super.new(name);
    endfunction

    task body();
        `uvm_info(get_type_name(),
            $sformatf("Starting: %0d back-to-back reads", num_reads), UVM_MEDIUM)
        for (int i = 0; i < num_reads; i++)
            do_read();
        `uvm_info(get_type_name(), "Read sequence complete", UVM_MEDIUM)
    endtask
endclass : fifo_read_seq


// =============================================================================
// Fill Sequence — writes DEPTH items with incrementing data
// =============================================================================
class fifo_fill_seq extends fifo_base_seq;
    `uvm_object_utils(fifo_fill_seq)

    function new(string name = "fifo_fill_seq");
        super.new(name);
    endfunction

    task body();
        `uvm_info(get_type_name(),
            $sformatf("Filling FIFO: writing %0d entries", FIFO_DEPTH), UVM_MEDIUM)
        for (int i = 0; i < FIFO_DEPTH; i++)
            do_write(i);
        `uvm_info(get_type_name(), "Fill complete — FIFO should be FULL", UVM_MEDIUM)
    endtask
endclass : fifo_fill_seq


// =============================================================================
// Drain Sequence
// =============================================================================
class fifo_drain_seq extends fifo_base_seq;
    `uvm_object_utils(fifo_drain_seq)

    function new(string name = "fifo_drain_seq");
        super.new(name);
    endfunction

    task body();
        `uvm_info(get_type_name(),
            $sformatf("Draining FIFO: reading %0d entries", FIFO_DEPTH), UVM_MEDIUM)
        for (int i = 0; i < FIFO_DEPTH; i++)
            do_read();
        `uvm_info(get_type_name(), "Drain complete — FIFO should be EMPTY", UVM_MEDIUM)
    endtask
endclass : fifo_drain_seq


// =============================================================================
// Simultaneous R/W Sequence
// =============================================================================
class fifo_simultaneous_seq extends fifo_base_seq;
    `uvm_object_utils(fifo_simultaneous_seq)
    int unsigned num_ops = 16;

    function new(string name = "fifo_simultaneous_seq");
        super.new(name);
    endfunction

    task body();
        `uvm_info(get_type_name(),
            $sformatf("Starting: %0d simultaneous R/W ops", num_ops), UVM_MEDIUM)
        repeat(FIFO_DEPTH / 2) do_write($urandom_range(0, 255));
        for (int i = 0; i < num_ops; i++)
            do_write_read($urandom_range(0, 255));
        `uvm_info(get_type_name(), "Simultaneous sequence complete", UVM_MEDIUM)
    endtask
endclass : fifo_simultaneous_seq


// =============================================================================
// Full Condition Sequence
// =============================================================================
class fifo_full_cond_seq extends fifo_base_seq;
    `uvm_object_utils(fifo_full_cond_seq)

    function new(string name = "fifo_full_cond_seq");
        super.new(name);
    endfunction

    task body();
        `uvm_info(get_type_name(), "Testing FULL condition", UVM_MEDIUM)
        for (int i = 0; i < FIFO_DEPTH; i++)
            do_write(8'hA0 + i);
        `uvm_info(get_type_name(), "FIFO full — attempting overflow writes", UVM_MEDIUM)
        repeat(4) do_write(8'hFF);
        `uvm_info(get_type_name(), "Draining after overflow attempts", UVM_MEDIUM)
        repeat(FIFO_DEPTH) do_read();
        `uvm_info(get_type_name(), "Full condition sequence complete", UVM_MEDIUM)
    endtask
endclass : fifo_full_cond_seq


// =============================================================================
// Empty Condition Sequence
// =============================================================================
class fifo_empty_cond_seq extends fifo_base_seq;
    `uvm_object_utils(fifo_empty_cond_seq)

    function new(string name = "fifo_empty_cond_seq");
        super.new(name);
    endfunction

    task body();
        `uvm_info(get_type_name(), "Testing EMPTY condition", UVM_MEDIUM)
        repeat(FIFO_DEPTH / 2) do_write($urandom_range(0, 255));
        repeat(FIFO_DEPTH / 2) do_read();
        `uvm_info(get_type_name(), "FIFO empty — attempting underflow reads", UVM_MEDIUM)
        repeat(4) do_read();
        `uvm_info(get_type_name(), "Empty condition sequence complete", UVM_MEDIUM)
    endtask
endclass : fifo_empty_cond_seq


// =============================================================================
// Reset Sequence
// =============================================================================
class fifo_reset_seq extends fifo_base_seq;
    `uvm_object_utils(fifo_reset_seq)

    function new(string name = "fifo_reset_seq");
        super.new(name);
    endfunction

    task body();
        `uvm_info(get_type_name(), "Testing RESET during operation", UVM_MEDIUM)
        repeat(4) do_write($urandom_range(0, 255));
        do_idle(10);
        repeat(4) do_write($urandom_range(0, 255));
        repeat(4) do_read();
        `uvm_info(get_type_name(), "Reset sequence complete", UVM_MEDIUM)
    endtask
endclass : fifo_reset_seq


// =============================================================================
// Directed Coverage Sequence
// Explicitly writes every data bin needed by the coverage model:
//   0x00 (zeros), 0xFF (all_ones), 0xAA (alt), 0x55 (alt),
//   0x7F/0x80 (mid boundary), low/mid/high ranges
// Then drains so data_out bins are also covered.
// Runs multiple fill-drain passes to maximize coverage.
// =============================================================================
class fifo_directed_cov_seq extends fifo_base_seq;
    `uvm_object_utils(fifo_directed_cov_seq)

    function new(string name = "fifo_directed_cov_seq");
        super.new(name);
    endfunction

    task body();
        `uvm_info(get_type_name(), "Starting directed coverage sequence", UVM_MEDIUM)

        // --- Pass 1: Special boundary values (DEPTH=8 fits exactly) ---------
        // These specifically target: zeros, all_ones, alt_aa, alt_55, mid_val bins
        do_write(8'h00);   // zeros bin
        do_write(8'hFF);   // all_ones bin
        do_write(8'hAA);   // walk_aa bin
        do_write(8'h55);   // walk_55 bin
        do_write(8'h7F);   // mid_val bin
        do_write(8'h80);   // mid_val bin
        do_write(8'h20);   // low bin
        do_write(8'hC5);   // high bin
        // Drain — all 8 values also hit data_out bins
        repeat(FIFO_DEPTH) do_read();

        // --- Pass 2: More low/mid/high range coverage -------------------------
        do_write(8'h01);   // low
        do_write(8'h3F);   // low boundary
        do_write(8'h40);   // mid start
        do_write(8'h7E);   // mid
        do_write(8'h81);   // mid
        do_write(8'hBF);   // mid end
        do_write(8'hC0);   // high start
        do_write(8'hFE);   // high end
        repeat(FIFO_DEPTH) do_read();

        // --- Pass 3: Repeated boundary values to ensure sampling -------------
        do_write(8'h00);
        do_write(8'hFF);
        do_write(8'hAA);
        do_write(8'h55);
        do_write(8'h7F);
        do_write(8'h80);
        do_write(8'h10);   // low
        do_write(8'hD0);   // high
        repeat(FIFO_DEPTH) do_read();

        `uvm_info(get_type_name(), "Directed coverage sequence complete", UVM_MEDIUM)
    endtask

endclass : fifo_directed_cov_seq


// =============================================================================
// Stress Sequence
// =============================================================================
class fifo_stress_seq extends fifo_base_seq;
    `uvm_object_utils(fifo_stress_seq)
    int unsigned num_transactions = 200;

    function new(string name = "fifo_stress_seq");
        super.new(name);
    endfunction

    task body();
        fifo_transaction trans;
        `uvm_info(get_type_name(),
            $sformatf("Starting stress: %0d random transactions", num_transactions),
            UVM_MEDIUM)
        repeat(num_transactions) begin
            trans = fifo_transaction::type_id::create("stress_trans");
            start_item(trans);
            if (!trans.randomize())
                `uvm_fatal("RAND_FAIL", "Stress randomization failed")
            finish_item(trans);
        end
        `uvm_info(get_type_name(), "Stress sequence complete", UVM_MEDIUM)
    endtask
endclass : fifo_stress_seq
