// =============================================================================
// File        : fifo_driver.sv
// Description : UVM Driver for Async FIFO.
//               Drives write signals on wr_clk domain and read signals on
//               rd_clk domain using separate clocking blocks.
//               Spawns two parallel threads for simultaneous WRITE_READ ops.
// =============================================================================

class fifo_driver extends uvm_driver #(fifo_transaction);
    `uvm_component_utils(fifo_driver)

    // -------------------------------------------------------------------------
    // Virtual interface handle
    // -------------------------------------------------------------------------
    virtual fifo_if #(FIFO_WIDTH) vif;

    // -------------------------------------------------------------------------
    // Constructor
    // -------------------------------------------------------------------------
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // -------------------------------------------------------------------------
    // build_phase — get virtual interface from config_db
    // -------------------------------------------------------------------------
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual fifo_if #(FIFO_WIDTH))::get(
                this, "", "vif", vif))
            `uvm_fatal("CFG_ERR",
                "fifo_driver: virtual interface 'vif' not found in config_db")
    endfunction

    // -------------------------------------------------------------------------
    // run_phase — apply reset, then process transactions forever
    // -------------------------------------------------------------------------
    task run_phase(uvm_phase phase);
        // Initialize all driven signals to safe defaults
        init_signals();

        // Assert reset for 8 write-clock cycles
        apply_reset();

        // Main driver loop
        forever begin
            fifo_transaction trans;
            seq_item_port.get_next_item(trans);
            `uvm_info(get_type_name(),
                $sformatf("Driving: %s", trans.convert2string()), UVM_HIGH)
            drive_transaction(trans);
            seq_item_port.item_done();
        end
    endtask

    // -------------------------------------------------------------------------
    // init_signals — drive all outputs to de-asserted state
    // -------------------------------------------------------------------------
    task init_signals();
        vif.reset            <= 1'b0;
        vif.wr_cb.wr_en      <= 1'b0;
        vif.wr_cb.data_in    <= '0;
        vif.rd_cb.rd_en      <= 1'b0;
    endtask

    // -------------------------------------------------------------------------
    // apply_reset — pulse reset low for reset_cycles, then de-assert
    // -------------------------------------------------------------------------
    task apply_reset(int unsigned reset_cycles = 8);
        vif.reset <= 1'b0;
        repeat(reset_cycles) @(vif.wr_cb);
        @(vif.rd_cb);   // also wait for rd domain to see reset
        vif.reset <= 1'b1;
        repeat(2) @(vif.wr_cb);
        `uvm_info(get_type_name(), "Reset de-asserted", UVM_MEDIUM)
    endtask

    // -------------------------------------------------------------------------
    // drive_transaction — dispatch based on trans_type
    // -------------------------------------------------------------------------
    task drive_transaction(fifo_transaction trans);

        // Insert inter-transaction delay if requested
        if (trans.delay_cycles > 0) begin
            repeat(trans.delay_cycles) @(vif.wr_cb);
        end

        case (trans.trans_type)
            // -----------------------------------------------------------------
            WRITE: drive_write(trans);
            // -----------------------------------------------------------------
            READ:  drive_read(trans);
            // -----------------------------------------------------------------
            WRITE_READ: begin
                // Fork write and read in parallel — they run on different clocks
                fork
                    drive_write(trans);
                    drive_read(trans);
                join
            end
            // -----------------------------------------------------------------
            IDLE: begin
                @(vif.wr_cb);
                vif.wr_cb.wr_en  <= 1'b0;
                vif.rd_cb.rd_en  <= 1'b0;
            end
        endcase
    endtask

    // -------------------------------------------------------------------------
    // drive_write — assert wr_en + data_in for one wr_clk cycle
    // -------------------------------------------------------------------------
    task drive_write(fifo_transaction trans);
        @(vif.wr_cb);
        vif.wr_cb.wr_en   <= trans.wr_en;
        vif.wr_cb.data_in <= trans.data_in;
        @(vif.wr_cb);               // hold for one cycle
        vif.wr_cb.wr_en   <= 1'b0; // de-assert
    endtask

    // -------------------------------------------------------------------------
    // drive_read — assert rd_en for one rd_clk cycle
    // -------------------------------------------------------------------------
    task drive_read(fifo_transaction trans);
        @(vif.rd_cb);
        vif.rd_cb.rd_en   <= trans.rd_en;
        @(vif.rd_cb);               // hold for one cycle
        vif.rd_cb.rd_en   <= 1'b0; // de-assert
    endtask

endclass : fifo_driver