`timescale 1ns/1ps

module tb_async_fifo;
    localparam int DATA_WIDTH = 32;
    localparam int ADDR_WIDTH = 4;

    logic                  wclk = 0, wrst_n = 0, winc = 0, wfull;
    logic [DATA_WIDTH-1:0] wdata = '0;
    logic                  rclk = 0, rrst_n = 0, rinc = 0, rempty;
    logic [DATA_WIDTH-1:0] rdata;

    // Asynchronous clocks: 100 MHz write vs ~142.8 MHz read
    always #5.0 wclk = ~wclk;
    always #3.5 rclk = ~rclk;

    async_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) dut (
        .wclk   (wclk),
        .wrst_n (wrst_n),
        .winc   (winc),
        .wdata  (wdata),
        .wfull  (wfull),
        .rclk   (rclk),
        .rrst_n (rrst_n),
        .rinc   (rinc),
        .rdata  (rdata),
        .rempty (rempty)
    );

    logic [DATA_WIDTH-1:0] scoreboard [0:255];
    int pushed = 0;
    int popped = 0;
    int errors = 0;
    logic [DATA_WIDTH-1:0] rand_word;

    // Write Domain Driver (100 MHz)
    always @(posedge wclk) begin
        if (!wrst_n) begin
            winc <= 1'b0;
        end else if (pushed < 200 && !wfull && ({$random} % 2 == 1)) begin
            rand_word = $random;
            winc  <= 1'b1;
            wdata <= rand_word;
            scoreboard[pushed] = rand_word;
            pushed <= pushed + 1;
        end else begin
            winc <= 1'b0;
        end
    end

    // Read Domain Driver (142.8 MHz)
    always @(posedge rclk) begin
        if (!rrst_n) begin
            rinc <= 1'b0;
        end else if (popped < 200 && !rempty && ({$random} % 2 == 1)) begin
            rinc <= 1'b1;
            #1;
            if (rdata !== scoreboard[popped]) begin
                $display("[ERROR] Word %0d: got %h, expected %h", popped, rdata, scoreboard[popped]);
                errors <= errors + 1;
            end
            popped <= popped + 1;
        end else begin
            rinc <= 1'b0;
        end
    end

    // Test Coordinator
    initial begin
        $dumpfile("fifo.vcd");
        $dumpvars(0, tb_async_fifo);

        #25;
        wrst_n = 1;
        rrst_n = 1;

        #50000; // Run for 50 microseconds (plenty of time for all 200 words)

        if (errors == 0 && pushed == 200 && popped == 200)
            $display("\n[PASS] 200 asynchronous CDC transfers verified with 0 errors!\n");
        else
            $display("\n[FAIL] pushed=%0d, popped=%0d, errors=%0d\n", pushed, popped, errors);
        $finish;
    end
endmodule
