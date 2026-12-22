// SPDX-FileCopyrightText: 2026 MrAbhi19
// SPDX-License-Identifier: CERN-OHL-W-2.0
//
// @file tb_ram.v
// @brief Self-checking testbench for the single-port RAM
// @note This testbench was developed with the assistance of AI tools.
//       File initialization (g_INIT_FILE) is not covered.
//===============================================================================

`timescale 1ns/1ps

module tb_ram_unit #(
    parameter REG_IN      = 0,
    parameter REG_OUT     = 1,
    parameter WRITE_FIRST = 1
)(
    output reg done
);
    localparam N = 10;
    localparam W = 8;
    localparam [W-1:0] INIT = 8'hA5;

    reg                  clk = 0;
    reg                  reset, we;
    reg  [$clog2(N)-1:0] addr;
    reg  [W-1:0]         data;
    wire [W-1:0]         q;

    ram #(
        .g_N_WORDS(N), .g_DATA_WIDTH(W), .g_REGISTER_IN(REG_IN),
        .g_REGISTER_OUT(REG_OUT), .g_INIT_WORD(INIT), .g_WRITE_FIRST(WRITE_FIRST)
    ) dut (
        .clk_i(clk), .reset_i(reset), .addr_i(addr), .we_i(we), .data_i(data), .q_o(q)
    );

    always #5 clk = ~clk;

    // Reference model
    reg [W-1:0] mem [0:N-1];
    reg                  prev_we;    // inputs sampled at the previous edge
    reg  [$clog2(N)-1:0] prev_addr;
    reg  [W-1:0]         prev_data;
    integer cycle = 0;

    task check(input [W-1:0] expected);
        begin
            if (q !== expected) begin
                $display("ERROR REG_IN=%0d REG_OUT=%0d WRITE_FIRST=%0d cycle %0d: q = %h, expected %h",
                         REG_IN, REG_OUT, WRITE_FIRST, cycle, q, expected);
                $fatal(1);
            end
        end
    endtask

    task step(input rst, input wr, input [$clog2(N)-1:0] a, input [W-1:0] d);
        reg                  eff_we;
        reg  [$clog2(N)-1:0] eff_addr;
        reg  [W-1:0]         eff_data, exp_q;
        begin
            @(negedge clk);
            reset = rst; we = wr; addr = a; data = d;

            // inputs the memory acts on at the coming edge
            eff_we   = REG_IN ? prev_we   : wr;
            eff_addr = REG_IN ? prev_addr : a;
            eff_data = REG_IN ? prev_data : d;

            // asynchronous read: output is valid before the edge
            #1;
            if (!REG_OUT)
                check((WRITE_FIRST && eff_we) ? eff_data : mem[eff_addr]);

            if (rst)                          exp_q = 0;
            else if (WRITE_FIRST && eff_we)   exp_q = eff_data;
            else                              exp_q = mem[eff_addr];

            @(posedge clk);
            if (eff_we) mem[eff_addr] = eff_data;  // reset does not block writes
            prev_we = wr; prev_addr = a; prev_data = d;
            cycle = cycle + 1;

            #1;
            if (REG_OUT) check(exp_q);
            else         check((WRITE_FIRST && wr) ? d : mem[a]);
        end
    endtask

    integer i;

    initial begin
        done = 0;
        for (i = 0; i < N; i = i + 1) mem[i] = INIT;

        // assign after time 0 so the DUT's always @(*) blocks see a change
        #1;
        reset = 1; we = 0; addr = 0; data = 0;
        repeat (3) @(posedge clk);
        prev_we = 0; prev_addr = 0; prev_data = 0;

        for (i = 0; i < N; i = i + 1) step(0, 0, i, 0);          // initial contents
        for (i = 0; i < N; i = i + 1) step(0, 1, i, 8'h10 + i);  // write all
        for (i = 0; i < N; i = i + 1) step(0, 0, i, 0);          // read back

        // overwrite and read the same address
        step(0, 1, 3, 8'h5A);
        step(0, 1, 3, 8'hC3);
        step(0, 0, 3, 0);
        step(0, 0, 3, 0);

        // reset clears the registered output, not the memory
        step(1, 0, 3, 0);
        step(1, 1, 4, 8'h77);
        step(0, 0, 4, 0);
        step(0, 0, 4, 0);

        // random traffic with occasional reset
        for (i = 0; i < 2000; i = i + 1)
            step(($urandom % 20) == 0, $urandom % 2, $urandom % N, $urandom);

        done = 1;
    end
endmodule

module tb_ram;
    wire [7:0] done;

    genvar c;
    generate
        for (c = 0; c < 8; c = c + 1) begin : cfg
            tb_ram_unit #(
                .REG_IN((c >> 2) & 1), .REG_OUT((c >> 1) & 1), .WRITE_FIRST(c & 1)
            ) u (.done(done[c]));
        end
    endgenerate

    initial begin
        wait (&done);
        $display("TEST PASSED: ram, 8 configurations");
        $finish;
    end

    initial begin
        #1000000;
        $display("ERROR: timeout");
        $fatal(1);
    end
endmodule
