// SPDX-FileCopyrightText: 2026 MrAbhi19
// SPDX-License-Identifier: CERN-OHL-W-2.0
//
// @file tb_fifo.v
// @brief Self-checking testbench for the FIFO (equal input/output width)
// @note This testbench was developed with the assistance of AI tools.
//       Width conversion (gearbox) is not covered.
//===============================================================================

`timescale 1ns/1ps

module tb_fifo_unit #(
    parameter N    = 4,
    parameter FWFT = 0
)(
    output reg done
);
    localparam W = 8;

    reg                 clk = 0;
    reg                 reset = 1;
    reg                 wrreq = 0;
    reg                 rdreq = 0;
    reg  [W-1:0]        data = 0;
    wire [W-1:0]        q;
    wire [$clog2(N):0]  usedw;
    wire                empty, full;

    fifo #(
        .g_NUM_WORDS(N), .g_INPUT_WIDTH(W), .g_OUTPUT_WIDTH(W), .g_ENABLE_FWFT(FWFT)
    ) dut (
        .clk_i(clk), .reset_i(reset), .data_i(data), .wrreq_i(wrreq), .rdreq_i(rdreq),
        .q_o(q), .usedw_o(usedw), .empty_o(empty), .full_o(full)
    );

    always #5 clk = ~clk;

    // Reference model
    reg [W-1:0] mem [0:N-1];  // words held in FIFO memory
    integer head, tail, count;
    reg         out_valid;    // FWFT: a word is in the output register
    reg         q_known;      // q has been loaded at least once
    reg [W-1:0] exp_q;
    integer     cycle = 0;

    task model_reset;
        begin
            head = 0; tail = 0; count = 0;
            out_valid = 0; q_known = 0;
        end
    endtask

    task check;
        reg exp_empty, exp_full;
        begin
            exp_empty = FWFT ? !out_valid : (count == 0);
            exp_full  = (count == N);
            if (empty !== exp_empty || full !== exp_full || usedw !== count) begin
                $display("ERROR N=%0d FWFT=%0d cycle %0d: empty/full/usedw = %b/%b/%0d, expected %b/%b/%0d",
                         N, FWFT, cycle, empty, full, usedw, exp_empty, exp_full, count);
                $fatal(1);
            end
            if ((FWFT ? out_valid : q_known) && q !== exp_q) begin
                $display("ERROR N=%0d FWFT=%0d cycle %0d: q = %h, expected %h",
                         N, FWFT, cycle, q, exp_q);
                $fatal(1);
            end
        end
    endtask

    // Drive one clock cycle, update the model, then compare
    task step(input wr, input rd);
        reg do_wr, do_rd, consume;
        begin
            @(negedge clk);
            wrreq = wr; rdreq = rd; data = $urandom;
            do_wr   = wr && (count < N);
            consume = FWFT && out_valid && rd;
            if (FWFT) do_rd = (!out_valid || consume) && (count > 0 || wr);
            else      do_rd = rd && (count > 0);
            @(posedge clk);
            // push before pop, so an empty FWFT FIFO passes the new word through
            if (do_wr) begin
                mem[tail] = data; tail = (tail + 1) % N; count = count + 1;
            end
            if (do_rd) begin
                exp_q = mem[head]; head = (head + 1) % N; count = count - 1;
                q_known = 1; out_valid = 1;
            end else if (consume) begin
                out_valid = 0;
            end
            cycle = cycle + 1;
            #1 check;
        end
    endtask

    task do_reset;
        begin
            @(negedge clk);
            reset = 1; wrreq = 0; rdreq = 0;
            repeat (2) @(posedge clk);
            model_reset;
            #1 check;
            @(negedge clk);
            reset = 0;
        end
    endtask

    integer i, phase, p_wr, p_rd;

    initial begin
        done = 0;
        model_reset;
        do_reset;

        for (i = 0; i < N + 3; i = i + 1) step(1, 0);  // fill and overflow
        for (i = 0; i < 4; i = i + 1)     step(1, 1);  // read + write while full
        for (i = 0; i < N + 4; i = i + 1) step(0, 1);  // drain and underflow
        for (i = 0; i < 3 * N; i = i + 1) step(1, 1);  // streaming from empty

        do_reset;                                       // reset in mid-operation
        step(1, 0); step(1, 0);
        do_reset;

        // random traffic: write-heavy, read-heavy, balanced
        for (phase = 0; phase < 3; phase = phase + 1) begin
            p_wr = (phase == 1) ? 30 : 80;
            p_rd = (phase == 0) ? 30 : 80;
            for (i = 0; i < 1000; i = i + 1)
                step(($urandom % 100) < p_wr, ($urandom % 100) < p_rd);
        end

        done = 1;
    end
endmodule

module tb_fifo;
    wire [3:0] done;

    tb_fifo_unit #(.N(4), .FWFT(0)) u0 (.done(done[0]));
    tb_fifo_unit #(.N(5), .FWFT(0)) u1 (.done(done[1]));
    tb_fifo_unit #(.N(4), .FWFT(1)) u2 (.done(done[2]));
    tb_fifo_unit #(.N(5), .FWFT(1)) u3 (.done(done[3]));

    initial begin
        wait (&done);
        $display("TEST PASSED: fifo, 4 configurations");
        $finish;
    end

    initial begin
        #1000000;
        $display("ERROR: timeout");
        $fatal(1);
    end
endmodule
