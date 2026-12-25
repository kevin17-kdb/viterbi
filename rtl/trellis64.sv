`timescale 1ns/1ps
// Fixed 128-symbol-pair frame. Q=1 for hard decisions, Q=3 for soft.
// Receive 122 data steps plus 6 tail steps, then emit data in time order.
module trellis64 #(parameter integer Q=3) (
    input wire clk, rst,
    input wire in_valid, output wire in_ready,
    input wire [Q-1:0] rx_a, rx_b,
    output wire out_valid, input wire out_ready,
    output wire out_bit, out_last
);
    localparam integer W=Q+8;
    localparam [W-1:0] INF={W{1'b1}};
    localparam [1:0] RECEIVE=0, TRACE=1, SEND=2;
    reg [1:0] phase;
    reg [6:0] index;
    reg [5:0] state_id;
    reg [W-1:0] metric [0:63];
    wire [W-1:0] winner [0:63];
    wire [63:0] choice;
    reg [63:0] history [0:127];
    reg [121:0] decoded;
    assign in_ready = phase==RECEIVE && !rst;
    assign out_valid = phase==SEND && !rst;
    assign out_last = out_valid && index==121;
    assign out_bit = out_valid ? decoded[index] : 1'b0;

    // Compute the four possible branch costs once for all 64 butterflies.
    wire [Q:0] cost [0:3];
    for (genvar c=0; c<4; c=c+1) begin : costs
        wire [Q-1:0] da = (c & 2) != 0 ? ~rx_a : rx_a;
        wire [Q-1:0] db = (c & 1) != 0 ? ~rx_b : rx_b;
        assign cost[c]={1'b0,da}+{1'b0,db};
    end
    // Candidate transition is {oldest bit, destination[5:0]}.
    // Both polynomials include the oldest bit, so the second label is inverted.
    for (genvar s=0; s<64; s=s+1) begin : acs
        localparam [6:0] T=s;
        localparam [1:0] LABEL={^(T & 7'o171), ^(T & 7'o133)};
        wire [W-1:0] m0=metric[s/2], m1=metric[32+s/2];
        wire [W-1:0] a = m0==INF ? INF : m0+{{7{1'b0}},cost[LABEL]};
        wire [W-1:0] b = m1==INF ? INF : m1+{{7{1'b0}},cost[LABEL ^ 2'b11]};
        assign choice[s]=b<a;
        assign winner[s]=choice[s] ? b : a;
    end
    wire [63:0] row=history[index];
    integer i;
    always @(posedge clk) begin
        if (rst) begin
            phase<=RECEIVE;
            index<=0;
            state_id<=0;
            for(i=0;i<64;i=i+1) metric[i]<=i==0 ? 0 : INF;
        end else case (phase)
            RECEIVE: if (in_valid) begin
                history[index]<=choice;
                for(i=0;i<64;i=i+1) metric[i]<=winner[i];
                if(index==127) begin
                    phase<=TRACE;
                    state_id<=0; // Six zero tail bits force the terminal state.
                end else index<=index+1'b1;
            end
            TRACE: begin
                if(index<122) decoded[index]<=state_id[0];
                state_id<={row[state_id],state_id[5:1]};
                if(index==0) phase<=SEND;
                else index<=index-1'b1;
            end
            SEND: if(out_ready) begin
                if(index==121) begin
                    phase<=RECEIVE;
                    index<=0;
                    for(i=0;i<64;i=i+1) metric[i]<=i==0 ? 0 : INF;
                end else index<=index+1'b1;
            end
            default: begin phase<=RECEIVE; index<=0; end
        endcase
    end
endmodule
