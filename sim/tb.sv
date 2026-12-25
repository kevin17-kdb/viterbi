`timescale 1ns/1ps
module tb;
    reg clk=0,rst=1,iv=0,ordy=0;
    reg [2:0] a=0,b=0;
    wire ih,is_ready,vh,vs,bh,bs,lh,ls;
    trellis64 #(.Q(1)) hard_dut(clk,rst,iv,ih,a[2],b[2],vh,ordy,bh,lh);
    trellis64 #(.Q(3)) soft_dut(clk,rst,iv,is_ready,a,b,vs,ordy,bs,ls);
    always #5 clk=~clk;
    reg [1135:0] vec[0:255];
    reg [767:0] samples;
    reg [121:0] data,hard_ref,soft_ref;
    reg [31:0] rng=32'h721abc31;
    reg held=0;
    reg [3:0] saved;
    integer f,i,j,waited,he=0,se=0,gaps=0,stalls=0;
    always @(posedge clk) begin
        rng<={rng[30:0],rng[31]^rng[21]^rng[1]^rng[0]};
        if(rst) held<=0;
        else begin
            if(ih!==is_ready || vh!==vs || lh!==ls || (ih && vh))
                $fatal(1,"Handshake mismatch");
            if(held && ({vh,vs,bh,bs,lh,ls}!=={2'b11,saved}))
                $fatal(1,"Unstable stalled output");
            held<=vh && !ordy;
            saved<={bh,bs,lh,ls};
        end
    end
    initial begin #3000000; $fatal(1,"Timeout"); end
    initial begin
        $readmemh("sim/vectors.hex",vec);
        repeat(3) @(negedge clk);
        // Abort during receive, traceback and stalled output.
        for(j=0;j<3;j=j+1) begin
            rst=0; iv=1; a=7; b=7;
            repeat(37) @(negedge clk);
            if(j>0) repeat(100) @(negedge clk);
            if(j==2) repeat(125) @(negedge clk);
            rst=1; iv=0; @(negedge clk); rst=0; #1;
            if(ih!==1 || vh!==0) $fatal(1,"Reset recovery");
            @(negedge clk);
        end
        for(f=0;f<256;f=f+1) begin
            {samples,data,hard_ref,soft_ref}=vec[f][1133:0];
            i=0;
            while(i<128) begin
                if(ih!==1 || vh!==0) $fatal(1,"Receive protocol");
                iv=(f==0 || rng[2:0]!=0);
                {a,b}=samples[i*6 +: 6];
                if(iv) i=i+1;
                else gaps=gaps+1;
                @(negedge clk);
            end
            iv=0;
            for(waited=0;waited<128;waited=waited+1) begin
                if(ih!==0 || vh!==0) $fatal(1,"Trace duration");
                @(negedge clk);
            end
            i=121;
            while(i>=0) begin
                ordy=(f==0 || rng[5:4]!=0);
                if(vh!==1 || ih!==0 || lh!==(i==0)) $fatal(1,"Output protocol");
                if(bh!==hard_ref[i] || bs!==soft_ref[i])
                    $fatal(1,"Reference mismatch frame=%d bit=%d",f,121-i);
                if(ordy) begin
                    if(bh!=data[i]) he=he+1; if(bs!=data[i]) se=se+1;
                    i=i-1;
                end else stalls=stalls+1;
                @(negedge clk);
            end
            if(f%64==63) begin
                $display("group %0d  bits=7808  hard_errors=%0d  soft_errors=%0d",f/64,he,se);
                he=0; se=0;
            end
        end
        $display("PASS 256 frames per core, 62464 bit comparisons, %0d gaps, %0d stalls, 3 aborts",gaps,stalls);
        $finish;
    end
endmodule
