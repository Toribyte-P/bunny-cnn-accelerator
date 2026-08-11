module im2col #(
    parameter IMG_H = 6, //image height
    parameter IMG_W = 6, //image width
    parameter K = 3, //kernel side (square)
    parameter DW = 8, //data width (INT8, signed)
    parameter ACC_W = 20,
    parameter OUT_H = IMG_H - K + 1, // output height
    parameter OUT_W = IMG_W - K + 1, // output width
    parameter FMAP_ADDR_W = $clog2(IMG_H*IMG_W), // feature map address wdith
    parameter COL_ADDR_W = $clog2((K*K)*(OUT_H*OUT_W)), // "flattened matrix" address size
    parameter TAP_W = $clog2(K*K), // tap index width
    parameter RD_W = 32
)(
    input logic clk,
    input logic rst_n,
    input logic start, // pulse 1 cycle: begin a new multiply
    output logic done, // pulses 1 cycle: full output valid
    input logic ld_en,
    input logic ld_sel_ab, // 0 = write fmap, 1 = write kernel
    input logic [$clog2(IMG_H*IMG_W)-1:0] ld_addr, 
    input logic signed [DW-1:0] ld_data,
    input logic rd_en,
    input logic [$clog2(OUT_H*OUT_W)-1:0] rd_addr, 
    output logic signed [RD_W-1:0] rd_data
);
    //loading procedure
    logic kernel_write, fmap_write;
    assign kernel_write = (ld_en && ld_sel_ab);
    assign fmap_write = (ld_en && (!ld_sel_ab));

    logic signed [DW-1:0] col_data0, col_data1, col_data2, col_data3, col_data4,
        col_data5, col_data6, col_data7, col_data8, col_data9, col_data10, 
        col_data11, col_data12, col_data13, col_data14, col_data15;
    logic signed [DW-1:0] kernel_weight;
    logic [TAP_W-1:0] tap_addr;

    matcol #(
        .IMG_H(IMG_H),
        .IMG_W(IMG_W),
        .K(K),
        .DW(DW)
    ) fmap_store (
        .rst_n(rst_n),
        .clk(clk),
        .col_data0(col_data0),
        .col_data1(col_data1),
        .col_data2(col_data2),
        .col_data3(col_data3),
        .col_data4(col_data4),
        .col_data5(col_data5),
        .col_data6(col_data6),
        .col_data7(col_data7),
        .col_data8(col_data8),
        .col_data9(col_data9),
        .col_data10(col_data10),
        .col_data11(col_data11),
        .col_data12(col_data12),
        .col_data13(col_data13),
        .col_data14(col_data14),
        .col_data15(col_data15),
        .waddr(ld_addr),
        .wdata(ld_data),
        .w_en(fmap_write),
        .tap_addr(tap_addr)
    );

    //kernel memory
    logic [DW-1:0] kernel_memory [(K*K)-1:0]; 
    always @(posedge clk) begin
        if (kernel_write) begin
            kernel_memory[ld_addr] <= ld_data;
        end
    end
    assign kernel_weight = kernel_memory[tap_addr];

    //mac unit instantiation
    logic valid_in;
    logic signed [ACC_W-1:0] result [(OUT_W*OUT_H)-1:0]; 
    logic valid_out;
    logic clear_acc;

    mac_unit #(
        .DW(DW),
        .ACC_W(ACC_W)
    ) mac0 (
        .a(kernel_weight),
        .b(col_data0),
        .valid_in(valid_in),
        .clear_acc(clear_acc),
        .rst_n(rst_n),
        .clk(clk),
        .acc(result[0]),
        .valid_out(valid_out) 
    );

     mac_unit #(
        .DW(DW),
        .ACC_W(ACC_W)
    ) mac1 (
        .a(kernel_weight),
        .b(col_data1),
        .valid_in(valid_in),
        .clear_acc(clear_acc),
        .rst_n(rst_n),
        .clk(clk),
        .acc(result[1]),
        .valid_out()
    );

     mac_unit #(
        .DW(DW),
        .ACC_W(ACC_W)
    ) mac2 (
        .a(kernel_weight),
        .b(col_data2),
        .valid_in(valid_in),
        .clear_acc(clear_acc),
        .rst_n(rst_n),
        .clk(clk),
        .acc(result[2]),
        .valid_out()
    );

     mac_unit #(
        .DW(DW),
        .ACC_W(ACC_W)
    ) mac3 (
        .a(kernel_weight),
        .b(col_data3),
        .valid_in(valid_in),
        .clear_acc(clear_acc),
        .rst_n(rst_n),
        .clk(clk),
        .acc(result[3]),
        .valid_out()
    );

     mac_unit #(
        .DW(DW),
        .ACC_W(ACC_W)
    ) mac4 (
        .a(kernel_weight),
        .b(col_data4),
        .valid_in(valid_in),
        .clear_acc(clear_acc),
        .rst_n(rst_n),
        .clk(clk),
        .acc(result[4]),
        .valid_out()
    );

     mac_unit #(
        .DW(DW),
        .ACC_W(ACC_W)
    ) mac5 (
        .a(kernel_weight),
        .b(col_data5),
        .valid_in(valid_in),
        .clear_acc(clear_acc),
        .rst_n(rst_n),
        .clk(clk),
        .acc(result[5]),
        .valid_out()
    );

     mac_unit #(
        .DW(DW),
        .ACC_W(ACC_W)
    ) mac6 (
        .a(kernel_weight),
        .b(col_data6),
        .valid_in(valid_in),
        .clear_acc(clear_acc),
        .rst_n(rst_n),
        .clk(clk),
        .acc(result[6]),
        .valid_out()
    );

     mac_unit #(
        .DW(DW),
        .ACC_W(ACC_W)
    ) mac7 (
        .a(kernel_weight),
        .b(col_data7),
        .valid_in(valid_in),
        .clear_acc(clear_acc),
        .rst_n(rst_n),
        .clk(clk),
        .acc(result[7]),
        .valid_out()
    );

     mac_unit #(
        .DW(DW),
        .ACC_W(ACC_W)
    ) mac8 (
        .a(kernel_weight),
        .b(col_data8),
        .valid_in(valid_in),
        .clear_acc(clear_acc),
        .rst_n(rst_n),
        .clk(clk),
        .acc(result[8]),
        .valid_out()
    );

     mac_unit #(
        .DW(DW),
        .ACC_W(ACC_W)
    ) mac9 (
        .a(kernel_weight),
        .b(col_data9),
        .valid_in(valid_in),
        .clear_acc(clear_acc),
        .rst_n(rst_n),
        .clk(clk),
        .acc(result[9]),
        .valid_out()
    );

     mac_unit #(
        .DW(DW),
        .ACC_W(ACC_W)
    ) mac10 (
        .a(kernel_weight),
        .b(col_data10),
        .valid_in(valid_in),
        .clear_acc(clear_acc),
        .rst_n(rst_n),
        .clk(clk),
        .acc(result[10]),
        .valid_out()
    );

     mac_unit #(
        .DW(DW),
        .ACC_W(ACC_W)
    ) mac11 (
        .a(kernel_weight),
        .b(col_data11),
        .valid_in(valid_in),
        .clear_acc(clear_acc),
        .rst_n(rst_n),
        .clk(clk),
        .acc(result[11]),
        .valid_out()
    );

     mac_unit #(
        .DW(DW),
        .ACC_W(ACC_W)
    ) mac12 (
        .a(kernel_weight),
        .b(col_data12),
        .valid_in(valid_in),
        .clear_acc(clear_acc),
        .rst_n(rst_n),
        .clk(clk),
        .acc(result[12]),
        .valid_out()
    );

     mac_unit #(
        .DW(DW),
        .ACC_W(ACC_W)
    ) mac13 (
        .a(kernel_weight),
        .b(col_data13),
        .valid_in(valid_in),
        .clear_acc(clear_acc),
        .rst_n(rst_n),
        .clk(clk),
        .acc(result[13]),
        .valid_out()
    );

     mac_unit #(
        .DW(DW),
        .ACC_W(ACC_W)
    ) mac14 (
        .a(kernel_weight),
        .b(col_data14),
        .valid_in(valid_in),
        .clear_acc(clear_acc),
        .rst_n(rst_n),
        .clk(clk),
        .acc(result[14]),
        .valid_out()
    );

     mac_unit #(
        .DW(DW),
        .ACC_W(ACC_W)
    ) mac15 (
        .a(kernel_weight),
        .b(col_data15),
        .valid_in(valid_in),
        .clear_acc(clear_acc),
        .rst_n(rst_n),
        .clk(clk),
        .acc(result[15]),
        .valid_out()
    );

    // tap incrementer and control
    logic running; 

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            running <= 1'b0;
            tap_addr <= '0;
        end else begin
            if (!running) begin
                if (start) begin
                    running <= 1'b1; 
                    tap_addr <= '0;
                end
            end else if (tap_addr == (K*K)-1) begin
                tap_addr <= '0;
                running <= 1'b0; 
            end else begin
                tap_addr <= tap_addr + 1'b1;
            end
        end
    end

    assign valid_in = running; 
    assign clear_acc = running && (tap_addr == '0);

    logic last_term, done_d1;
    assign last_term = running && (tap_addr == (K*K)-1);
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            done_d1 <= 1'b0;
            done <= 1'b0;
        end else begin
            done_d1 <= last_term;
            done <= done_d1; 
        end
    end

    assign rd_data = RD_W'(result[rd_addr]);
endmodule

module matcol #(
    parameter IMG_H, //image height
    parameter IMG_W, //image width
    parameter K, //kernel side (square)
    parameter DW = 8, //data width (INT8, signed)
    parameter OUT_H = IMG_H - K + 1, // output height
    parameter OUT_W = IMG_W - K + 1, // output width
    parameter FMAP_ADDR_W = $clog2(IMG_H*IMG_W), // feature map address wdith
    parameter COL_ADDR_W = $clog2((K*K)*(OUT_H*OUT_W)), // "flattened matrix" address size
    parameter TAP_W = $clog2(K*K) // tap index width
)(
    input rst_n,
    input clk,

    input logic [FMAP_ADDR_W-1:0] waddr,
    input logic signed [DW-1:0] wdata,
    input logic w_en,

    input logic [TAP_W-1:0] tap_addr,

    output logic signed [DW-1:0] col_data0,
    output logic signed [DW-1:0] col_data1,
    output logic signed [DW-1:0] col_data2,
    output logic signed [DW-1:0] col_data3,
    output logic signed [DW-1:0] col_data4,
    output logic signed [DW-1:0] col_data5,
    output logic signed [DW-1:0] col_data6,
    output logic signed [DW-1:0] col_data7,
    output logic signed [DW-1:0] col_data8,
    output logic signed [DW-1:0] col_data9,
    output logic signed [DW-1:0] col_data10,
    output logic signed [DW-1:0] col_data11,
    output logic signed [DW-1:0] col_data12,
    output logic signed [DW-1:0] col_data13,
    output logic signed [DW-1:0] col_data14,
    output logic signed [DW-1:0] col_data15
);

    mem #(
        .DEPTH(IMG_H*IMG_W),
        .WIDTH(DW),
        .ADDR_W(FMAP_ADDR_W), // only needs to be as big as feature map itself.
        //this saves space because we don't need to store the flattened matrix.
        .IMG_W(IMG_W),
        .K(K),
        .OUT_W(OUT_W),
        .LANES(OUT_H*OUT_W)
    ) fmap_storage (
        .clk(clk),
        .rst_n(rst_n),
        .waddr(waddr),
        .wdata(wdata),
        .w_en(w_en),
        .tap_addr(tap_addr),
        .rdata0(col_data0),
        .rdata1(col_data1),
        .rdata2(col_data2),
        .rdata3(col_data3),
        .rdata4(col_data4),
        .rdata5(col_data5),
        .rdata6(col_data6),
        .rdata7(col_data7),
        .rdata8(col_data8),
        .rdata9(col_data9),
        .rdata10(col_data10),
        .rdata11(col_data11),
        .rdata12(col_data12),
        .rdata13(col_data13),
        .rdata14(col_data14),
        .rdata15(col_data15)
    );

endmodule



module mem #( // can now store non-square matrices
    parameter DEPTH = 64,
    parameter WIDTH = 8,
    parameter ADDR_W = $clog2(DEPTH),
    parameter IMG_W = 6,
    parameter K = 3,
    parameter OUT_W = 4,
    parameter LANES = 16,
    parameter TAP_W = $clog2(K*K)
) (
    input logic clk,
    input logic rst_n,

    input logic [ADDR_W-1:0] waddr,
    input logic signed [WIDTH-1:0] wdata,
    input logic w_en,

    input logic [TAP_W-1:0] tap_addr,

    output logic signed [WIDTH-1:0] rdata0,
    output logic signed [WIDTH-1:0] rdata1,
    output logic signed [WIDTH-1:0] rdata2,
    output logic signed [WIDTH-1:0] rdata3,
    output logic signed [WIDTH-1:0] rdata4,
    output logic signed [WIDTH-1:0] rdata5,
    output logic signed [WIDTH-1:0] rdata6,
    output logic signed [WIDTH-1:0] rdata7,
    output logic signed [WIDTH-1:0] rdata8,
    output logic signed [WIDTH-1:0] rdata9,
    output logic signed [WIDTH-1:0] rdata10,
    output logic signed [WIDTH-1:0] rdata11,
    output logic signed [WIDTH-1:0] rdata12,
    output logic signed [WIDTH-1:0] rdata13,
    output logic signed [WIDTH-1:0] rdata14,
    output logic signed [WIDTH-1:0] rdata15

);

    logic [WIDTH-1:0] memory [0:DEPTH-1];

    always @(posedge clk) begin
        if (w_en) begin
            memory[waddr] <= wdata;
        end
    end

    logic signed [WIDTH-1:0] window [0:LANES-1][0:(K*K)-1];

    generate
        for (genvar p = 0; p < LANES; p++) begin : g_lane
            for (genvar t = 0; t < K*K; t++) begin : g_tap
                localparam int OH = p / OUT_W;
                localparam int OW = p % OUT_W;
                localparam int KH = t / K;
                localparam int KW = t % K;
                localparam int A = (OH + KH) * IMG_W + (OW + KW);
                assign window[p][t] = memory[A];
            end
        end
    endgenerate

    assign rdata0 = window[0][tap_addr];
    assign rdata1 = window[1][tap_addr];
    assign rdata2 = window[2][tap_addr];
    assign rdata3 = window[3][tap_addr];
    assign rdata4 = window[4][tap_addr];
    assign rdata5 = window[5][tap_addr];
    assign rdata6 = window[6][tap_addr];
    assign rdata7 = window[7][tap_addr];
    assign rdata8 = window[8][tap_addr];
    assign rdata9 = window[9][tap_addr];
    assign rdata10 = window[10][tap_addr];
    assign rdata11 = window[11][tap_addr];
    assign rdata12 = window[12][tap_addr];
    assign rdata13 = window[13][tap_addr];
    assign rdata14 = window[14][tap_addr];
    assign rdata15 = window[15][tap_addr];
endmodule



module mac_unit #(
    parameter DW = 8,
    parameter ACC_W = 32
)(
    input logic signed [DW-1:0] a, b,
    input valid_in,
    input clear_acc,
    input clk,
    input rst_n,

    output logic signed [ACC_W-1:0] acc,
    output reg valid_out
);
    reg valid;
    reg clear;
    reg signed [(2*DW)-1:0] mult;

    always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        mult <= '0;
        valid <= 1'b0;
        clear <= 1'b0;
    end else begin
        mult <= a*b;
        valid <= valid_in;
        clear <= clear_acc;
    end
    end

    always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        acc <= '0;
        valid_out <= 1'b0;
    end else begin
        valid_out <= valid;
        if (valid) begin
            case (clear)
                1'b1: acc <= mult;
                1'b0: acc <= acc + mult;
            endcase
        end
    end
    end

endmodule
