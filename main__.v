module main__ (
    input clk,
    input reset,
    input signed [15:0] in_r,
    input signed [15:0] in_i,
    input in_valid,
    output signed [15:0] out_r,
    output signed [15:0] out_i,
    output out_valid
);

//Q(2.14)
    wire signed [15:0] stage1_r, stage1_i;
    wire signed [15:0] stage2_r, stage2_i;
    wire [1:0] validity;

    SDF #(.N(8), .M(8)) stage1 (
        .clk(clk),
        .reset(reset),

        .x_r(in_r),
        .x_i(in_i),
        .x_valid(in_valid),

        .out_r(stage1_r),
        .out_i(stage1_i),
        .out_valid(validity[0])
    );

    SDF #(.N(8), .M(4)) stage2 (
        .clk(clk),
        .reset(reset),

        .x_r(stage1_r),
        .x_i(stage1_i),
        .x_valid(validity[0]),

        .out_r(stage2_r),
        .out_i(stage2_i),
        .out_valid(validity[1])
    );

    SDF #(.N(8), .M(2)) stage3(
        .clk(clk),
        .reset(reset),

        .x_r(stage2_r),
        .x_i(stage2_i),
        .x_valid(validity[1]),

        .out_r(out_r),
        .out_i(out_i),
        .out_valid(out_valid)
    );


endmodule

module SDF #(
    parameter N=8,
    parameter M=8
) (
    input clk,
    input reset,

    input signed [15:0] x_r,
    input signed [15:0] x_i,
    input x_valid,
    
    output signed [15:0] out_r,
    output signed [15:0] out_i,
    output out_valid
);
    
    function integer log2;
        input integer x;
        integer value;
        begin
            value = x-1;
            for (log2=0; value>0; log2=log2+1)
                value = value>>1;
        end
    endfunction

    localparam logN = log2(N);
    localparam logM = log2(M);

    wire switch;

    wire signed [15:0] dl_in_x_r, dl_in_x_i;
    wire signed [15:0] dl_out_x_r, dl_out_x_i;

    wire signed [15:0] bf_in_A_r, bf_in_A_i;
    wire signed [15:0] bf_in_B_r, bf_in_B_i;
    wire signed [15:0] bf_out_A_r, bf_out_A_i;
    wire signed [15:0] bf_out_B_r, bf_out_B_i;

    wire signed [15:0] mult_in_X_r, mult_in_X_i;
    reg signed [15:0] mult_in_X_r_reg, mult_in_X_i_reg;
    wire signed [15:0] mult_in_W_r, mult_in_W_i;
    wire signed [15:0] mult_out_Y_r, mult_out_Y_i;

    wire [logN-1:0] w_addr;
    wire [15:0] w_r;
    wire [15:0] w_i;

    reg [logM-1:0] counter;
    reg [M/2+3:0] latency_count;

    assign bf_in_A_r = dl_out_x_r;
    assign bf_in_A_i = dl_out_x_i;

    assign bf_in_B_r = x_r;
    assign bf_in_B_i = x_i;

    always @(posedge clk) begin
        if(reset)
            counter <= 0;
        else if(x_valid) begin
            counter <= counter + 1;
        end
    end

    always @(posedge clk) begin
        if(reset)
            latency_count <= 32'd0;
        else if(x_valid)begin
            latency_count <= {latency_count[M/2+2:0], x_valid};
        end
    end

	 assign out_valid = latency_count[M/2+2]&x_valid;

    W_table w_table(
        .clk(clk),
        .addr(w_addr),
		  .valid(x_valid),
        .w_r(w_r),
        .w_i(w_i)
    );

    delay_line #(.DEPTH(M/2)) DLL1r(
        .clk(clk),
        .reset(reset),
        .enable(x_valid),

        .in(dl_in_x_r),
        .out(dl_out_x_r)
    );

    delay_line #(.DEPTH(M/2)) DLL1i(
        .clk(clk),
        .reset(reset),
        .enable(x_valid),

        .in(dl_in_x_i),
        .out(dl_out_x_i)
    );

    butterfly bf1(
        .A_r(bf_in_A_r),
        .A_i(bf_in_A_i),
        .B_r(bf_in_B_r),
        .B_i(bf_in_B_i),
        .Ao_r(bf_out_A_r),
        .Ao_i(bf_out_A_i),
        .Bo_r(bf_out_B_r),
        .Bo_i(bf_out_B_i)
    );

    complex_mult mult(
        .clk(clk),
        .reset(reset),
        .enable(x_valid),

        .x_r(mult_in_X_r_reg),
        .x_i(mult_in_X_i_reg),
        .y_r(w_r),
        .y_i(w_i),

        .z_r(mult_out_Y_r),
        .z_i(mult_out_Y_i)
    );

    assign switch = counter[logM-1];

    assign dl_in_x_r = switch ? bf_out_B_r : x_r;
    assign dl_in_x_i = switch ? bf_out_B_i : x_i;

    assign mult_in_X_r = switch ? bf_out_A_r : dl_out_x_r;
    assign mult_in_X_i = switch ? bf_out_A_i : dl_out_x_i;

    always @(posedge clk) begin
        if(reset) begin
            mult_in_X_r_reg <= 16'd0;
            mult_in_X_i_reg <= 16'd0;
        end
        else if(x_valid) begin
            mult_in_X_r_reg <= mult_in_X_r;
            mult_in_X_i_reg <= mult_in_X_i;
        end
    end

    wire [logN-2:0] base;

    assign base = (counter<<(logN-logM));

    assign w_addr = logM>1 ?  {logN{~switch}} & base : 0;

    assign out_r = mult_out_Y_r;
    assign out_i = mult_out_Y_i;

endmodule


module W_table (
    input clk,
    input valid,

    input [2:0] addr,

    output signed [15:0] w_r,
    output signed [15:0] w_i
);

    reg signed [15:0] COS_ROM [0:3];
    reg signed [15:0] SIN_ROM [0:3];

    reg [15:0] w_r_reg, w_i_reg;

    initial begin
        $readmemh("cos_vals.mem", COS_ROM);
        $readmemh("sin_vals.mem", SIN_ROM);
    end

    always @(posedge clk) begin
		if(valid) begin
        w_r_reg <= COS_ROM[addr];
        w_i_reg <= SIN_ROM[addr];
		 end
    end

    assign w_r = w_r_reg;
    assign w_i = w_i_reg;

endmodule

module butterfly (
    input signed [15:0] A_r,
    input signed [15:0] A_i,
    input signed [15:0] B_r,
    input signed [15:0] B_i,

    output signed [15:0] Ao_r,
    output signed [15:0] Ao_i,
    output signed [15:0] Bo_r,
    output signed [15:0] Bo_i
);

    wire signed [16:0] Ao_r_pre, Ao_i_pre, Bo_r_pre, Bo_i_pre;

  assign Ao_r_pre = A_r+B_r;
  assign Ao_i_pre = A_i+B_i;
  assign Bo_r_pre = A_r-B_r;
  assign Bo_i_pre = A_i-B_i;

  assign Ao_r = Ao_r_pre>>>1;
  assign Ao_i = Ao_i_pre>>>1;
  assign Bo_r = Bo_r_pre>>>1;
  assign Bo_i = Bo_i_pre>>>1;

endmodule

module complex_mult (
    input clk,
    input reset,
    input enable,

    input signed [15:0] x_r,
    input signed [15:0] x_i,
    input signed [15:0] y_r,
    input signed [15:0] y_i,

    output signed [15:0] z_r,
    output signed [15:0] z_i
);

//Latency: 2 clk cycles

	 reg signed [31:0] XRYR, XRYI, XIYR, XIYI;
    reg signed [32:0] real_sum, imag_sum;
    always @(posedge clk) begin 
        if(reset) begin
            XRYR <= 0; XRYI <= 0; XIYR <= 0; XIYI <= 0;
            real_sum <= 0; imag_sum <= 0;
        end else if(enable) begin
            XRYR <= x_r * y_r;
            XRYI <= x_r * y_i;
            XIYR <= x_i * y_r;
            XIYI <= x_i * y_i;
            real_sum <= XRYR - XIYI;
            imag_sum <= XRYI + XIYR;
        end
    end

    assign z_r = (real_sum+33'd8192)>>>14;
    assign z_i = (imag_sum+33'd8192)>>>14;

endmodule


module delay_line #(
    parameter DEPTH = 8
)(
    input clk,
    input reset,
    input enable,

    input [15:0] in,
    output [15:0] out

);

    //Latency: DEPTH

    integer i;
    reg [15:0] line [DEPTH-1:0];

    always @(posedge clk) begin
        if(reset) for (i=0;i<DEPTH;i=i+1) 
            line[i] <= 16'd0;

        else if(enable) begin
            for(i=1;i<DEPTH;i=i+1)
                line[i] <= line[i-1];
            line[0] <= in;
        end
    end

    assign out = line[DEPTH-1];

endmodule
