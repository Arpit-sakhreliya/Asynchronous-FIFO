// =============================================================================
// File        : fifo_agent.sv
// Description : UVM Agent for Async FIFO.
//               Active agent: contains driver, monitor, and sequencer.
//               Monitor analysis ports are exposed at agent level so the
//               environment can connect them to scoreboard and coverage.
// =============================================================================

class fifo_agent extends uvm_agent;
    `uvm_component_utils(fifo_agent)

    // -------------------------------------------------------------------------
    // Sub-components
    // -------------------------------------------------------------------------
    fifo_driver                          drv;
    fifo_monitor                         mon;
    uvm_sequencer #(fifo_transaction)    seqr;

    // -------------------------------------------------------------------------
    // Analysis ports — forwarded from monitor for environment connections
    // -------------------------------------------------------------------------
    uvm_analysis_port #(fifo_transaction) wr_ap;
    uvm_analysis_port #(fifo_transaction) rd_ap;

    // -------------------------------------------------------------------------
    // Constructor
    // -------------------------------------------------------------------------
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // -------------------------------------------------------------------------
    // build_phase — create driver, monitor, sequencer (when active)
    // -------------------------------------------------------------------------
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        mon  = fifo_monitor::type_id::create("mon",  this);

        if (get_is_active() == UVM_ACTIVE) begin
            drv  = fifo_driver::type_id::create("drv",  this);
            seqr = uvm_sequencer #(fifo_transaction)::type_id::create("seqr", this);
        end
    endfunction

    // -------------------------------------------------------------------------
    // connect_phase — wire driver to sequencer; expose monitor ports
    // -------------------------------------------------------------------------
    function void connect_phase(uvm_phase phase);
        // Connect driver's seq_item_port to sequencer's seq_item_export
        if (get_is_active() == UVM_ACTIVE)
            drv.seq_item_port.connect(seqr.seq_item_export);

        // Expose monitor's analysis ports at agent level
        wr_ap = mon.wr_ap;
        rd_ap = mon.rd_ap;
    endfunction

endclass : fifo_agent