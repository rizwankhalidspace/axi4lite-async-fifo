`timescale 1ns/1ps

module axi4_lite_fifo #(
    parameter int DATA_WIDTH = 32,
    parameter int ADDR_WIDTH = 4
) (
    // AXI4-Lite Global Clock & Reset (CPU Domain)
    input  logic                    aclk,
    input  logic                    aresetn,

    // AXI4-Lite Write Address Channel
    input  logic [3:0]              s_axi_awaddr,
    input  logic                    s_axi_awvalid,
    output logic                    s_axi_awready,

    // AXI4-Lite Write Data Channel
    input  logic [DATA_WIDTH-1:0]   s_axi_wdata,
    input  logic [3:0]              s_axi_wstrb,
    input  logic                    s_axi_wvalid,
    output logic                    s_axi_wready,

    // AXI4-Lite Write Response Channel
    output logic [1:0]              s_axi_bresp,
    output logic                    s_axi_bvalid,
    input  logic                    s_axi_bready,

    // AXI4-Lite Read Address Channel
    input  logic [3:0]              s_axi_araddr,
    input  logic                    s_axi_arvalid,
    output logic                    s_axi_arready,

    // AXI4-Lite Read Data Channel
    output logic [DATA_WIDTH-1:0]   s_axi_rdata,
    output logic [1:0]              s_axi_rresp,
    output logic                    s_axi_rvalid,
    input  logic                    s_axi_rready
);
    // Internal FIFO wires
    logic                  fifo_winc;
    logic [DATA_WIDTH-1:0] fifo_wdata;
    logic                  fifo_wfull;
    logic                  fifo_rinc;
    logic [DATA_WIDTH-1:0] fifo_rdata;
    logic                  fifo_rempty;

    // Instantiate the formally verified Async FIFO
    async_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) u_async_fifo (
        .wclk   (aclk),
        .wrst_n (aresetn),
        .winc   (fifo_winc),
        .wdata  (fifo_wdata),
        .wfull  (fifo_wfull),
        .rclk   (aclk),
        .rrst_n (aresetn),
        .rinc   (fifo_rinc),
        .rdata  (fifo_rdata),
        .rempty (fifo_rempty)
    );

    // ---------------------------------------------------------
    // AXI4-Lite Write Handshake (AW + W -> B)
    // ---------------------------------------------------------
    logic write_ready_to_fire;
    assign write_ready_to_fire = s_axi_awvalid && s_axi_wvalid && !s_axi_bvalid &&
                                 ((s_axi_awaddr != 4'h0) || !fifo_wfull);

    assign s_axi_awready = write_ready_to_fire;
    assign s_axi_wready  = write_ready_to_fire;

    always_ff @(posedge aclk or negedge aresetn) begin
        if (!aresetn) begin
            s_axi_bvalid <= 1'b0;
            s_axi_bresp  <= 2'b00; // OKAY
            fifo_winc    <= 1'b0;
            fifo_wdata   <= '0;
        end else begin
            fifo_winc <= 1'b0; // Default single-cycle pulse

            if (write_ready_to_fire) begin
                s_axi_bvalid <= 1'b1;
                if (s_axi_awaddr == 4'h0) begin
                    fifo_winc  <= 1'b1;
                    fifo_wdata <= s_axi_wdata;
                    s_axi_bresp <= 2'b00; // OKAY
                end else begin
                    s_axi_bresp <= 2'b10; // SLVERR (Invalid write address)
                end
            end else if (s_axi_bvalid && s_axi_bready) begin
                s_axi_bvalid <= 1'b0;
            end
        end
    end

    // ---------------------------------------------------------
    // AXI4-Lite Read Handshake (AR -> R)
    // ---------------------------------------------------------
    assign s_axi_arready = s_axi_arvalid && !s_axi_rvalid;

    always_ff @(posedge aclk or negedge aresetn) begin
        if (!aresetn) begin
            s_axi_rvalid <= 1'b0;
            s_axi_rdata  <= '0;
            s_axi_rresp  <= 2'b00;
            fifo_rinc    <= 1'b0;
        end else begin
            fifo_rinc <= 1'b0; // Default single-cycle pulse

            if (s_axi_arready) begin
                s_axi_rvalid <= 1'b1;
                case (s_axi_araddr)
                    4'h4: begin // RX_DATA pop
                        s_axi_rresp <= 2'b00;
                        if (!fifo_rempty) begin
                            s_axi_rdata <= fifo_rdata;
                            fifo_rinc   <= 1'b1;
                        end else begin
                            s_axi_rdata <= '0;
                        end
                    end
                    4'h8: begin // STATUS register
                        s_axi_rresp <= 2'b00;
                        s_axi_rdata <= {{(DATA_WIDTH-2){1'b0}}, fifo_wfull, fifo_rempty};
                    end
                    default: begin
                        s_axi_rresp <= 2'b10; // SLVERR
                        s_axi_rdata <= 32'hDEAD_BEEF;
                    end
                endcase
            end else if (s_axi_rvalid && s_axi_rready) begin
                s_axi_rvalid <= 1'b0;
            end
        end
    end

    wire _unused_ok = &{1'b0, s_axi_wstrb, 1'b0};

endmodule

