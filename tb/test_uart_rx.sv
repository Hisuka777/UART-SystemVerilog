`timescale 1ns/1ps

// Standalone RX regression: independently drive a serial input, not UART TX.
// Real two-stage synchronizer is included. No RTL changes in this milestone.
// Status: requires author's Questa run before claiming PASS.
module test_uart_rx;
    localparam int CLK_FREQ_HZ = 50_000_000;
    localparam int BAUD_RATE = 115_200;
    localparam int CPB = CLK_FREQ_HZ / BAUD_RATE; // 434
    localparam int HALF_CPB = CPB / 2;           // 217
    localparam time CLK_PERIOD = 20ns;

    logic clk = 1'b0;
    logic rst = 1'b1;
    logic rx_line = 1'b1;
    logic rx_sync;
    logic [7:0] rx_data;
    logic rx_valid;

    int valid_frames = 0;
    int rejects = 0;
    logic expecting_valid = 1'b0;
    logic [7:0] expected_byte = 8'h00;

    always #(CLK_PERIOD/2) clk = ~clk;

    rx_synchronizer u_rx_synchronizer (
        .clk(clk), .rst(rst), .rx(rx_line), .rx_sync(rx_sync)
    );
    uart_rx #(.CLKS_PER_BIT(CPB)) u_uart_rx (
        .clk(clk), .rst(rst), .rx_sync(rx_sync),
        .rx_data(rx_data), .rx_valid(rx_valid)
    );

    // One sample per clock, just after DUT nonblocking assignments settle.
    always @(posedge clk) begin
        #1ps;
        if (!rst && rx_valid === 1'b1) begin
            if (!expecting_valid)
                $fatal(1, "Unexpected rx_valid pulse: data=%02h", rx_data);
            if (rx_data !== expected_byte)
                $fatal(1, "Wrong byte: expected %02h, received %02h",
                       expected_byte, rx_data);
            valid_frames++;
            expecting_valid = 1'b0;
            $display("PASS: independent 8N1 frame %02h", rx_data);
        end
    end

    // Each drive_bit holds a value for precisely CPB clock periods.
    // All external transitions occur on negative clock edges.
    task automatic drive_bit(input logic level);
        @(negedge clk);
        rx_line = level;
        repeat (CPB - 1) @(negedge clk);
    endtask

    task automatic send_frame(input logic [7:0] data,
                              input logic stop_level);
        drive_bit(1'b0);
        for (int i = 0; i < 8; i++)
            drive_bit(data[i]);
        drive_bit(stop_level);
        @(negedge clk);
        rx_line = 1'b1;
    endtask

    task automatic send_good(input logic [7:0] data);
        int before_count;
        before_count = valid_frames;
        expected_byte = data;
        expecting_valid = 1'b1;
        send_frame(data, 1'b1);
        repeat (5) @(negedge clk);
        #1ps;
        if (valid_frames != before_count + 1 || expecting_valid)
            $fatal(1, "Valid frame %02h did not produce exactly one rx_valid", data);
    endtask

    initial begin
        #5ms;
        $fatal(1, "TIMEOUT in independent RX regression");
    end

    initial begin : tests
        int prior_count;
        logic [7:0] prior_data;

        repeat (5) @(negedge clk);
        rst = 1'b0;
        repeat (CPB) @(negedge clk);

        // 1: Valid byte with many transitions.
        send_good(8'h55);

        // 2: LOW lasts only 40 clocks (< 217 midpoint), then HIGH.
        prior_count = valid_frames;
        prior_data = rx_data;
        @(negedge clk);
        rx_line = 1'b0;
        repeat (40) @(negedge clk);
        rx_line = 1'b1;
        repeat (CPB) @(negedge clk);
        #1ps;
        if (valid_frames != prior_count || rx_valid !== 1'b0 ||
            u_uart_rx.state !== 2'b00 || rx_data !== prior_data)
            $fatal(1, "False start not rejected or RX not idle");
        rejects++;
        $display("PASS: 40-clock false start rejected; RX returned IDLE");

        // 3: Correct start and payload, but invalid LOW STOP bit.
        prior_count = valid_frames;
        prior_data = rx_data;
        send_frame(8'h53, 1'b0);
        repeat (CPB) @(negedge clk);
        #1ps;
        if (valid_frames != prior_count || rx_valid !== 1'b0 ||
            u_uart_rx.state !== 2'b00 || rx_data !== prior_data)
            $fatal(1, "Invalid STOP incorrectly published RX data");
        rejects++;
        $display("PASS: invalid STOP bit rejected (no rx_valid)");

        // 4: Recovery after rejected traffic.
        send_good(8'hA6);

        $display("RX INDEPENDENT SUMMARY: %0d valid frames passed, %0d rejection tests passed",
                 valid_frames, rejects);
        $finish;
    end
endmodule
