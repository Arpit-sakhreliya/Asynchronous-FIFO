// =============================================================================
// File        : fifo_pkg.sv
// Description : UVM package for Async FIFO verification.
//               Imports UVM library, defines package-level parameters and types,
//               then includes all verification component files in dependency order.
//
// Compile order for this package:
//   1. fifo_if.sv              (interface — compiled separately, before package)
//   2. fifo_pkg.sv             (this file — pulls in all classes below)
//   3. fifo_tb_top.sv          (top-level TB — compiled last, imports pkg)
// =============================================================================

package fifo_pkg;

    // -------------------------------------------------------------------------
    // Import UVM
    // -------------------------------------------------------------------------
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    // =========================================================================
    // Package-level parameters
    // These propagate to all classes inside the package.
    // Adjust here to change DUT configuration without touching component code.
    // =========================================================================
    localparam int FIFO_WIDTH = 8;    // Must match DUT WIDTH parameter
    localparam int FIFO_DEPTH = 8;    // Must match DUT DEPTH parameter

    // =========================================================================
    // Transaction type enum
    // Defined here so it is visible to ALL classes in the package.
    // =========================================================================
    typedef enum logic [1:0] {
        WRITE      = 2'b00,
        READ       = 2'b01,
        WRITE_READ = 2'b10,
        IDLE       = 2'b11
    } trans_type_e;

    // =========================================================================
    // Analysis implementation macros for scoreboard and coverage.
    // These MUST be declared before the classes that use them.
    // Generates write_write() and write_read() method hooks.
    // =========================================================================
    `uvm_analysis_imp_decl(_write)
    `uvm_analysis_imp_decl(_read)

    // =========================================================================
    // Include verification components — ORDER MATTERS
    // Each file depends on types/classes defined in files above it.
    // =========================================================================

    `include "fifo_transaction.sv"   // Sequence item (depends on: trans_type_e)
    `include "fifo_sequences.sv"     // Sequences     (depends on: fifo_transaction)
    `include "fifo_driver.sv"        // Driver        (depends on: fifo_transaction)
    `include "fifo_monitor.sv"       // Monitor       (depends on: fifo_transaction)
    `include "fifo_agent.sv"         // Agent         (depends on: driver, monitor)
    `include "fifo_coverage.sv"      // Coverage      (depends on: fifo_transaction, imp macros)
    `include "fifo_scoreboard.sv"    // Scoreboard    (depends on: fifo_transaction, imp macros)
    `include "fifo_env.sv"           // Environment   (depends on: agent, scb, cov)
    `include "fifo_tests.sv"         // Tests         (depends on: env, sequences)

endpackage : fifo_pkg