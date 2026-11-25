// Blind reference-clock probe for the HamGeek RK-XCKU5P-F.
// Counts every GTY MGTREFCLK input (quads 224..227, REFCLK0/1) with a free-running
// 48-bit counter and exposes them through a BSCANE2 USER4 data register.
// The host reads it twice with a known wall-clock gap to get the frequencies.
`timescale 1ns/1ps
module refclk_probe (
    input  wire [7:0] refclk_p,   // {227.1,227.0,226.1,226.0,225.1,225.0,224.1,224.0}
    input  wire [7:0] refclk_n
);
    localparam W = 48;
    localparam N = 8;
    localparam [31:0] MAGIC = 32'hC1C0_5EED;

    // ---- JTAG (USER4) ----
    wire tck, tdi, sel, capture, shift, drck, reset, runtest, update, tms;
    reg  tdo_r;
    BSCANE2 #(.JTAG_CHAIN(4)) u_bscan (
        .CAPTURE(capture), .DRCK(drck), .RESET(reset), .RUNTEST(runtest),
        .SEL(sel), .SHIFT(shift), .TCK(tck), .TDI(tdi), .TMS(tms),
        .UPDATE(update), .TDO(tdo_r)
    );

    // ---- refclk counters (gray-coded for safe sampling in the TCK domain) ----
    wire [N*W-1:0] gray_all;
    genvar i;
    generate for (i = 0; i < N; i = i + 1) begin : g_ref
        wire refclk_odiv2, refclk_o, clk;
        IBUFDS_GTE4 #(.REFCLK_EN_TX_PATH(1'b0), .REFCLK_HROW_CK_SEL(2'b00), .REFCLK_ICNTL_RX(2'b00))
            u_ibuf (.I(refclk_p[i]), .IB(refclk_n[i]), .CEB(1'b0), .O(refclk_o), .ODIV2(refclk_odiv2));
        BUFG_GT u_bufg (.I(refclk_odiv2), .CE(1'b1), .CEMASK(1'b0), .CLR(1'b0), .CLRMASK(1'b0),
                        .DIV(3'd0), .O(clk));
        reg [W-1:0] bin = {W{1'b0}};
        (* DONT_TOUCH = "TRUE" *) reg [W-1:0] gray = {W{1'b0}};
        always @(posedge clk) begin
            bin  <= bin + 1'b1;
            gray <= bin ^ (bin >> 1);
        end
        assign gray_all[i*W +: W] = gray;
    end endgenerate

    // ---- synchronise into TCK and decode ----
    (* ASYNC_REG = "TRUE" *) reg [N*W-1:0] s1, s2;
    always @(posedge tck) begin
        s1 <= gray_all;
        s2 <= s1;
    end
    function [W-1:0] g2b(input [W-1:0] g);
        integer k;
        begin
            g2b[W-1] = g[W-1];
            for (k = W-2; k >= 0; k = k - 1) g2b[k] = g2b[k+1] ^ g[k];
        end
    endfunction
    wire [N*W-1:0] bin_all;
    generate for (i = 0; i < N; i = i + 1) begin : g_dec
        assign bin_all[i*W +: W] = g2b(s2[i*W +: W]);
    end endgenerate

    // ---- data register: LSB first = MAGIC, then counter 0..7 ----
    localparam L = 32 + N*W;
    reg [L-1:0] sr;
    always @(posedge tck) begin
        if (sel && capture)    sr <= {bin_all, MAGIC};
        else if (sel && shift) sr <= {tdi, sr[L-1:1]};
    end
    always @(negedge tck) tdo_r <= sr[0];
endmodule
