/*TESTBENCH*/

`timescale 1us/10ns

module maintb;

    reg clk, reset, in_valid;
    reg signed [15:0] in_r, in_i;

    wire signed [15:0] out_r, out_i;
    wire out_valid;

    integer f_in, f_out, scan;

    main__ UUT(
        .clk(clk),
        .reset(reset),
        .in_r(in_r),
        .in_i(in_i),
        .in_valid(in_valid),

        .out_r(out_r),
        .out_i(out_i),
        .out_valid(out_valid)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    initial begin
        reset = 1;
        in_r = 0;
        in_i = 0;
        in_valid = 0;

        f_in = $fopen("signal1.txt", "r");
        if(!f_in) begin
            $display("ERROR: could not open file");
            $finish();
        end

        f_out = $fopen("output.txt", "w");
        if(!f_out) begin
            $display("ERROR: could not open file");
            $finish;
        end

        #20;

        reset = 0;

        #15

        while (!$feof(f_in)) begin
            @(posedge clk);
            #1;
                scan = $fscanf(f_in, "%d %d", in_r, in_i);
                if(scan == 2)
                    in_valid = 1;
                else
                    in_valid = 0;
        end

        @(posedge clk);
            in_valid = 0;
        
        #300;

        $fclose(f_in);
        $fclose(f_out);
        $display("SUCCESS: finished successfully");
        $finish;
    end

    always @(posedge clk) begin
        if(out_valid) begin
            $fwrite(f_out, "%d %d\n", out_r, out_i);
        end
    end
endmodule

