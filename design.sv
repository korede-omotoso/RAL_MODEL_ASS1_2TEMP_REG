// Code your design here
module top(input clk, input wr,input rst, input [31:0] addr,
           input [3:0] data, output [3:0] data_out);
  
  reg [3:0] temp_din;
  reg [3:0] temp_dout;
  
  always @(posedge clk)begin
    if(rst)begin
      temp_din <= 4'h0;
      temp_dout <= 4'h0;
    end else if(wr && ~rst)begin
      temp_din <= data;
    end else if(~wr && ~rst)begin
      temp_dout <= temp_din;
    end
  end
  
  assign data_out = temp_dout;
  
endmodule

interface Dif();
  logic clk;
  logic wr;
  logic rst; 
  logic [31:0] addr;
  logic [3:0] data;
  logic [3:0] data_out;
endinterface

      