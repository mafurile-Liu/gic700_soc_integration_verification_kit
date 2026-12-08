class cpu_ect_monitor extends uvm_monitor;
  virtual cpu_ect_if vif;
  cpu_ect_cfg cfg;
  uvm_analysis_port #(cpu_ect_item) ap;

  local bit   m_valid[string];
  local logic m_value[string];

  // Base-clock locations.
  local cpu_ect_loc_e base_locs[10] = '{
    CPU_ECT_CTI_EVT_IN,
    CPU_ECT_CTI_EVT_IN_ACK,
    CPU_ECT_CTI_EVT_OUT_ACK,
    CPU_ECT_CTI_CH_IN,
    CPU_ECT_CTI_CH_OUT,
    CPU_ECT_CTI_CH_IN_DRV,
    CPU_ECT_CLST_CHOUT_DRV,
    CPU_ECT_ASYNC_CHOUT,
    CPU_ECT_ASYNC_CHIN,
    CPU_ECT_ASYNC_CHIN_DRV
  };

  // Cluster handshake locations are sampled in clk_ctm.  TOP CTI
  // channel views stay on the base clock to preserve the original
  // eventin/evtout monitor behavior.
  local cpu_ect_loc_e ctm_locs[6] = '{
    CPU_ECT_CTI_CH_IN_CTM,
    CPU_ECT_CTI_CH_OUT_CTM,
    CPU_ECT_CLST_CHOUT,
    CPU_ECT_CLST_CHOUT_ACK,
    CPU_ECT_CLST_CHIN,
    CPU_ECT_CLST_CHINACK
  };

  `uvm_component_utils(cpu_ect_monitor)

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(cpu_ect_cfg)::get(this, "", "cfg", cfg)) begin
      cfg = cpu_ect_cfg::type_id::create("cfg");
    end
    if (cfg.vif == null &&
        !uvm_config_db#(virtual cpu_ect_if)::get(this, "", "ect_vif", cfg.vif)) begin
      `uvm_fatal("CPU_ECT_MON", "cpu_ect_if virtual interface not found")
    end
    vif = cfg.vif;
  endfunction

  virtual task run_phase(uvm_phase phase);
    fork
      monitor_base_domain();
      monitor_ctm_domain();
      monitor_evt_out_base_domain();
      monitor_evt_out_axi_domain();
    join
  endtask

  // Source/driver/cluster injection signals use the base CPU clock.
  local task monitor_base_domain();
    forever begin
      @(posedge vif.clk);
      foreach (base_locs[i]) begin
        sample_loc(base_locs[i]);
      end
    end
  endtask

  // CTM channel and cluster handshake signals are in the CTM clock domain.
  local task monitor_ctm_domain();
    forever begin
      @(posedge vif.clk_ctm);
      foreach (ctm_locs[i]) begin
        sample_loc(ctm_locs[i]);
      end
    end
  endtask

  // Handshake and async-bridge event outputs are not in the fast AXI range.
  local task monitor_evt_out_base_domain();
    forever begin
      @(posedge vif.clk);
      sample_loc_range(CPU_ECT_CTI_EVT_OUT, 0, 1);
      sample_loc_range(CPU_ECT_CTI_EVT_OUT, 18, 20);
    end
  endtask

  // Event outputs 2..17 are driven by fast axi-bus monitor instances.
  // Sampling them on the slower base clock can miss single-cycle pulses.
  local task monitor_evt_out_axi_domain();
    forever begin
      @(posedge vif.clk_evt_axi);
      sample_loc_range(CPU_ECT_CTI_EVT_OUT, 2, 17);
      sample_loc_range(CPU_ECT_CTI_EVT_OUT, 21, 26);
      sample_loc(CPU_ECT_CTI_EVT_OUT_DSU_ACK);
    end
  endtask

  local function void sample_loc_range(cpu_ect_loc_e loc,
                                       int unsigned first,
                                       int unsigned last);
    for (int unsigned index = first; index <= last; index++) begin
      string key;
      logic value;
      key = $sformatf("%s_%0d", loc.name(), index);
      value = cpu_ect_sample_bit(vif, loc, index);
      if (!m_valid.exists(key) || m_value[key] !== value) begin
        if (cfg.enable_transition_check && m_valid.exists(key)) begin
          cpu_ect_item item = cpu_ect_item::type_id::create("event");
          item.op        = cpu_ect_item::CPU_ECT_OP_LEVEL;
          item.loc       = loc;
          item.index     = index;
          item.value     = value;
          item.timestamp = $time;
          ap.write(item);
        end
        m_valid[key] = 1'b1;
        m_value[key] = value;
      end
    end
  endfunction

  local function void sample_loc(cpu_ect_loc_e loc);
    sample_loc_range(loc, 0, cpu_ect_loc_width(loc) - 1);
  endfunction
endclass
