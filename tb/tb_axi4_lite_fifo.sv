`timescale 1ns/1ns

module tb_axi4_lite_fifo;
    localparam int DATA_WIDTH = 32;
    localparam int ADDR_WIDTH = 4;

    logic                  aclk = 0;
    logic                  aresetn = 0;
    logic [3:0]            s_axi_awaddr = 0;
    logic                  s_axi_awvalid = 0;
    logic                  s_axi_awready;
    logic [DATA_WIDTH-1:0] s_axi_wdata = 0;
    logic [3:0]            s_axi_wstrb = 4'hF;
    logic                  s_axi_wvalid = 0;
    logic                  s_axi_wready;
    logic [1:0]            s_axi_bresp;
    logic                  s_axi_bvalid;
    logic                  s_axi_bready = 0;
    logic [3:0]            s_axi_araddr = 0;
    logic                  s_axi_arvalid = 0;
    logic                  s_axi_arready;
    logic [DATA_WIDTH-1:0] s_axi_rdata;
    logic [1:0]            s_axi_rresp;
    logic                  s_axi_rvalid;
    logic                  s_axi_rready = 0;

    always #5 aclk = ~aclk; // 100 MHz AXI Clock

    axi4_lite_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) dut (
        .aclk          (aclk),
        .aresetn       (aresetn),
        .s_axi_awaddr  (s_axi_awaddr),
        .s_axi_awvalid (s_axi_awvalid),
        .s_axi_awready (s_axi_awready),
        .s_axi_wdata   (s_axi_wdata),
        .s_axi_wstrb   (s_axi_wstrb),
        .s_axi_wvalid  (s_axi_wvalid),
        .s_axi_wready  (s_axi_wready),
        .s_axi_bresp   (s_axi_bresp),
        .s_axi_bvalid  (s_axi_bvalid),
        .s_axi_bready  (s_axi_bready),
        .s_axi_araddr  (s_axi_araddr),
        .s_axi_arvalid (s_axi_arvalid),
        .s_axi_arready (s_axi_arready),
        .s_axi_rdata   (s_axi_rdata),
        .s_axi_rresp   (s_axi_rresp),
        .s_axi_rvalid  (s_axi_rvalid),
        .s_axi_rready  (s_axi_rready)
    );

    // CPU AXI4-Lite Write Task
    task automatic axi_write(input logic [3:0] addr, input logic [31:0] data, output logic [1:0] resp);
        @(posedge aclk);
        s_axi_awaddr  <= addr;
        s_axi_awvalid <= 1'b1;
        s_axi_wdata   <= data;
        s_axi_wvalid  <= 1'b1;
        s_axi_bready  <= 1'b1;
        while (!(s_axi_awready && s_axi_wready)) @(posedge aclk);
        @(posedge aclk);
        s_axi_awvalid <= 1'b0;
        s_axi_wvalid  <= 1'b0;
        while (!s_axi_bvalid) @(posedge aclk);
        resp = s_axi_bresp;
        @(posedge aclk);
        s_axi_bready <= 1'b0;
    endtask

    // CPU AXI4-Lite Read Task
    task automatic axi_read(input logic [3:0] addr, output logic [31:0] data, output logic [1:0] resp);
        @(posedge aclk);
        s_axi_araddr  <= addr;
        s_axi_arvalid <= 1'b1;
        s_axi_rready  <= 1'b1;
        while (!s_axi_arready) @(posedge aclk);
        @(posedge aclk);
        s_axi_arvalid <= 1'b0;
        while (!s_axi_rvalid) @(posedge aclk);
        data = s_axi_rdata;
        resp = s_axi_rresp;
        @(posedge aclk);
        s_axi_rready <= 1'b0;
    endtask

    logic [31:0] rdata_val;
    logic [1:0]  resp_val;
    int errors = 0;

    initial begin
        $dumpfile("axi_fifo.vcd");
        $dumpvars(0, tb_axi4_lite_fifo);

        #20 aresetn = 1;

        // 1. Check initial STATUS (0x08) -> rempty=1, wfull=0 -> 32'h1
        axi_read(4'h8, rdata_val, resp_val);
        if (rdata_val !== 32'h1 || resp_val !== 2'b00) begin
            $display("[FAIL] Initial status expected 1, got %h", rdata_val);
            errors++;
        end

        // 2. Push 4 words via AXI4-Lite TX_DATA (0x00)
        for (int i = 1; i <= 4; i++) begin
            axi_write(4'h0, 32'hCAFE_0000 + i, resp_val);
            if (resp_val !== 2'b00) errors++;
        end

        // Wait 3 cycles for CDC Gray pointers to synchronize
        repeat (3) @(posedge aclk);

        // 3. Pop 4 words via AXI4-Lite RX_DATA (0x04) and verify order
        for (int i = 1; i <= 4; i++) begin
            axi_read(4'h4, rdata_val, resp_val);
            if (rdata_val !== (32'hCAFE_0000 + i) || resp_val !== 2'b00) begin
                $display("[FAIL] Read %0d expected %h, got %h", i, 32'hCAFE_0000 + i, rdata_val);
                errors++;
            end
        end

        // 4. Verify invalid address (0x0C) returns SLVERR (2'b10)
        axi_read(4'hC, rdata_val, resp_val);
        if (resp_val !== 2'b10) begin
            $display("[FAIL] Expected SLVERR on 0x0C, got %b", resp_val);
            errors++;
        end

        #20;
        if (errors == 0)
            $display("\n[PASS] AXI4-Lite Async FIFO verified with 0 errors!\n");
        else
            $display("\n[FAIL] Total errors: %0d\n", errors);
        $finish;
    end
endmodule
