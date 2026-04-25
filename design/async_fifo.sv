// =============================================================================
// File        : async_fifo.sv
// Description : Parameterized Asynchronous FIFO Buffer
//               - Separate read and write clock domains
//               - Gray-code pointer synchronization (Clifford Cummings method)
//               - 2-flop metastability synchronizers
//               - Single active-low reset shared across both domains
//
// Parameters  : WIDTH  - Data bus width    (default: 8 bits)
//               DEPTH  - FIFO depth        (default: 8 entries, must be power of 2)
//
// =============================================================================

module async_fifo #(
    parameter int WIDTH = 8,    // Data width
    parameter int DEPTH = 8     // FIFO depth — MUST be a power of 2
)(
    // -------------------------------------------------------------------------
    // Write Clock Domain
    // -------------------------------------------------------------------------
    input  logic              wr_clk,
    input  logic              wr_en,
    input  logic [WIDTH-1:0]  data_in,
    output logic              full,
    output logic              wr_ack,     // 1 cycle pulse — write was accepted

    // -------------------------------------------------------------------------
    // Read Clock Domain
    // -------------------------------------------------------------------------
    input  logic              rd_clk,
    input  logic              rd_en,
    output logic [WIDTH-1:0]  data_out,
    output logic              empty,
    output logic              valid_out,  // 1 cycle pulse — data_out is valid

    // -------------------------------------------------------------------------
    // Reset — active-low, applied asynchronously to both domains
    // -------------------------------------------------------------------------
    input  logic              reset       // active-low asynchronous reset
);

    // =========================================================================
    // Local parameters
    // =========================================================================
    localparam int ADDR_W  = $clog2(DEPTH);  // e.g., 3 for DEPTH=8
    localparam int PTR_W   = ADDR_W + 1;     // extra MSB for full/empty detect

    // =========================================================================
    // Internal signals
    // =========================================================================

    // --- Write domain pointers -----------------------------------------------
    logic [PTR_W-1:0] wr_ptr_bin;          // binary write pointer
    logic [PTR_W-1:0] wr_ptr_bin_next;
    logic [PTR_W-1:0] wr_ptr_gray;         // Gray write pointer
    logic [PTR_W-1:0] wr_ptr_gray_next;

    // --- Read domain pointers ------------------------------------------------
    logic [PTR_W-1:0] rd_ptr_bin;          // binary read pointer
    logic [PTR_W-1:0] rd_ptr_bin_next;
    logic [PTR_W-1:0] rd_ptr_gray;         // Gray read pointer
    logic [PTR_W-1:0] rd_ptr_gray_next;

    // --- 2-flop synchronizers ------------------------------------------------
    // rd_ptr_gray synchronized into write domain
    logic [PTR_W-1:0] rd_ptr_gray_sync1, rd_ptr_gray_sync2;
    // wr_ptr_gray synchronized into read domain
    logic [PTR_W-1:0] wr_ptr_gray_sync1, wr_ptr_gray_sync2;

    // --- Combinational flag signals ------------------------------------------
    logic full_next;
    logic empty_next;

    // --- Memory array --------------------------------------------------------
    logic [WIDTH-1:0] mem [0:DEPTH-1];

    // =========================================================================
    // WRITE CLOCK DOMAIN
    // =========================================================================

    // -------------------------------------------------------------------------
    // Next write pointer (combinational)
    // Only increment when write is valid (wr_en HIGH and FIFO not full)
    // -------------------------------------------------------------------------
    assign wr_ptr_bin_next  = wr_ptr_bin + {{(PTR_W-1){1'b0}}, (wr_en & ~full)};
    assign wr_ptr_gray_next = wr_ptr_bin_next ^ (wr_ptr_bin_next >> 1); // bin→gray

    // -------------------------------------------------------------------------
    // Write pointer registers — clocked on wr_clk
    // -------------------------------------------------------------------------
    always_ff @(posedge wr_clk or negedge reset) begin
        if (!reset) begin
            wr_ptr_bin  <= '0;
            wr_ptr_gray <= '0;
        end else begin
            wr_ptr_bin  <= wr_ptr_bin_next;
            wr_ptr_gray <= wr_ptr_gray_next;
        end
    end

    // -------------------------------------------------------------------------
    // Synchronize rd_ptr_gray into write domain (2-flop)
    // -------------------------------------------------------------------------
    always_ff @(posedge wr_clk or negedge reset) begin
        if (!reset) begin
            rd_ptr_gray_sync1 <= '0;
            rd_ptr_gray_sync2 <= '0;
        end else begin
            rd_ptr_gray_sync1 <= rd_ptr_gray;         // stage 1
            rd_ptr_gray_sync2 <= rd_ptr_gray_sync1;   // stage 2 (stable)
        end
    end

    // -------------------------------------------------------------------------
    // FULL flag generation
    // Full when the NEXT write Gray pointer equals the synchronized read Gray
    // pointer with its top TWO bits inverted (Cummings 2-bit inversion rule).
    //
    //  wr_gray_next[PTR_W-1]   != rd_gray_sync[PTR_W-1]   (MSB  inverted)
    //  wr_gray_next[PTR_W-2]   != rd_gray_sync[PTR_W-2]   (MSB-1 inverted)
    //  wr_gray_next[PTR_W-3:0] == rd_gray_sync[PTR_W-3:0] (rest unchanged)
    // -------------------------------------------------------------------------
    assign full_next = (wr_ptr_gray_next == {~rd_ptr_gray_sync2[PTR_W-1:PTR_W-2],rd_ptr_gray_sync2[PTR_W-3:0]});

    // Register full for glitch-free output
    always_ff @(posedge wr_clk or negedge reset) begin
        if (!reset) full <= 1'b0;
        else        full <= full_next;
    end

    // -------------------------------------------------------------------------
    // Write acknowledge — registered 1-cycle pulse
    // -------------------------------------------------------------------------
    always_ff @(posedge wr_clk or negedge reset) begin
        if (!reset) wr_ack <= 1'b0;
        else        wr_ack <= wr_en & ~full;
    end

    // -------------------------------------------------------------------------
    // Memory write — only when wr_en is asserted and FIFO is not full
    // -------------------------------------------------------------------------
    always_ff @(posedge wr_clk) begin
        if (wr_en && !full)
            mem[wr_ptr_bin[ADDR_W-1:0]] <= data_in;
    end

    // =========================================================================
    // READ CLOCK DOMAIN
    // =========================================================================

    // -------------------------------------------------------------------------
    // Next read pointer (combinational)
    // Only increment when read is valid (rd_en HIGH and FIFO not empty)
    // -------------------------------------------------------------------------
    assign rd_ptr_bin_next  = rd_ptr_bin + {{(PTR_W-1){1'b0}}, (rd_en & ~empty)};
    assign rd_ptr_gray_next = rd_ptr_bin_next ^ (rd_ptr_bin_next >> 1); // bin→gray

    // -------------------------------------------------------------------------
    // Read pointer registers — clocked on rd_clk
    // -------------------------------------------------------------------------
    always_ff @(posedge rd_clk or negedge reset) begin
        if (!reset) begin
            rd_ptr_bin  <= '0;
            rd_ptr_gray <= '0;
        end else begin
            rd_ptr_bin  <= rd_ptr_bin_next;
            rd_ptr_gray <= rd_ptr_gray_next;
        end
    end

    // -------------------------------------------------------------------------
    // Synchronize wr_ptr_gray into read domain (2-flop)
    // -------------------------------------------------------------------------
    always_ff @(posedge rd_clk or negedge reset) begin
        if (!reset) begin
            wr_ptr_gray_sync1 <= '0;
            wr_ptr_gray_sync2 <= '0;
        end else begin
            wr_ptr_gray_sync1 <= wr_ptr_gray;         // stage 1
            wr_ptr_gray_sync2 <= wr_ptr_gray_sync1;   // stage 2 (stable)
        end
    end

    // -------------------------------------------------------------------------
    // EMPTY flag generation
    // Empty when the NEXT read Gray pointer equals the synchronized write Gray
    // pointer exactly (all bits match — no bit inversion needed for empty).
    // -------------------------------------------------------------------------
    assign empty_next = (rd_ptr_gray_next == wr_ptr_gray_sync2);

    // Register empty for glitch-free output
    always_ff @(posedge rd_clk or negedge reset) begin
        if (!reset) empty <= 1'b1;   // FIFO starts empty after reset
        else        empty <= empty_next;
    end

    // -------------------------------------------------------------------------
    // Valid out — registered 1-cycle pulse
    // -------------------------------------------------------------------------
    always_ff @(posedge rd_clk or negedge reset) begin
        if (!reset) valid_out <= 1'b0;
        else        valid_out <= rd_en & ~empty;
    end

    // -------------------------------------------------------------------------
    // Memory read — registered output (synchronous to rd_clk)
    // data_out is valid one cycle after rd_en is asserted
    // -------------------------------------------------------------------------
    always_ff @(posedge rd_clk) begin
        if (rd_en && !empty)
            data_out <= mem[rd_ptr_bin[ADDR_W-1:0]];
    end

    // =========================================================================
    // Parameter sanity check (elaboration-time)
    // =========================================================================
    initial begin
        if (DEPTH != (1 << ADDR_W)) begin
            $fatal(1, "[async_fifo] DEPTH=%0d is not a power of 2!", DEPTH);
        end
        if (DEPTH < 2) begin
            $fatal(1, "[async_fifo] DEPTH must be >= 2");
        end
        $display("[async_fifo] WIDTH=%0d  DEPTH=%0d  ADDR_W=%0d  PTR_W=%0d",
                  WIDTH, DEPTH, ADDR_W, PTR_W);
    end

endmodule : async_fifo