`timescale 1ns/1ps

module im2col_tb;

    localparam IMG_H = 6;
    localparam IMG_W = 6;
    localparam K     = 3;
    localparam DW    = 8;
    localparam ACC_W = 32;

    localparam OUT_H = IMG_H-K+1;
    localparam OUT_W = IMG_W-K+1;

    localparam FMAP_ADDR_W = $clog2(IMG_H*IMG_W);

    logic clk;
    logic rst_n;
    logic start;
    logic done;

    logic ld_en;
    logic ld_sel_ab;
    logic [FMAP_ADDR_W-1:0] ld_addr;
    logic signed [DW-1:0] ld_data;

    logic rd_en;
    logic [$clog2(OUT_H*OUT_W)-1:0] rd_addr;
    logic signed [ACC_W-1:0] rd_data;

    im2col #(
        .IMG_H(IMG_H),
        .IMG_W(IMG_W),
        .K(K),
        .DW(DW),
        .ACC_W(ACC_W)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .done(done),
        .ld_en(ld_en),
        .ld_sel_ab(ld_sel_ab),
        .ld_addr(ld_addr),
        .ld_data(ld_data),
        .rd_en(rd_en),
        .rd_addr(rd_addr),
        .rd_data(rd_data)
    );

    initial clk = 0;
    always #5 clk = ~clk;

    task load_image;
        integer i;
        begin
            for (i=0; i<36; i=i+1) begin
                @(posedge clk);
                ld_en      <= 1'b1;
                ld_sel_ab  <= 1'b0;
                ld_addr    <= i;
                ld_data    <= i+1;
            end
            @(posedge clk);
            ld_en <= 1'b0;
        end
    endtask

    task load_kernel;
        integer i;
        begin
            for (i=0; i<9; i=i+1) begin
                @(posedge clk);
                ld_en      <= 1'b1;
                ld_sel_ab  <= 1'b1;
                ld_addr    <= i;
                ld_data    <= i+1;
            end
            @(posedge clk);
            ld_en <= 1'b0;
        end
    endtask

    integer r,c,krow,kcol,out_idx;
    integer expected;
    integer pixel;
    integer weight;

    initial begin

        $dumpfile("im2col.vcd");
        $dumpvars(0,im2col_tb);

        rst_n     = 0;
        start     = 0;
        ld_en     = 0;
        ld_sel_ab = 0;
        ld_addr   = 0;
        ld_data   = 0;
        rd_en     = 0;
        rd_addr   = 0;

        repeat(2) @(posedge clk);
        rst_n = 1;

        load_image();
        load_kernel();

        @(posedge clk);
        start <= 1'b1;
        @(posedge clk);
        start <= 1'b0;

        wait(done == 1'b1);
        @(posedge clk);

        out_idx = 0;

        for (r=0; r<OUT_H; r=r+1) begin
            for (c=0; c<OUT_W; c=c+1) begin

                expected = 0;

                for (krow=0; krow<K; krow=krow+1) begin
                    for (kcol=0; kcol<K; kcol=kcol+1) begin

                        pixel  = (r+krow)*IMG_W + (c+kcol) + 1;
                        weight = krow*K + kcol + 1;

                        expected = expected + pixel*weight;
                    end
                end

                rd_en   = 1'b1;
                rd_addr = out_idx;
                #1;

                if (rd_data !== expected) begin
                    $display("FAIL output %0d expected=%0d got=%0d",
                              out_idx, expected, rd_data);
                    $fatal;
                end
                else begin
                    $display("PASS output %0d value=%0d", out_idx, rd_data);
                end

                out_idx = out_idx + 1;
            end
        end

        $display("ALL IM2COL ACCELERATOR TESTS PASSED");
        $finish;
    end
endmodule
