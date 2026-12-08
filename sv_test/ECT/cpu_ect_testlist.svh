`ifndef CPU_ECT_TESTLIST_SVH
`define CPU_ECT_TESTLIST_SVH

import uvm_pkg::*;
import cpu_ect_agent_pkg::*;
import cpu_ect_seq_pkg::*;

// Include this list in the external CPU test package after
// cpu_base_test/cpu_debug_base_test are compiled.
`include "cpu_ect_base_test.sv"
`include "cpu_ect_eventin_test.sv"
`include "cpu_ect_evtout0_15_test.sv"
`include "cpu_ect_evtout16_20_test.sv"
`include "cpu_ect_clusters_chin_test.sv"
`include "cpu_ect_dsu_snapshot_test.sv"
`include "cpu_ect_clusters_chout_base_test.sv"
`include "cpu_ect_clusters_chout_ch0_test.sv"
`include "cpu_ect_clusters_chout_ch1_test.sv"
`include "cpu_ect_clusters_chout_ch2_test.sv"
`include "cpu_ect_clusters_chout_ch3_test.sv"
`endif
