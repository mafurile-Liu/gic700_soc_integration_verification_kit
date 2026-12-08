`ifndef CPU_ECT_DSU_SNAPSHOT_TEST_SV
`define CPU_ECT_DSU_SNAPSHOT_TEST_SV

//----------------------------------------------------------------------
// System CTI output triggers 21..26 -> DSU PMU snapshot handshakes.
//
// Channel n is mapped to output trigger 21+n and the corresponding
// cluster<n> DSU PMUSNAPSHOTREQ/PMUSNAPSHOTACK pair.
//----------------------------------------------------------------------
class cpu_ect_dsu_snapshot_test extends cpu_ect_base_test;
    `uvm_component_utils(cpu_ect_dsu_snapshot_test)

    localparam bit [31:0] CTI_BASE        = 32'h4BF0_2000;
    localparam bit [31:0] CTI_CONTROL     = 32'h000;
    localparam bit [31:0] CTI_OUTEN_BASE  = 32'h0A0;
    localparam bit [31:0] CTI_GATE        = 32'h140;
    localparam int unsigned N_CLST        = 6;
    localparam int unsigned FIRST_EVT_OUT  = 21;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task test_body();
        cpu_ect_pulse_sequence pulse_seq;
        int unsigned ch;
        int unsigned idx;

        aw_seen = 1;
        open_clusters_pwr();

        bakdoor_set_svt_mem();
        cluster_crg_init(6'b111111);
        //rvbar_init(6'b111111);
        cluster_crg_rst_init(6'b111111);
        wait(cpu_vif.debug_pwr_qacceptn[5:0] == 6'b111111);
        #0.5us;

        `uvm_info("cpu_ect_dsu_snapshot", "begin", UVM_LOW)

        ect_write32(CTI_BASE + CTI_CONTROL, 32'h0000_0000);
        for (ch = 0; ch < N_CLST; ch++) begin
            ect_write32(CTI_BASE + CTI_OUTEN_BASE + ((FIRST_EVT_OUT + ch) * 4),
                        (32'h1 << ch));
        end
        ect_write32(CTI_BASE + CTI_GATE, 32'h0000_003F);
        ect_write32(CTI_BASE + CTI_CONTROL, 32'h0000_0001);

        ect_expect32("CONTROL", CTI_BASE + CTI_CONTROL,
                     32'h0000_0001, 32'h0000_0001);
        ect_expect32("GATE", CTI_BASE + CTI_GATE,
                     32'h0000_003F, 32'h0000_003F);
        for (ch = 0; ch < N_CLST; ch++) begin
            ect_expect32($sformatf("OUTEN%0d", FIRST_EVT_OUT + ch),
                         CTI_BASE + CTI_OUTEN_BASE + ((FIRST_EVT_OUT + ch) * 4),
                         32'h0000_003F, (32'h1 << ch));
        end

        for (ch = 0; ch < N_CLST; ch++) begin
            agent.scoreboard.expect_event(
                .loc(CPU_ECT_ASYNC_CHIN_DRV), .index(ch),
                .expected_value(1'b1), .timeout_cycles(100));
            agent.scoreboard.expect_event(
                .loc(CPU_ECT_ASYNC_CHIN_DRV), .index(ch),
                .expected_value(1'b0), .timeout_cycles(200));

            agent.scoreboard.expect_event(
                .loc(CPU_ECT_ASYNC_CHIN), .index(ch),
                .expected_value(1'b1), .timeout_cycles(200));
            agent.scoreboard.expect_event(
                .loc(CPU_ECT_ASYNC_CHIN), .index(ch),
                .expected_value(1'b0), .timeout_cycles(200));

            agent.scoreboard.expect_event(
                .loc(CPU_ECT_CTI_CH_IN), .index(ch),
                .expected_value(1'b1), .timeout_cycles(200));
            agent.scoreboard.expect_event(
                .loc(CPU_ECT_CTI_CH_IN), .index(ch),
                .expected_value(1'b0), .timeout_cycles(200));

            agent.scoreboard.expect_event(
                .loc(CPU_ECT_CTI_EVT_OUT), .index(FIRST_EVT_OUT + ch),
                .expected_value(1'b1), .timeout_cycles(300));
            agent.scoreboard.expect_event(
                .loc(CPU_ECT_CTI_EVT_OUT), .index(FIRST_EVT_OUT + ch),
                .expected_value(1'b0), .timeout_cycles(500));

            agent.scoreboard.expect_event(
                .loc(CPU_ECT_CTI_EVT_OUT_DSU_ACK), .index(ch),
                .expected_value(1'b1), .timeout_cycles(300));
            agent.scoreboard.expect_event(
                .loc(CPU_ECT_CTI_EVT_OUT_DSU_ACK), .index(ch),
                .expected_value(1'b0), .timeout_cycles(500));

            for (idx = 0; idx < N_CLST; idx++) begin
                if (idx != ch) begin
                    agent.scoreboard.expect_no_event(
                        .loc(CPU_ECT_CTI_EVT_OUT),
                        .index(FIRST_EVT_OUT + idx),
                        .forbidden_value(1'b1), .timeout_cycles(300));
                    agent.scoreboard.expect_no_event(
                        .loc(CPU_ECT_CTI_EVT_OUT_DSU_ACK), .index(idx),
                        .forbidden_value(1'b1), .timeout_cycles(300));
                end
            end

            pulse_seq = cpu_ect_pulse_sequence::type_id::create("pulse_seq");
            if (!pulse_seq.randomize() with {
                    loc          == CPU_ECT_ASYNC_CHIN_DRV;
                    index        == ch;
                    value        == 1'b1;
                    pulse_cycles == 2;
                })
                `uvm_error("cpu_ect_dsu_snapshot", "pulse randomize failed")
            pulse_seq.start(agent.sequencer);

            repeat (300) @(posedge agent.cfg.vif.clk);
            `uvm_info("cpu_ect_dsu_snapshot",
                      $sformatf("channel%0d -> cluster%0d DSU snapshot completed",
                                ch, ch), UVM_MEDIUM)
        end

        `uvm_info("cpu_ect_dsu_snapshot", "done", UVM_LOW)
    endtask
endclass

`endif
