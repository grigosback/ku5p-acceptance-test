`default_nettype none
`timescale 1ns / 1ps
// HamGeek RK-XCKU5P-F: blind PRBS31 test of all 16 GTY lanes (quads 224..227).
// Free IP only (GT Wizard); control and readout over JTAG (BSCANE2 USER4), so no
// board pins other than the transceivers are needed.
//
//   Refclk: MGTREFCLK0_225 (V7/V6), 156.25 MHz -- the only live GTY refclk on the
//           board without PCIe/FMC attached (measured with fpga/refclk_probe).
//           Shared to the other quads over the north/south refclk routing.
//   Free-running clock: the same refclk via ODIV2 (/2 = 78.125 MHz).
//   Each lane: built-in PRBS31 generator on TX, built-in checker on RX,
//   per-lane RX polarity, per-lane error injection, optional loopback mode.
//
// JTAG data register (USER4), LSB first:
//   [31:0]    magic 0x9B75_0016
//   [127:32]  ctrl echo
//   per quad q (40 bits each, 4x): {injected[31:0], qflags[7:0]}
//   per lane l (88 bits each, 16x): {err_cycles[31:0], locked_cycles[47:0], lflags[7:0]}
// ctrl (written by shifting L bits; the last CW land in ctrl if key == 0xA5):
//   [0] reset_all  [1] clear  [2] snap toggle  [3] inject toggle
//   [6:4] loopback (000 normal, 010 near-end PMA, 001 near-end PCS)
//   [7] RX LPM enable (0 = DFE)
//   [23:8] rx polarity per lane   [39:24] inject lane mask
//   [44:40] TXDIFFCTRL  [49:45] TXPOSTCURSOR  [54:50] TXPRECURSOR  (all lanes)
//   [95:88] key 0xA5
module gty_prbs_top (
    input  wire        refclk_p,
    input  wire        refclk_n,
    input  wire [15:0] gty_rx_p,
    input  wire [15:0] gty_rx_n,
    output wire [15:0] gty_tx_p,
    output wire [15:0] gty_tx_n
);
    localparam [3:0]  PRBS31 = 4'b0101;
    localparam [31:0] MAGIC  = 32'h9B75_0016;
    localparam        CW     = 96;
    localparam        L      = 32 + CW + 4*40 + 16*88;   // 1696
    // power-up defaults: TXDIFFCTRL 0x18 (wizard default), no emphasis, DFE
    localparam [CW-1:0] CTRL_INIT = 96'd0 | (96'h18 << 40);

    // ------------------------------------------------------------------ clocks
    wire refclk, refclk_div2, freerun;
    IBUFDS_GTE4 #(
        .REFCLK_EN_TX_PATH  (1'b0),
        .REFCLK_HROW_CK_SEL (2'b01),   // ODIV2 = O / 2
        .REFCLK_ICNTL_RX    (2'b00)
    ) u_refclk_buf (
        .I(refclk_p), .IB(refclk_n), .CEB(1'b0), .O(refclk), .ODIV2(refclk_div2)
    );
    BUFG_GT u_freerun_buf (
        .I(refclk_div2), .CE(1'b1), .CEMASK(1'b0), .CLR(1'b0), .CLRMASK(1'b0),
        .DIV(3'd0), .O(freerun)
    );

    // ------------------------------------------------------------------ JTAG
    wire tck, tdi, sel, capture, shift, update;
    reg  tdo_r;
    BSCANE2 #(.JTAG_CHAIN(4)) u_bscan (
        .CAPTURE(capture), .DRCK(), .RESET(), .RUNTEST(), .SEL(sel), .SHIFT(shift),
        .TCK(tck), .TDI(tdi), .TMS(), .UPDATE(update), .TDO(tdo_r)
    );

    reg  [CW-1:0] ctrl = CTRL_INIT;
    wire [L-1:0]  dr_capture;
    reg  [L-1:0]  sr;
    always @(posedge tck) begin
        if (sel && capture)    sr <= dr_capture;
        else if (sel && shift) sr <= {tdi, sr[L-1:1]};
        if (sel && update && sr[L-1 -: 8] == 8'hA5) ctrl <= sr[L-1 -: CW];
    end
    always @(negedge tck) tdo_r <= sr[0];

    // reset_all into the free-running domain
    wire reset_all;
    cdc_sync #(.WIDTH(1)) u_sync_rst (.clk(freerun), .d(ctrl[0]), .q(reset_all));

    // ------------------------------------------------------------------ quads
    wire [4*40-1:0]  quad_fields;
    wire [16*88-1:0] lane_fields;

    genvar q;
    generate for (q = 0; q < 4; q = q + 1) begin : g_quad
        wire tx_usrclk2, rx_usrclk2, tx_active, rx_active;
        wire tx_done, rx_done, cdr_stable;
        wire [3:0] powergood, txpmaresetdone, rxpmaresetdone, cdrlock;
        wire [3:0] prbserr, prbslocked, forceerr;
        wire [3:0] rxpol_rx;
        wire [2:0] lb_rx;
        wire       clear_rx, snap_tog_rx, clear_tx, inject_tog_tx;
        wire [3:0] inject_mask_tx;

        wire       lpmen_rx;
        wire [14:0] txeq_rx;   // {pre, post, diff}
        cdc_sync #(.WIDTH(25)) u_sync_rx (
            .clk(rx_usrclk2), .d({ctrl[54:40], ctrl[7], ctrl[6:4], ctrl[8+4*q +: 4], ctrl[2], ctrl[1]}),
            .q({txeq_rx, lpmen_rx, lb_rx, rxpol_rx, snap_tog_rx, clear_rx}));
        cdc_sync #(.WIDTH(6)) u_sync_tx (
            .clk(tx_usrclk2), .d({ctrl[24+4*q +: 4], ctrl[3], ctrl[1]}),
            .q({inject_mask_tx, inject_tog_tx, clear_tx}));

        // quads 224/226/227 take the refclk from 225 over the shared refclk routing
        if (q == 0) begin : g_ip
            gt_q224 u_gt (
                .gtwiz_userclk_tx_reset_in(~&txpmaresetdone), .gtwiz_userclk_tx_srcclk_out(),
                .gtwiz_userclk_tx_usrclk_out(), .gtwiz_userclk_tx_usrclk2_out(tx_usrclk2),
                .gtwiz_userclk_tx_active_out(tx_active),
                .gtwiz_userclk_rx_reset_in(~&rxpmaresetdone), .gtwiz_userclk_rx_srcclk_out(),
                .gtwiz_userclk_rx_usrclk_out(), .gtwiz_userclk_rx_usrclk2_out(rx_usrclk2),
                .gtwiz_userclk_rx_active_out(rx_active),
                .gtwiz_reset_clk_freerun_in(freerun), .gtwiz_reset_all_in(reset_all),
                .gtwiz_reset_tx_pll_and_datapath_in(1'b0), .gtwiz_reset_tx_datapath_in(1'b0),
                .gtwiz_reset_rx_pll_and_datapath_in(1'b0), .gtwiz_reset_rx_datapath_in(1'b0),
                .gtwiz_reset_rx_cdr_stable_out(cdr_stable), .gtwiz_reset_tx_done_out(tx_done),
                .gtwiz_reset_rx_done_out(rx_done),
                .gtwiz_userdata_tx_in(512'd0), .gtwiz_userdata_rx_out(),
                .gtrefclk00_in(refclk), .qpll0outclk_out(), .qpll0outrefclk_out(),
                .drpaddr_in(40'd0), .drpclk_in({4{freerun}}), .drpdi_in(64'd0), .drpen_in(4'd0),
                .drpwe_in(4'd0), .drpdo_out(), .drprdy_out(), .eyescanreset_in(4'd0),
                .gtyrxn_in(gty_rx_n[4*q +: 4]), .gtyrxp_in(gty_rx_p[4*q +: 4]),
                .loopback_in({4{lb_rx}}), .rxpolarity_in(rxpol_rx), .txpolarity_in(4'd0),
                .txdiffctrl_in({4{txeq_rx[4:0]}}), .txpostcursor_in({4{txeq_rx[9:5]}}),
                .txprecursor_in({4{txeq_rx[14:10]}}), .rxlpmen_in({4{lpmen_rx}}),
                .rxprbscntreset_in({4{clear_rx}}), .rxprbssel_in({4{PRBS31}}),
                .txprbsforceerr_in(forceerr), .txprbssel_in({4{PRBS31}}),
                .gtpowergood_out(powergood), .gtytxn_out(gty_tx_n[4*q +: 4]),
                .gtytxp_out(gty_tx_p[4*q +: 4]), .rxcdrlock_out(cdrlock),
                .rxpmaresetdone_out(rxpmaresetdone), .rxprbserr_out(prbserr),
                .rxprbslocked_out(prbslocked), .txpmaresetdone_out(txpmaresetdone));
        end else if (q == 1) begin : g_ip
            gt_q225 u_gt (
                .gtwiz_userclk_tx_reset_in(~&txpmaresetdone), .gtwiz_userclk_tx_srcclk_out(),
                .gtwiz_userclk_tx_usrclk_out(), .gtwiz_userclk_tx_usrclk2_out(tx_usrclk2),
                .gtwiz_userclk_tx_active_out(tx_active),
                .gtwiz_userclk_rx_reset_in(~&rxpmaresetdone), .gtwiz_userclk_rx_srcclk_out(),
                .gtwiz_userclk_rx_usrclk_out(), .gtwiz_userclk_rx_usrclk2_out(rx_usrclk2),
                .gtwiz_userclk_rx_active_out(rx_active),
                .gtwiz_reset_clk_freerun_in(freerun), .gtwiz_reset_all_in(reset_all),
                .gtwiz_reset_tx_pll_and_datapath_in(1'b0), .gtwiz_reset_tx_datapath_in(1'b0),
                .gtwiz_reset_rx_pll_and_datapath_in(1'b0), .gtwiz_reset_rx_datapath_in(1'b0),
                .gtwiz_reset_rx_cdr_stable_out(cdr_stable), .gtwiz_reset_tx_done_out(tx_done),
                .gtwiz_reset_rx_done_out(rx_done),
                .gtwiz_userdata_tx_in(512'd0), .gtwiz_userdata_rx_out(),
                .gtrefclk00_in(refclk), .qpll0outclk_out(), .qpll0outrefclk_out(),
                .drpaddr_in(40'd0), .drpclk_in({4{freerun}}), .drpdi_in(64'd0), .drpen_in(4'd0),
                .drpwe_in(4'd0), .drpdo_out(), .drprdy_out(), .eyescanreset_in(4'd0),
                .gtyrxn_in(gty_rx_n[4*q +: 4]), .gtyrxp_in(gty_rx_p[4*q +: 4]),
                .loopback_in({4{lb_rx}}), .rxpolarity_in(rxpol_rx), .txpolarity_in(4'd0),
                .txdiffctrl_in({4{txeq_rx[4:0]}}), .txpostcursor_in({4{txeq_rx[9:5]}}),
                .txprecursor_in({4{txeq_rx[14:10]}}), .rxlpmen_in({4{lpmen_rx}}),
                .rxprbscntreset_in({4{clear_rx}}), .rxprbssel_in({4{PRBS31}}),
                .txprbsforceerr_in(forceerr), .txprbssel_in({4{PRBS31}}),
                .gtpowergood_out(powergood), .gtytxn_out(gty_tx_n[4*q +: 4]),
                .gtytxp_out(gty_tx_p[4*q +: 4]), .rxcdrlock_out(cdrlock),
                .rxpmaresetdone_out(rxpmaresetdone), .rxprbserr_out(prbserr),
                .rxprbslocked_out(prbslocked), .txpmaresetdone_out(txpmaresetdone));
        end else if (q == 2) begin : g_ip
            gt_q226 u_gt (
                .gtwiz_userclk_tx_reset_in(~&txpmaresetdone), .gtwiz_userclk_tx_srcclk_out(),
                .gtwiz_userclk_tx_usrclk_out(), .gtwiz_userclk_tx_usrclk2_out(tx_usrclk2),
                .gtwiz_userclk_tx_active_out(tx_active),
                .gtwiz_userclk_rx_reset_in(~&rxpmaresetdone), .gtwiz_userclk_rx_srcclk_out(),
                .gtwiz_userclk_rx_usrclk_out(), .gtwiz_userclk_rx_usrclk2_out(rx_usrclk2),
                .gtwiz_userclk_rx_active_out(rx_active),
                .gtwiz_reset_clk_freerun_in(freerun), .gtwiz_reset_all_in(reset_all),
                .gtwiz_reset_tx_pll_and_datapath_in(1'b0), .gtwiz_reset_tx_datapath_in(1'b0),
                .gtwiz_reset_rx_pll_and_datapath_in(1'b0), .gtwiz_reset_rx_datapath_in(1'b0),
                .gtwiz_reset_rx_cdr_stable_out(cdr_stable), .gtwiz_reset_tx_done_out(tx_done),
                .gtwiz_reset_rx_done_out(rx_done),
                .gtwiz_userdata_tx_in(512'd0), .gtwiz_userdata_rx_out(),
                .gtrefclk00_in(refclk), .qpll0outclk_out(), .qpll0outrefclk_out(),
                .drpaddr_in(40'd0), .drpclk_in({4{freerun}}), .drpdi_in(64'd0), .drpen_in(4'd0),
                .drpwe_in(4'd0), .drpdo_out(), .drprdy_out(), .eyescanreset_in(4'd0),
                .gtyrxn_in(gty_rx_n[4*q +: 4]), .gtyrxp_in(gty_rx_p[4*q +: 4]),
                .loopback_in({4{lb_rx}}), .rxpolarity_in(rxpol_rx), .txpolarity_in(4'd0),
                .txdiffctrl_in({4{txeq_rx[4:0]}}), .txpostcursor_in({4{txeq_rx[9:5]}}),
                .txprecursor_in({4{txeq_rx[14:10]}}), .rxlpmen_in({4{lpmen_rx}}),
                .rxprbscntreset_in({4{clear_rx}}), .rxprbssel_in({4{PRBS31}}),
                .txprbsforceerr_in(forceerr), .txprbssel_in({4{PRBS31}}),
                .gtpowergood_out(powergood), .gtytxn_out(gty_tx_n[4*q +: 4]),
                .gtytxp_out(gty_tx_p[4*q +: 4]), .rxcdrlock_out(cdrlock),
                .rxpmaresetdone_out(rxpmaresetdone), .rxprbserr_out(prbserr),
                .rxprbslocked_out(prbslocked), .txpmaresetdone_out(txpmaresetdone));
        end else begin : g_ip
            gt_q227 u_gt (
                .gtwiz_userclk_tx_reset_in(~&txpmaresetdone), .gtwiz_userclk_tx_srcclk_out(),
                .gtwiz_userclk_tx_usrclk_out(), .gtwiz_userclk_tx_usrclk2_out(tx_usrclk2),
                .gtwiz_userclk_tx_active_out(tx_active),
                .gtwiz_userclk_rx_reset_in(~&rxpmaresetdone), .gtwiz_userclk_rx_srcclk_out(),
                .gtwiz_userclk_rx_usrclk_out(), .gtwiz_userclk_rx_usrclk2_out(rx_usrclk2),
                .gtwiz_userclk_rx_active_out(rx_active),
                .gtwiz_reset_clk_freerun_in(freerun), .gtwiz_reset_all_in(reset_all),
                .gtwiz_reset_tx_pll_and_datapath_in(1'b0), .gtwiz_reset_tx_datapath_in(1'b0),
                .gtwiz_reset_rx_pll_and_datapath_in(1'b0), .gtwiz_reset_rx_datapath_in(1'b0),
                .gtwiz_reset_rx_cdr_stable_out(cdr_stable), .gtwiz_reset_tx_done_out(tx_done),
                .gtwiz_reset_rx_done_out(rx_done),
                .gtwiz_userdata_tx_in(512'd0), .gtwiz_userdata_rx_out(),
                .gtrefclk00_in(refclk), .qpll0outclk_out(), .qpll0outrefclk_out(),
                .drpaddr_in(40'd0), .drpclk_in({4{freerun}}), .drpdi_in(64'd0), .drpen_in(4'd0),
                .drpwe_in(4'd0), .drpdo_out(), .drprdy_out(), .eyescanreset_in(4'd0),
                .gtyrxn_in(gty_rx_n[4*q +: 4]), .gtyrxp_in(gty_rx_p[4*q +: 4]),
                .loopback_in({4{lb_rx}}), .rxpolarity_in(rxpol_rx), .txpolarity_in(4'd0),
                .txdiffctrl_in({4{txeq_rx[4:0]}}), .txpostcursor_in({4{txeq_rx[9:5]}}),
                .txprecursor_in({4{txeq_rx[14:10]}}), .rxlpmen_in({4{lpmen_rx}}),
                .rxprbscntreset_in({4{clear_rx}}), .rxprbssel_in({4{PRBS31}}),
                .txprbsforceerr_in(forceerr), .txprbssel_in({4{PRBS31}}),
                .gtpowergood_out(powergood), .gtytxn_out(gty_tx_n[4*q +: 4]),
                .gtytxp_out(gty_tx_p[4*q +: 4]), .rxcdrlock_out(cdrlock),
                .rxpmaresetdone_out(rxpmaresetdone), .rxprbserr_out(prbserr),
                .rxprbslocked_out(prbslocked), .txpmaresetdone_out(txpmaresetdone));
        end

        // ---- TX: error injection on the masked lanes
        reg        inject_tog_d = 1'b0;
        reg        force_pulse  = 1'b0;
        reg [31:0] injected     = 32'd0;
        always @(posedge tx_usrclk2) begin
            inject_tog_d <= inject_tog_tx;
            force_pulse  <= inject_tog_tx ^ inject_tog_d;
            if (clear_tx)         injected <= 32'd0;
            else if (force_pulse) injected <= injected + 1'b1;
        end
        assign forceerr = {4{force_pulse}} & inject_mask_tx;

        // ---- RX: per-lane counters + snapshot
        reg snap_tog_d = 1'b0;
        reg [31:0] snap_injected = 32'd0;
        always @(posedge rx_usrclk2) begin
            snap_tog_d <= snap_tog_rx;
            if (snap_tog_rx ^ snap_tog_d) snap_injected <= injected;  // quasi-static
        end

        wire [7:0] qflags_sync;
        cdc_sync #(.WIDTH(5)) u_sync_qflags (
            .clk(tck), .d({cdr_stable, rx_done, tx_done, rx_active, tx_active}),
            .q(qflags_sync[4:0]));
        assign qflags_sync[7:5] = 3'd0;
        assign quad_fields[q*40 +: 40] = {snap_injected, qflags_sync};

        genvar l;
        for (l = 0; l < 4; l = l + 1) begin : g_lane
            reg [47:0] locked_cycles = 48'd0;
            reg [31:0] err_cycles    = 32'd0;
            reg        err_seen      = 1'b0;
            reg [47:0] snap_locked   = 48'd0;
            reg [31:0] snap_errs     = 32'd0;
            always @(posedge rx_usrclk2) begin
                if (clear_rx) begin
                    locked_cycles <= 48'd0;
                    err_cycles    <= 32'd0;
                    err_seen      <= 1'b0;
                end else if (prbslocked[l]) begin
                    locked_cycles <= locked_cycles + 1'b1;
                    if (prbserr[l]) begin
                        err_cycles <= err_cycles + 1'b1;
                        err_seen   <= 1'b1;
                    end
                end
                if (snap_tog_rx ^ snap_tog_d) begin
                    snap_locked <= locked_cycles;
                    snap_errs   <= err_cycles;
                end
            end
            wire [5:0] lflags_sync;
            cdc_sync #(.WIDTH(6)) u_sync_lflags (
                .clk(tck),
                .d({err_seen, prbslocked[l], cdrlock[l], rxpmaresetdone[l], txpmaresetdone[l], powergood[l]}),
                .q(lflags_sync));
            assign lane_fields[(4*q+l)*88 +: 88] = {snap_errs, snap_locked, 2'b00, lflags_sync};
        end
    end endgenerate

    assign dr_capture = {lane_fields, quad_fields, ctrl, MAGIC};
endmodule
`default_nettype wire
