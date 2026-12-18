`timescale 1ns/1ps

module async_fifo #(
    parameter int DATA_WIDTH = 32,
    parameter int ADDR_WIDTH = 4  // Depth = 2^ADDR_WIDTH = 16
) (
    // Write Domain
    input  logic                  wclk,
    input  logic                  wrst_n,
    input  logic                  winc,
    input  logic [DATA_WIDTH-1:0] wdata,
    output logic                  wfull,

    // Read Domain
    input  logic                  rclk,
    input  logic                  rrst_n,
    input  logic                  rinc,
    output logic [DATA_WIDTH-1:0] rdata,
    output logic                  rempty
);
    localparam int DEPTH = 1 << ADDR_WIDTH;

    logic [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    logic [ADDR_WIDTH:0] wbin, wbin_next;
    logic [ADDR_WIDTH:0] wgray, wgray_next;
    logic [ADDR_WIDTH:0] rptr_sync;
    logic                wfull_val;

    logic [ADDR_WIDTH:0] rbin, rbin_next;
    logic [ADDR_WIDTH:0] rgray, rgray_next;
    logic [ADDR_WIDTH:0] wptr_sync;
    logic                rempty_val;

    // Synchronize pointers across clock domains
    sync_2ff #(.WIDTH(ADDR_WIDTH+1)) u_sync_r2w (
        .clk   (wclk),
        .rst_n (wrst_n),
        .din   (rgray),
        .dout  (rptr_sync)
    );

    sync_2ff #(.WIDTH(ADDR_WIDTH+1)) u_sync_w2r (
        .clk   (rclk),
        .rst_n (rrst_n),
        .din   (wgray),
        .dout  (wptr_sync)
    );

    // Write Domain Logic (loop-free, registered wfull)
    assign wbin_next = wbin + {{ADDR_WIDTH{1'b0}}, (winc & ~wfull)};
    assign wgray_next = (wbin_next >> 1) ^ wbin_next;
    assign wfull_val  = (wgray_next == {~rptr_sync[ADDR_WIDTH:ADDR_WIDTH-1], rptr_sync[ADDR_WIDTH-2:0]});

    always_ff @(posedge wclk or negedge wrst_n) begin
        if (!wrst_n) begin
            wbin  <= '0;
            wgray <= '0;
            wfull <= 1'b0;
        end else begin
            wbin  <= wbin_next;
            wgray <= wgray_next;
            wfull <= wfull_val;
        end
    end

    always_ff @(posedge wclk) begin
        if (winc && !wfull) begin
            mem[wbin[ADDR_WIDTH-1:0]] <= wdata;
        end
    end

    // Read Domain Logic (loop-free, registered rempty)
    assign rbin_next = rbin + {{ADDR_WIDTH{1'b0}}, (rinc & ~rempty)};
    assign rgray_next = (rbin_next >> 1) ^ rbin_next;
    assign rempty_val = (rgray_next == wptr_sync);

    always_ff @(posedge rclk or negedge rrst_n) begin
        if (!rrst_n) begin
            rbin   <= '0;
            rgray  <= '0;
            rempty <= 1'b1;
        end else begin
            rbin   <= rbin_next;
            rgray  <= rgray_next;
            rempty <= rempty_val;
        end
    end

    assign rdata = mem[rbin[ADDR_WIDTH-1:0]];

`ifdef FORMAL
    logic f_past_valid_w = 0;
    logic f_past_valid_r = 0;
    always @(posedge wclk) f_past_valid_w <= 1;
    always @(posedge rclk) f_past_valid_r <= 1;

    // Assume clean startup, unified reset, and live (non-frozen) clocks
    initial assume (!wrst_n && !rrst_n);
    always @($global_clock) begin
        assume (wrst_n == rrst_n);
        if (!$rose(wclk)) assume ($stable(wrst_n));
        if ($past(wrst_n)) assume (wrst_n);

        // Fairness: neither clock can freeze for 2 consecutive steps
        if ($past(wclk) == wclk) assume ($changed(wclk));
        if ($past(rclk) == rclk) assume ($changed(rclk));
    end

    // 1. Gray pointers change by at most 1 bit per clock
    always @(posedge wclk) begin
        if (f_past_valid_w && wrst_n && $past(wrst_n))
            assert($onehot0(wgray ^ $past(wgray)));
    end

    always @(posedge rclk) begin
        if (f_past_valid_r && rrst_n && $past(rrst_n))
            assert($onehot0(rgray ^ $past(rgray)));
    end

    // 2. True FIFO Safety Law: occupancy is ALWAYS between 0 and DEPTH (never overflows or underflows)
    always @($global_clock) begin
        if (wrst_n && rrst_n)
            assert((wbin - rbin) <= (ADDR_WIDTH+1)'(DEPTH));
    end

`endif


endmodule
