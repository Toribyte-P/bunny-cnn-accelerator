`timescale 1ns/1ps
//
// CNN calculator / self-checking testbench for im2col_tm_16.sv
//
// Two modes:
//
//   Built-in suite (default) -- runs a set of named 3x3 convolution cases,
//   checks every output against a golden model, and prints the 14x14 map.
//
//     iverilog -g2012 -o sim src/im2col_tm_16.sv src/im2col_tm_16_tb.sv
//     ./sim
//
//   Calculator mode -- convolve your own operands and print the result.
//
//     ./sim +img=image.hex +kern=sobel.hex
//
//   Hex files hold one two's-complement 8-bit value per line, row-major:
//   256 lines for the image, 9 for the kernel. e.g. a Sobel-X kernel is
//     01 00 ff 02 00 fe 01 00 ff
//
// ACC_W is left at the RTL default of 20 on purpose. Overriding it to 32,
// as src/im2col_tb.sv does, means simulating a design that is not the one
// being synthesized.
//
module im2col_tm_16_tb;

    localparam int IMG_H    = 16;
    localparam int IMG_W    = 16;
    localparam int K        = 3;
    localparam int DW       = 8;
    localparam int ACC_W    = 20;
    localparam int NUM_MACS = 4;
    localparam int RD_W     = 32;

    localparam int OUT_H  = IMG_H - K + 1;      // 14
    localparam int OUT_W  = IMG_W - K + 1;      // 14
    localparam int LANES  = OUT_H * OUT_W;      // 196
    localparam int GROUPS = LANES / NUM_MACS;   // 49

    localparam int FMAP_ADDR_W = $clog2(IMG_H*IMG_W);   // 8
    localparam int OUT_ADDR_W  = $clog2(OUT_H*OUT_W);   // 8

    // Largest value a signed ACC_W accumulator can hold, for the headroom report.
    localparam int ACC_MAX = (1 << (ACC_W-1)) - 1;

    logic clk = 1'b0;
    logic rst_n;
    logic start, done;
    logic ld_en, ld_sel_ab;
    logic [FMAP_ADDR_W-1:0] ld_addr;
    logic signed [DW-1:0]   ld_data;
    logic rd_en;
    logic [OUT_ADDR_W-1:0]  rd_addr;
    logic signed [RD_W-1:0] rd_data;

    im2col #(
        .IMG_H(IMG_H), .IMG_W(IMG_W), .K(K), .DW(DW),
        .ACC_W(ACC_W), .NUM_MACS(NUM_MACS)
    ) dut (
        .clk(clk), .rst_n(rst_n),
        .start(start), .done(done),
        .ld_en(ld_en), .ld_sel_ab(ld_sel_ab),
        .ld_addr(ld_addr), .ld_data(ld_data),
        .rd_en(rd_en), .rd_addr(rd_addr), .rd_data(rd_data)
    );

    always #5 clk = ~clk;

    int cycle = 0;
    always @(posedge clk) cycle <= cycle + 1;

    // ---------------- operands and results ----------------
    logic signed [DW-1:0]   img  [0:IMG_H-1][0:IMG_W-1];
    logic signed [DW-1:0]   kern [0:K-1][0:K-1];
    logic signed [RD_W-1:0] hw   [0:OUT_H-1][0:OUT_W-1];
    logic signed [RD_W-1:0] gold [0:OUT_H-1][0:OUT_W-1];

    int errors = 0, ncases = 0, compute_cycles = 0, peak_acc = 0;

    // ---------------- driving the DUT ----------------
    task automatic load_image;
        for (int i = 0; i < IMG_H*IMG_W; i++) begin
            @(posedge clk);
            ld_en     <= 1'b1;
            ld_sel_ab <= 1'b0;
            ld_addr   <= FMAP_ADDR_W'(i);
            ld_data   <= img[i / IMG_W][i % IMG_W];
        end
        @(posedge clk);
        ld_en <= 1'b0;
    endtask

    // Tap t addresses kernel position (KH,KW) = (t/K, t%K) -- the same
    // row-major order the mem window generate uses.
    task automatic load_kernel;
        for (int t = 0; t < K*K; t++) begin
            @(posedge clk);
            ld_en     <= 1'b1;
            ld_sel_ab <= 1'b1;
            ld_addr   <= FMAP_ADDR_W'(t);
            ld_data   <= kern[t / K][t % K];
        end
        @(posedge clk);
        ld_en <= 1'b0;
    endtask

    task automatic run_conv;
        int t0;
        @(posedge clk);
        start <= 1'b1;
        @(posedge clk);
        start <= 1'b0;
        t0 = cycle;
        wait (done == 1'b1);
        compute_cycles = cycle - t0;
        @(posedge clk);
    endtask

    task automatic read_out;
        for (int p = 0; p < LANES; p++) begin
            rd_en   = 1'b1;
            rd_addr = OUT_ADDR_W'(p);
            #1;
            hw[p / OUT_W][p % OUT_W] = rd_data;
        end
        rd_en = 1'b0;
    endtask

    // ---------------- reference and checking ----------------
    task automatic golden_model;
        int acc;
        peak_acc = 0;
        for (int r = 0; r < OUT_H; r++)
            for (int c = 0; c < OUT_W; c++) begin
                acc = 0;
                for (int kh = 0; kh < K; kh++)
                    for (int kw = 0; kw < K; kw++)
                        acc += int'(img[r+kh][c+kw]) * int'(kern[kh][kw]);
                gold[r][c] = RD_W'(acc);
                if (acc  > peak_acc) peak_acc =  acc;
                if (-acc > peak_acc) peak_acc = -acc;
            end
    endtask

    task automatic check(input string name);
        int bad;
        bad = 0;
        for (int r = 0; r < OUT_H; r++)
            for (int c = 0; c < OUT_W; c++)
                if (hw[r][c] !== gold[r][c]) begin
                    if (bad < 5)
                        $display("      [%0d][%0d] expected %0d got %0d",
                                 r, c, gold[r][c], hw[r][c]);
                    bad++;
                end
        ncases++;
        if (bad != 0) begin
            errors++;
            $display("  FAIL  %-20s  %0d/%0d outputs wrong", name, bad, LANES);
        end else begin
            $display("  PASS  %-20s  %0d cycles, peak |acc| %0d = %0d%% of ACC_W=%0d range",
                     name, compute_cycles, peak_acc, (peak_acc*100)/ACC_MAX, ACC_W);
        end
    endtask

    task automatic print_map(input string title);
        $display("");
        $display("  %s -- %0dx%0d output map", title, OUT_H, OUT_W);
        for (int r = 0; r < OUT_H; r++) begin
            $write("   ");
            for (int c = 0; c < OUT_W; c++) $write("%7d", hw[r][c]);
            $write("\n");
        end
        $display("");
    endtask

    // ---------------- picture rendering ----------------
    // Two chars per pixel so the aspect ratio comes out roughly square.
    // Shading is by magnitude, normalised to the peak of the map being drawn,
    // so it works for signed edge maps as well as unsigned images.
    function automatic string px(input int v, input int maxv);
        int m, lvl;
        m   = (v < 0) ? -v : v;
        lvl = (maxv <= 0) ? 0 : (m * 5) / (maxv + 1);
        case (lvl)
            0:       px = "  ";
            1:       px = "..";
            2:       px = "::";
            3:       px = "**";
            default: px = "##";
        endcase
    endfunction

    task automatic print_img_ascii(input string title);
        int mx, v;
        mx = 0;
        for (int r = 0; r < IMG_H; r++)
            for (int c = 0; c < IMG_W; c++) begin
                v = int'(img[r][c]);
                if (v  > mx) mx = v;
                if (-v > mx) mx = -v;
            end
        $display("");
        $display("  %s -- %0dx%0d input", title, IMG_H, IMG_W);
        for (int r = 0; r < IMG_H; r++) begin
            $write("   ");
            for (int c = 0; c < IMG_W; c++) $write("%s", px(int'(img[r][c]), mx));
            $write("\n");
        end
    endtask

    task automatic print_out_ascii(input string title);
        int mx, v;
        mx = 0;
        for (int r = 0; r < OUT_H; r++)
            for (int c = 0; c < OUT_W; c++) begin
                v = int'(hw[r][c]);
                if (v  > mx) mx = v;
                if (-v > mx) mx = -v;
            end
        $display("");
        $display("  %s -- %0dx%0d output (peak |v| = %0d)", title, OUT_H, OUT_W, mx);
        for (int r = 0; r < OUT_H; r++) begin
            $write("   ");
            for (int c = 0; c < OUT_W; c++) $write("%s", px(int'(hw[r][c]), mx));
            $write("\n");
        end
    endtask

    task automatic run_case(input string name, input bit show);
        golden_model();
        load_image();
        load_kernel();
        run_conv();
        read_out();
        check(name);
        if (show) print_map(name);
    endtask

    // ---------------- operand generators ----------------
    task automatic set_kernel(input int k0,k1,k2,k3,k4,k5,k6,k7,k8);
        kern[0][0]=k0; kern[0][1]=k1; kern[0][2]=k2;
        kern[1][0]=k3; kern[1][1]=k4; kern[1][2]=k5;
        kern[2][0]=k6; kern[2][1]=k7; kern[2][2]=k8;
    endtask

    task automatic img_const(input int v);
        for (int r = 0; r < IMG_H; r++)
            for (int c = 0; c < IMG_W; c++) img[r][c] = v;
    endtask

    task automatic img_ramp;   // 0..63, stays positive so the map reads cleanly
        for (int r = 0; r < IMG_H; r++)
            for (int c = 0; c < IMG_W; c++) img[r][c] = (r*IMG_W + c) % 64;
    endtask

    task automatic img_vedge(input int lo, input int hi, input int at);
        for (int r = 0; r < IMG_H; r++)
            for (int c = 0; c < IMG_W; c++) img[r][c] = (c < at) ? lo : hi;
    endtask

    task automatic img_random;
        for (int r = 0; r < IMG_H; r++)
            for (int c = 0; c < IMG_W; c++) img[r][c] = $urandom_range(0, 255);
    endtask

    // Bunny in side profile, facing left: ears swept back over a low head,
    // round body, tail at the right, two feet. The 1 bits are the picture --
    // row 7 has a gap at column 4 for the eye, which shows up in the edge map.
    logic [IMG_W-1:0] bunny [0:IMG_H-1];

    task automatic img_bunny(input int bg, input int fg);
        bunny[ 0] = 16'b0000000000000000;
        bunny[ 1] = 16'b0000011000110000;
        bunny[ 2] = 16'b0000011000110000;
        bunny[ 3] = 16'b0000110001100000;
        bunny[ 4] = 16'b0000110011000000;
        bunny[ 5] = 16'b0001110110000000;
        bunny[ 6] = 16'b0001111100000000;
        bunny[ 7] = 16'b0011011100000000;
        bunny[ 8] = 16'b0111111110000000;
        bunny[ 9] = 16'b0111111111100000;
        bunny[10] = 16'b0011111111111000;
        bunny[11] = 16'b0011111111111100;
        bunny[12] = 16'b0001111111111110;
        bunny[13] = 16'b0011111111111110;
        bunny[14] = 16'b0000110000111000;
        bunny[15] = 16'b0000000000000000;
        for (int r = 0; r < IMG_H; r++)
            for (int c = 0; c < IMG_W; c++)
                img[r][c] = bunny[r][IMG_W-1-c] ? fg : bg;
    endtask

    // ---------------- calculator mode ----------------
    string img_file, kern_file;
    logic [DW-1:0] flat_img  [0:IMG_H*IMG_W-1];
    logic [DW-1:0] flat_kern [0:K*K-1];

    task automatic load_from_files;
        $readmemh(img_file,  flat_img);
        $readmemh(kern_file, flat_kern);
        for (int i = 0; i < IMG_H*IMG_W; i++) img[i/IMG_W][i%IMG_W] = flat_img[i];
        for (int t = 0; t < K*K;         t++) kern[t/K][t%K]        = flat_kern[t];
    endtask

    // ---------------- main ----------------
    initial begin
        if ($test$plusargs("vcd")) begin
            $dumpfile("im2col_tm_16.vcd");
            $dumpvars(0, im2col_tm_16_tb);
        end

        rst_n = 0; start = 0; ld_en = 0; ld_sel_ab = 0;
        ld_addr = 0; ld_data = 0; rd_en = 0; rd_addr = 0;
        repeat (2) @(posedge clk);
        rst_n = 1;

        $display("");
        $display("  im2col %0dx%0d image, %0dx%0d kernel -> %0dx%0d output",
                 IMG_H, IMG_W, K, K, OUT_H, OUT_W);
        $display("  %0d MACs, %0d groups, %0d compute cycles per convolution",
                 NUM_MACS, GROUPS, GROUPS*K*K);
        $display("");

        if ($value$plusargs("img=%s", img_file)) begin
            if (!$value$plusargs("kern=%s", kern_file)) begin
                $display("  +img= requires +kern=");
                $finish;
            end
            load_from_files();
            run_case("file input", 1);
        end else begin
            // identity: centre tap only, output is the interior of the image
            img_ramp();      set_kernel(0,0,0, 0,1,0, 0,0,0);
            run_case("identity", 0);

            // 3x3 box sum
            img_ramp();      set_kernel(1,1,1, 1,1,1, 1,1,1);
            run_case("box sum", 0);

            // Sobel X on a vertical step edge -- response only at the edge
            img_vedge(0, 100, 8);
            set_kernel(1,0,-1, 2,0,-2, 1,0,-1);
            run_case("sobel-x on edge", 0);

            // ---- bunny feature maps: one input, four kernels ----
            img_bunny(0, 100);
            print_img_ascii("bunny fmap");

            set_kernel(-1,-1,-1, -1,8,-1, -1,-1,-1);
            run_case("bunny outline", 1);
            print_out_ascii("bunny outline (laplacian)");

            set_kernel(1,0,-1, 2,0,-2, 1,0,-1);
            run_case("bunny sobel-x", 0);
            print_out_ascii("bunny sobel-x (vertical edges)");

            set_kernel(1,2,1, 0,0,0, -1,-2,-1);
            run_case("bunny sobel-y", 0);
            print_out_ascii("bunny sobel-y (horizontal edges)");

            set_kernel(1,1,1, 1,1,1, 1,1,1);
            run_case("bunny box blur", 0);
            print_out_ascii("bunny box blur");

            // Worst case for the accumulator: every product is +128*128.
            // Sum is 9*16384 = 147456, which is what ACC_W=20 was sized for.
            img_const(-128); set_kernel(-128,-128,-128, -128,-128,-128, -128,-128,-128);
            run_case("acc positive max", 0);

            // Opposite extreme: 9 * (127 * -128) = -146304
            img_const(127);  set_kernel(-128,-128,-128, -128,-128,-128, -128,-128,-128);
            run_case("acc negative max", 0);

            for (int n = 0; n < 3; n++) begin
                img_random();
                set_kernel($urandom_range(0,255), $urandom_range(0,255),
                           $urandom_range(0,255), $urandom_range(0,255),
                           $urandom_range(0,255), $urandom_range(0,255),
                           $urandom_range(0,255), $urandom_range(0,255),
                           $urandom_range(0,255));
                run_case($sformatf("random %0d", n), 0);
            end
        end

        $display("");
        if (errors == 0) $display("  ALL %0d CASES PASSED", ncases);
        else             $display("  %0d OF %0d CASES FAILED", errors, ncases);
        $display("");
        $finish;
    end

endmodule
