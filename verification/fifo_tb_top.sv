// =============================================================================
// File        : fifo_tb_top.sv
//
// FIX: config_db set path changed from "uvm_test_top.*" to "*"
//      "uvm_test_top.*" only matches CHILDREN of uvm_test_top.
//      The test class itself IS uvm_test_top, so it could not get the vif.
//      "*" makes the vif globally accessible to any component at any level.
// =============================================================================

`timescale 1ns/1ps

import uvm_pkg::*;
`include "uvm_macros.svh"
import fifo_pkg::*;

module fifo_tb_top;

    localparam int WIDTH = FIFO_WIDTH;
    localparam int DEPTH = FIFO_DEPTH;

    // Clocks
    logic wr_clk = 1'b0;
    logic rd_clk = 1'b0;
    always #5.0  wr_clk = ~wr_clk;   // 100 MHz
    always #6.85 rd_clk = ~rd_clk;   //  73 MHz

    // Interface
    fifo_if #(.WIDTH(WIDTH)) fifo_vif (.wr_clk(wr_clk), .rd_clk(rd_clk));

    // DUT
    async_fifo #(.WIDTH(WIDTH), .DEPTH(DEPTH)) dut (
        .wr_clk    (fifo_vif.wr_clk),
        .wr_en     (fifo_vif.wr_en),
        .data_in   (fifo_vif.data_in),
        .full      (fifo_vif.full),
        .wr_ack    (fifo_vif.wr_ack),
        .rd_clk    (fifo_vif.rd_clk),
        .rd_en     (fifo_vif.rd_en),
        .data_out  (fifo_vif.data_out),
        .empty     (fifo_vif.empty),
        .valid_out (fifo_vif.valid_out),
        .reset     (fifo_vif.reset)
    );

    initial begin
        // FIX: use "*" so ALL components (including the test itself) can get vif
        uvm_config_db #(virtual fifo_if #(WIDTH))::set(null, "*", "vif", fifo_vif);
        run_test("fifo_stress_test");
    end

    // Watchdog
    initial begin
        #500_000ns;
        `uvm_fatal("TIMEOUT", "Simulation exceeded 500us")
    end

    initial begin
        $dumpfile("fifo_waves.vcd");
        $dumpvars(0, fifo_tb_top);
    end

endmodule : fifo_tb_top
