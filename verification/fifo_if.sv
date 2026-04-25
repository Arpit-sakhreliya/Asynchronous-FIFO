// =============================================================================
// File        : fifo_if.sv
// Description : SystemVerilog interface for Async FIFO UVM testbench.
//
// FIX: Added `timescale 1ns/1ps to match fifo_tb_top.sv.
//      QuestaSim requires ALL modules/interfaces in the design to have a
//      consistent timescale — missing it causes vsim-3009 "Error loading design".
// =============================================================================

`timescale 1ns/1ps

interface fifo_if #(parameter int WIDTH = 8)(
    input logic wr_clk,
    input logic rd_clk
);

    // -------------------------------------------------------------------------
    // Signals
    // -------------------------------------------------------------------------
    logic             reset;

    logic             wr_en;
    logic [WIDTH-1:0] data_in;
    logic             full;
    logic             wr_ack;

    logic             rd_en;
    logic [WIDTH-1:0] data_out;
    logic             empty;
    logic             valid_out;

    // -------------------------------------------------------------------------
    // Write-domain clocking block
    // -------------------------------------------------------------------------
    clocking wr_cb @(posedge wr_clk);
        default input #1step output #1;
        input  full, wr_ack;
        output wr_en, data_in;
    endclocking

    // -------------------------------------------------------------------------
    // Read-domain clocking block
    // -------------------------------------------------------------------------
    clocking rd_cb @(posedge rd_clk);
        default input #1step output #1;
        input  empty, valid_out, data_out;
        output rd_en;
    endclocking

    // -------------------------------------------------------------------------
    // Modports
    // -------------------------------------------------------------------------
    modport TB (
        clocking wr_cb,
        clocking rd_cb,
        output   reset
    );

    modport MONITOR (
        input wr_clk, rd_clk,
        input reset, wr_en, data_in, full, wr_ack,
        input rd_en, data_out, empty, valid_out
    );

endinterface : fifo_if
