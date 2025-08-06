// Code your testbench here
// or browse Examples
`include "uvm_macros.svh"
 import uvm_pkg::*;
   
class transaction extends uvm_sequence_item;
  //rand op_mode op;
  rand bit [3:0] data;
  randc bit [31:0] addr;
  rand  bit wr;
  		bit clk;
  		bit rst;
  bit [3:0] data_out;
  
  `uvm_object_utils_begin(transaction)
  `uvm_field_int(data, UVM_ALL_ON)
  `uvm_field_int(addr, UVM_ALL_ON)
  `uvm_field_int(wr, UVM_ALL_ON)
  `uvm_field_int(clk, UVM_ALL_ON)
  `uvm_field_int(rst, UVM_ALL_ON)
  `uvm_field_int(data_out, UVM_ALL_ON)
  `uvm_object_utils_end
  
  function new(string path = "transaction");
    super.new(path);
  endfunction
  
  constraint addr_c{ addr == 0;
                    };
    
endclass


class driver extends uvm_driver#(transaction);
  `uvm_component_utils(driver)
  
  transaction tr;
  virtual Dif aif;
  
  function new(input string path = "driver", uvm_component parent = null);
    super.new(path, parent);
  endfunction
  
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    tr = transaction::type_id::create("tr");
    `uvm_info("DRV","send stimulis into the DUT interface",UVM_NONE);
    if(!uvm_config_db#(virtual Dif)::get(this,"","aif",aif))//uvm_test_top.env.agent.drv.aif
      `uvm_error("drv","Unable to access Interface");
  endfunction
  
  // create 2 task for the driver. to start the stimuli we need to first rst high the drive the seqr stimuli
  //remember driver on drives the input 
  
  virtual task write();
     @(posedge aif.clk);
     aif.data <= tr.data;
     aif.addr <= tr.addr;
     aif.wr <= 1'b1;
     aif.rst<= 1'b0;
     @(posedge aif.clk);
  endtask 
  
  virtual task read();
     @(posedge aif.clk);
     aif.data <= tr.data;
     aif.addr <= tr.addr;
     aif.wr <= 1'b0;
     aif.rst<= 1'b0;
     @(posedge aif.clk);
  endtask 
  
  task rst_dut();
    repeat(3)begin
      tr.rst <= 1'b1;
   	  tr.wr <= 1'b0;
   	  tr.data <= 4'h0;
      tr.addr <= 4'h0;
      @(posedge aif.clk);
    end
    
  endtask
  
  virtual task run_phase(uvm_phase phase);
    rst_dut();
    forever begin
      seq_item_port.get_next_item(tr);
      if (tr.wr)begin
        write();
      end else begin   
        read();
      end
      seq_item_port.item_done();
    end
  endtask
  
endclass
  
class mon extends uvm_monitor;
  `uvm_component_utils(mon)
  
  transaction tr;
  virtual Dif aif;
  uvm_analysis_port#(transaction) mon_ap; 
  
  function new(input string path = "mon", uvm_component parent = null);
    super.new(path, parent);
  endfunction
  
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    //tr = transaction::type_id::create("tr");
    mon_ap = new("send", this);
    `uvm_info("MON","send stimulis into the DUT interface",UVM_NONE);
    if(!uvm_config_db#(virtual Dif)::get(this,"","aif",aif))//uvm_test_top.env.agent.drv.aif
      `uvm_error("drv","Unable to access Interface");
  endfunction
  
  virtual task run_phase(uvm_phase phase);
    tr = transaction::type_id::create("tr");
    forever begin
      repeat(3) @(posedge aif.clk);
      tr.wr    = aif.wr;
      tr.addr  = aif.addr;
      tr.data   = aif.data;
      tr.data_out  = aif.data_out;
      `uvm_info("MON", $sformatf("Wr :%0b  Addr : %0d Din:%0d  Dout:%0d", tr.wr, tr.addr, tr.data, tr.data_out), UVM_NONE)         
      mon_ap.write(tr);

    end 
  endtask 
 
endclass

class sco extends uvm_scoreboard;
  `uvm_component_utils(sco)
  
  transaction tr;
  virtual Dif aif;
  uvm_analysis_imp#(transaction, sco) recv; 
  
  function new(input string path = "sco", uvm_component parent = null);
    super.new(path, parent);
  endfunction
  
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    //tr = transaction::type_id::create("tr");
    recv = new("recv", this);
  endfunction
  
  virtual function void write(transaction tr);
    
    bit [3:0] temp_data;
    
    `uvm_info("SCO", $sformatf("Wr :%0b  Addr : %0d Din:%0d  Dout:%0d", tr.wr, tr.addr, tr.data, tr.data_out), UVM_NONE) 
 
    if(tr.wr == 1'b1)
        begin
          if(tr.addr == 1'b0) 
            begin
             temp_data = tr.data;
              `uvm_info("SCO", $sformatf("Data Stored : %0d", tr.data), UVM_NONE) 
            end
          else
            begin
              `uvm_info("SCO", "No Such Addr", UVM_NONE)
            end
        end
    else
       begin
          if(tr.addr == 1'b0) 
            begin
              if(tr.data_out == temp_data)
                `uvm_info("SCO", "Test Passed", UVM_NONE) 
            end
          else
            begin
              `uvm_info("SCO", "No Such Addr", UVM_NONE);
            end
        end
    
    
  endfunction
  
endclass

class agent extends uvm_agent;
  `uvm_component_utils(agent)
  
  mon m;
  driver d;
  uvm_sequencer#(transaction) seqr;
  
  
  function new(input string path = "agent", uvm_component parent = null);
    super.new(path, parent);
  endfunction
  
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    m = mon::type_id::create("m", this);
    d = driver::type_id::create("d", this);
    seqr = uvm_sequencer#(transaction)::type_id::create("seqr", this);
  endfunction
  
  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    d.seq_item_port.connect(seqr.seq_item_export);
  endfunction
  
endclass  

class temp_reg1 extends uvm_reg;
  `uvm_object_utils(temp_reg1)
  
  rand uvm_reg_field temp_din;
  
  function new(string path = "temp_reg1");
    super.new(path, 8, UVM_NO_COVERAGE);
  endfunction
  
  virtual function void build();
    temp_din = uvm_reg_field::type_id::create("temp_din");
    
    temp_din.configure(this,//parent
                       8,//size in bit
                       0,//LSB
                       "RW",//access
                       0,//volatile
                       0,//reset value
                       1,//has reset 
                       1,// is_rand
                       1);//individually_accessible
                       
  endfunction
  
endclass

class temp_reg2 extends uvm_reg;
  `uvm_object_utils(temp_reg2)
  
  rand uvm_reg_field temp_dout;
  
  function new(input string path = "temp_reg2");
    super.new(path, 8, UVM_NO_COVERAGE);
  endfunction
  
  virtual function void build();
    temp_dout = uvm_reg_field::type_id::create("temp_dout");
    
    temp_dout.configure(this,//parent
                       8,//size in bit
                       0,//LSB
                       "RW",//access
                       0,//volatile
                       0,//reset value
                       1,//has reset 
                       1,// is_rand
                       1);//individually_accessible
                       
  endfunction
  
endclass

class top_reg_block extends uvm_reg_block;
  `uvm_object_utils(top_reg_block)
  
  temp_reg1 temp_reg1_inst;
  temp_reg2 temp_reg2_inst;
  
  function new(string path = "top_reg_block");
    super.new(path, build_coverage(UVM_NO_COVERAGE));
  endfunction
  
  virtual function void build();
    temp_reg1_inst = temp_reg1::type_id::create("temp_reg1_inst");
    temp_reg1_inst.build();
    temp_reg1_inst.configure(this);
    
    temp_reg2_inst = temp_reg2::type_id::create("temp_reg2_inst");
    temp_reg2_inst.build();
    temp_reg2_inst.configure(this);
    
    default_map = create_map("default_map", 0, 2,UVM_LITTLE_ENDIAN);
    default_map.add_reg(temp_reg1_inst, 'h0, "RW");
    default_map.add_reg(temp_reg2_inst, 'h4, "RW");
    lock_model();
    
  endfunction
endclass

class top_adapter extends uvm_reg_adapter;
  `uvm_object_utils(top_adapter)
  
  function new(string path = "top_adapter");
    super.new(path);
  endfunction
  
  
  function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
    transaction tr;    
    tr = transaction::type_id::create("tr");
    
    tr.wr    = (rw.kind == UVM_WRITE) ? 1'b1 : 1'b0;
    tr.addr     = rw.addr;
    tr.data    = rw.data;


    return tr;
  endfunction


   
  function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
    transaction tr;
    
    assert($cast(tr, bus_item));// we are updating the tr inst with an obj of the bus item)

    rw.kind = (tr.wr == 1'b1) ? UVM_WRITE : UVM_READ;
    rw.data = (tr.wr == 1'b1) ? tr.data : tr.data_out;
    rw.addr = tr.addr;
    rw.status = UVM_IS_OK;
  endfunction
  
endclass



class env extends uvm_env;
  `uvm_component_utils(env)
  
  agent a;
  top_reg_block reg_model;
  top_adapter adapter_inst;
  uvm_reg_predictor   #(transaction)  predictor_inst;
  sco   s;
  
  
  function new(input string path = "env", uvm_component parent = null);
    super.new(path, parent);
  endfunction
  
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    a = agent::type_id::create("a", this);
    reg_model = top_reg_block::type_id::create("reg_model", this);
    reg_model.build();
    adapter_inst = top_adapter::type_id::create("adapter_inst",, get_full_name());
    predictor_inst = uvm_reg_predictor#(transaction)::type_id::create("predictor_inst", this);
    s = sco::type_id::create("sco", this);
  endfunction
  
  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);

    a.m.mon_ap.connect(s.recv);
    
    reg_model.default_map.set_sequencer( .sequencer(a.seqr), .adapter(adapter_inst) );
    reg_model.default_map.set_base_addr(0);
    
    a.m.mon_ap.connect(predictor_inst.bus_in);
    
    predictor_inst.map       = reg_model.default_map;
    predictor_inst.adapter   = adapter_inst;
     
  endfunction
  
endclass

class reg_wr_rd extends uvm_sequence;

  `uvm_object_utils(reg_wr_rd)
  
   top_reg_block reg_model;

   
  function new (string name = "reg_wr_rd"); 
    super.new(name);    
  endfunction
  

  task body;  
    uvm_status_e   status;
    bit [3:0] wdata;
    bit [3:0] rdata;
    
    ////write randomized generated data 
    for(int i = 0; i < 5 ; i++) begin
       wdata = $urandom();
       reg_model.temp_reg1_inst.write(status, wdata);
    end
    
    //reading data stored from dut
    for(int i = 0; i < 5; i++)begin
      reg_model.temp_reg1_inst.read(status, rdata);
    end
    
  endtask
  
  
endclass
  

class test extends uvm_test;
  `uvm_component_utils(test)
  
  env e;
  reg_wr_rd rwr;
  
  function new(input string path = "test", uvm_component parent = null);
    super.new(path, parent);
  endfunction
  
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    e = env::type_id::create("e", this);
    rwr = reg_wr_rd::type_id::create("reg_wr_rd");
  endfunction
  
  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    
    assert(rwr.randomize);
    rwr.reg_model = e.reg_model;
    rwr.start(e.a.seqr);
    
    phase.drop_objection(this);//always and this in the objection raise and drop method
  endtask
endclass




module tb;

  
  Dif aif();//() is a must
  
  top DUT(.data(aif.data), .addr(aif.addr), .clk(aif.clk), .rst(aif.rst), .wr(aif.wr), .data_out(aif.data_out));
  
  always #10 aif.clk = ~aif.clk;
  
  initial begin 
    aif.clk = 1'b0;
    uvm_config_db#(virtual Dif)::set(null, "*", "aif", aif);//virtual is need 
    run_test("test");
    $display(" ");
    #100;
    $display("done");
  end
  initial begin
    $dumpfile("dump.vcd");
    $dumpvars;
  end
endmodule
