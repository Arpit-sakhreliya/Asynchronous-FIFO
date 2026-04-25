// =============================================================================
// File        : fifo_tests.sv
// Description : UVM Test classes for Async FIFO verification.
//
// COVERAGE IMPROVEMENTS:
//   fifo_fill_drain_test   — now includes fifo_directed_cov_seq pass
//   fifo_stress_test       — 500 random transactions for broad coverage
//   fifo_full_cond_test    — writes boundary data values (0xFF etc.)
// =============================================================================

// =============================================================================
// Base Test
// =============================================================================
class fifo_base_test extends uvm_test;
    `uvm_component_utils(fifo_base_test)

    fifo_env env;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = fifo_env::type_id::create("env", this);
    endfunction

    task run_seq(uvm_sequence #(fifo_transaction) seq);
        seq.start(env.agent.seqr);
    endtask

    function void end_of_elaboration_phase(uvm_phase phase);
        uvm_top.print_topology();
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        #100ns;
        phase.drop_objection(this);
    endtask

endclass : fifo_base_test


// =============================================================================
// Write-Only Test
// =============================================================================
class fifo_write_only_test extends fifo_base_test;
    `uvm_component_utils(fifo_write_only_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        fifo_write_seq wr_seq;
        phase.raise_objection(this);
        `uvm_info(get_type_name(), "=== Write-Only Test ===", UVM_NONE)
        wr_seq = fifo_write_seq::type_id::create("wr_seq");
        wr_seq.num_writes = 16;
        run_seq(wr_seq);
        #200ns;
        phase.drop_objection(this);
    endtask
endclass : fifo_write_only_test


// =============================================================================
// Read-Only Test
// =============================================================================
class fifo_read_only_test extends fifo_base_test;
    `uvm_component_utils(fifo_read_only_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        fifo_read_seq rd_seq;
        phase.raise_objection(this);
        `uvm_info(get_type_name(), "=== Read-Only Test ===", UVM_NONE)
        rd_seq = fifo_read_seq::type_id::create("rd_seq");
        rd_seq.num_reads = 8;
        run_seq(rd_seq);
        #200ns;
        phase.drop_objection(this);
    endtask
endclass : fifo_read_only_test


// =============================================================================
// Fill-Drain Test
// Now includes a directed coverage pass to hit all data bins.
// =============================================================================
class fifo_fill_drain_test extends fifo_base_test;
    `uvm_component_utils(fifo_fill_drain_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        fifo_fill_seq          fill_seq;
        fifo_drain_seq         drain_seq;
        fifo_directed_cov_seq  cov_seq;

        phase.raise_objection(this);
        `uvm_info(get_type_name(), "=== Fill-Drain Test ===", UVM_NONE)

        // Standard fill-drain cycles (covers FIFO ordering)
        repeat(3) begin
            fill_seq  = fifo_fill_seq::type_id::create("fill_seq");
            drain_seq = fifo_drain_seq::type_id::create("drain_seq");
            run_seq(fill_seq);
            #50ns;
            run_seq(drain_seq);
            #50ns;
        end

        // Directed coverage pass — hits all data bins explicitly
        cov_seq = fifo_directed_cov_seq::type_id::create("cov_seq");
        run_seq(cov_seq);

        #200ns;
        phase.drop_objection(this);
    endtask
endclass : fifo_fill_drain_test


// =============================================================================
// Simultaneous R/W Test
// =============================================================================
class fifo_simultaneous_test extends fifo_base_test;
    `uvm_component_utils(fifo_simultaneous_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        fifo_simultaneous_seq  sim_seq;
        fifo_directed_cov_seq  cov_seq;
        phase.raise_objection(this);
        `uvm_info(get_type_name(), "=== Simultaneous R/W Test ===", UVM_NONE)
        sim_seq = fifo_simultaneous_seq::type_id::create("sim_seq");
        sim_seq.num_ops = 24;
        run_seq(sim_seq);
        cov_seq = fifo_directed_cov_seq::type_id::create("cov_seq");
        run_seq(cov_seq);
        #300ns;
        phase.drop_objection(this);
    endtask
endclass : fifo_simultaneous_test


// =============================================================================
// Full Condition Test
// =============================================================================
class fifo_full_cond_test extends fifo_base_test;
    `uvm_component_utils(fifo_full_cond_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        fifo_full_cond_seq    full_seq;
        fifo_directed_cov_seq cov_seq;
        phase.raise_objection(this);
        `uvm_info(get_type_name(), "=== Full Condition Test ===", UVM_NONE)
        full_seq = fifo_full_cond_seq::type_id::create("full_seq");
        run_seq(full_seq);
        cov_seq = fifo_directed_cov_seq::type_id::create("cov_seq");
        run_seq(cov_seq);
        #300ns;
        phase.drop_objection(this);
    endtask
endclass : fifo_full_cond_test


// =============================================================================
// Empty Condition Test
// =============================================================================
class fifo_empty_cond_test extends fifo_base_test;
    `uvm_component_utils(fifo_empty_cond_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        fifo_empty_cond_seq   empty_seq;
        fifo_directed_cov_seq cov_seq;
        phase.raise_objection(this);
        `uvm_info(get_type_name(), "=== Empty Condition Test ===", UVM_NONE)
        empty_seq = fifo_empty_cond_seq::type_id::create("empty_seq");
        run_seq(empty_seq);
        cov_seq = fifo_directed_cov_seq::type_id::create("cov_seq");
        run_seq(cov_seq);
        #300ns;
        phase.drop_objection(this);
    endtask
endclass : fifo_empty_cond_test


// =============================================================================
// Reset Test
// =============================================================================
class fifo_reset_test extends fifo_base_test;
    `uvm_component_utils(fifo_reset_test)

    virtual fifo_if #(FIFO_WIDTH) vif;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual fifo_if #(FIFO_WIDTH))::get(
                this, "", "vif", vif))
            `uvm_fatal("CFG_ERR", "fifo_reset_test: vif not found")
    endfunction

    task run_phase(uvm_phase phase);
        fifo_write_seq        pre_seq;
        fifo_write_seq        post_wr_seq;
        fifo_drain_seq        post_rd_seq;
        fifo_directed_cov_seq cov_seq;

        phase.raise_objection(this);
        `uvm_info(get_type_name(), "=== Reset Mid-Operation Test ===", UVM_NONE)

        // Write 4 entries before reset
        pre_seq = fifo_write_seq::type_id::create("pre_seq");
        pre_seq.num_writes = 4;
        run_seq(pre_seq);
        #50ns;

        // Assert reset
        `uvm_info(get_type_name(), "Asserting RESET...", UVM_MEDIUM)
        @(posedge vif.wr_clk);
        vif.reset <= 1'b0;
        repeat(8) @(posedge vif.wr_clk);

        // Flush scoreboard ref_model (pre-reset data gone from DUT)
        env.scb.flush();

        // De-assert reset
        vif.reset <= 1'b1;
        repeat(4) @(posedge vif.wr_clk);
        repeat(4) @(posedge vif.rd_clk);
        `uvm_info(get_type_name(), "RESET de-asserted — FIFO cleared", UVM_MEDIUM)

        // Write full FIFO then drain
        post_wr_seq = fifo_write_seq::type_id::create("post_wr_seq");
        post_wr_seq.num_writes = FIFO_DEPTH;
        run_seq(post_wr_seq);
        post_rd_seq = fifo_drain_seq::type_id::create("post_rd_seq");
        run_seq(post_rd_seq);

        // Directed coverage after reset
        cov_seq = fifo_directed_cov_seq::type_id::create("cov_seq");
        run_seq(cov_seq);

        #200ns;
        phase.drop_objection(this);
    endtask
endclass : fifo_reset_test


// =============================================================================
// Stress Test — 500 random transactions for broad coverage
// =============================================================================
class fifo_stress_test extends fifo_base_test;
    `uvm_component_utils(fifo_stress_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        fifo_stress_seq       stress_seq;
        fifo_directed_cov_seq cov_seq;

        phase.raise_objection(this);
        `uvm_info(get_type_name(), "=== Stress Test ===", UVM_NONE)

        // Random stress first
        stress_seq = fifo_stress_seq::type_id::create("stress_seq");
        stress_seq.num_transactions = 500;
        run_seq(stress_seq);

        // Directed coverage pass to ensure all bins are hit
        cov_seq = fifo_directed_cov_seq::type_id::create("cov_seq");
        run_seq(cov_seq);

        #500ns;
        phase.drop_objection(this);
    endtask
endclass : fifo_stress_test
