// =============================================================================
// File        : fifo_env.sv
// Description : UVM Environment for Async FIFO.
//               Instantiates agent, scoreboard, and coverage collector.
//               Connects monitor analysis ports to scoreboard and coverage.
//
//               Connection diagram:
//
//   ┌─────────────────────────────────────────────────────────┐
//   │  fifo_env                                               │
//   │                                                         │
//   │  ┌──────────────┐    wr_ap ──► ┌─────────────────┐     │
//   │  │  fifo_agent  │              │ fifo_scoreboard │     │
//   │  │  ┌────────┐  │    rd_ap ──► │                 │     │
//   │  │  │ driver │  │              └─────────────────┘     │
//   │  │  │ seqr   │  │    wr_ap ──► ┌─────────────────┐     │
//   │  │  │ mon    │  │    rd_ap ──► │ fifo_coverage   │     │
//   │  │  └────────┘  │              └─────────────────┘     │
//   │  └──────────────┘                                       │
//   └─────────────────────────────────────────────────────────┘
// =============================================================================

class fifo_env extends uvm_env;
    `uvm_component_utils(fifo_env)

    // -------------------------------------------------------------------------
    // Sub-components
    // -------------------------------------------------------------------------
    fifo_agent       agent;
    fifo_scoreboard  scb;
    fifo_coverage    cov;

    // -------------------------------------------------------------------------
    // Constructor
    // -------------------------------------------------------------------------
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // -------------------------------------------------------------------------
    // build_phase — create all sub-components
    // -------------------------------------------------------------------------
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agent = fifo_agent::type_id::create      ("agent", this);
        scb   = fifo_scoreboard::type_id::create ("scb",   this);
        cov   = fifo_coverage::type_id::create   ("cov",   this);
    endfunction

    // -------------------------------------------------------------------------
    // connect_phase — wire analysis ports
    // -------------------------------------------------------------------------
    function void connect_phase(uvm_phase phase);
        // Monitor write-domain port → scoreboard write export
        agent.wr_ap.connect(scb.wr_export);

        // Monitor read-domain port → scoreboard read export
        agent.rd_ap.connect(scb.rd_export);

        // Monitor write-domain port → coverage write export
        agent.wr_ap.connect(cov.wr_export);

        // Monitor read-domain port → coverage read export
        agent.rd_ap.connect(cov.rd_export);
    endfunction

endclass : fifo_env