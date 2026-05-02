/*
 * schoolRISCV - small RISC-V CPU 
 *
 * originally based on Sarah L. Harris MIPS CPU 
 *                   & schoolMIPS project
 * 
 * Copyright(c) 2017-2020 Stanislav Zhelnio 
 *                        Aleksandr Romanov 
 */ 

`timescale 1 ns / 100 ps

`include "sr_cpu.vh"

`ifndef SIMULATION_CYCLES
    `define SIMULATION_CYCLES 500
`endif

module sm_testbench;

    // simulation options
    parameter Tt     = 20;

    reg         clk;
    reg         rst_n;
    reg  [ 4:0] regAddr;
    wire        cpuClk;

    // ***** DUT start ************************

    lab_top lab_top
    (
        .clkIn     ( clk     ),
        .rst_n     ( rst_n   ),
        .clkDivide ( 4'b0    ),
        .clkEnable ( 1'b1    ),
        .clk       ( cpuClk  ),
        .regAddr   ( 5'b0    ),
        .regData   (         )
    );

    defparam lab_top.sm_clk_divider.bypass = 1;

    // ***** DUT  end  ************************

`ifdef ICARUS
    //iverilog memory dump init workaround
    initial $dumpvars;
    genvar k;
    for (k = 0; k < 32; k = k + 1) begin
        initial $dumpvars(0, lab_top.sm_cpu.rf.rf[k]);
    end
`endif

    // simulation init
    initial begin
        clk = 0;
        forever clk = #(Tt/2) ~clk;
    end

    initial begin
        rst_n   = 0;
        repeat (4)  @(posedge clk);
        rst_n   = 1;
    end

    task disasmInstr;

        reg [ 6:0] cmdOp;
        reg [ 4:0] rd;
        reg [ 2:0] cmdF3;
        reg [ 4:0] rs1;
        reg [ 4:0] rs2;
        reg [ 6:0] cmdF7;
        reg [31:0] immI;
        reg signed [31:0] immB;
        reg [31:0] immU;
        reg [31:0] immS;
        reg [31:0] immJ;

    begin
        cmdOp = lab_top.sm_cpu.cmdOp;
        rd    = lab_top.sm_cpu.rd;
        cmdF3 = lab_top.sm_cpu.cmdF3;
        rs1   = lab_top.sm_cpu.rs1;
        rs2   = lab_top.sm_cpu.rs2;
        cmdF7 = lab_top.sm_cpu.cmdF7;
        immI  = lab_top.sm_cpu.immI;
        immB  = lab_top.sm_cpu.immB;
        immU  = lab_top.sm_cpu.immU;
        immS  = lab_top.sm_cpu.immS;
        immJ  = lab_top.sm_cpu.immJ;

        $write("   ");
        casez( { rs2, cmdF7, cmdF3, cmdOp } )
            default : $write ("new/unknown");
            { `RVF5_ANY,       `RVF7_ADD,        `RVF3_ADD,   `RVOP_ADD   } :
                $write ("add         $%1d, $%1d, $%1d", rd, rs1, rs2);
            { `RVF5_ANY,       `RVF7_SUB,        `RVF3_SUB,   `RVOP_SUB   } :
                $write ("sub         $%1d, $%1d, $%1d", rd, rs1, rs2);
            { `RVF5_ANY,       `RVF7_XOR,        `RVF3_XOR,   `RVOP_XOR   } :
                $write ("xor         $%1d, $%1d, $%1d", rd, rs1, rs2);
            { `RVF5_ANY,       `RVF7_OR,         `RVF3_OR,    `RVOP_OR    } :
                $write ("or          $%1d, $%1d, $%1d", rd, rs1, rs2);
            { `RVF5_ANY,       `RVF7_AND,        `RVF3_AND,   `RVOP_AND   } :
                $write ("and         $%1d, $%1d, $%1d", rd, rs1, rs2);
            { `RVF5_ANY,       `RVF7_SLL,        `RVF3_SLL,   `RVOP_SLL   } :
                $write ("sll         $%1d, $%1d, $%1d", rd, rs1, rs2);
            { `RVF5_ANY,       `RVF7_SRL,        `RVF3_SRL,   `RVOP_SRL   } :
                $write ("srl         $%1d, $%1d, $%1d", rd, rs1, rs2);
            { `RVF5_ANY,       `RVF7_SRA,        `RVF3_SRA,   `RVOP_SRA   } :
                $write ("sra         $%1d, $%1d, $%1d", rd, rs1, rs2);
            { `RVF5_ANY,       `RVF7_SLT,        `RVF3_SLT,   `RVOP_SLT   } :
                $write ("slt         $%1d, $%1d, $%1d", rd, rs1, rs2);
            { `RVF5_ANY,       `RVF7_SLTU,       `RVF3_SLTU,  `RVOP_SLTU  } :
                $write ("sltu        $%1d, $%1d, $%1d", rd, rs1, rs2);

            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_ADDI,  `RVOP_ADDI  } :
                $write ("addi        $%1d, $%1d, %1d", rd, rs1, immI);
            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_XORI,  `RVOP_XORI  } :
                $write ("xori        $%1d, $%1d, %1d", rd, rs1, immI);
            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_ORI,   `RVOP_ORI   } :
                $write ("ori         $%1d, $%1d, %1d", rd, rs1, immI);
            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_ANDI,  `RVOP_ANDI  } :
                $write ("andi        $%1d, $%1d, %1d", rd, rs1, immI);
            { `RVF5_ANY,       `RVF7_SLLI,       `RVF3_SLLI,  `RVOP_SLLI  } :
                $write ("slli        $%1d, $%1d, %1d", rd, rs1, rs2);
            { `RVF5_ANY,       `RVF7_SRLI,       `RVF3_SRLI,  `RVOP_SRLI  } :
                $write ("srli        $%1d, $%1d, %1d", rd, rs1, rs2);
            { `RVF5_ANY,       `RVF7_SRAI,       `RVF3_SRAI,  `RVOP_SRAI  } :
                $write ("srai        $%1d, $%1d, %1d", rd, rs1, rs2);
            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_SLTI,  `RVOP_SLTI  } :
                $write ("slti        $%1d, $%1d, %1d", rd, rs1, immI);
            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_SLTIU, `RVOP_SLTIU } :
                $write ("sltiu       $%1d, $%1d, %1d", rd, rs1, immI);

            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_LB,    `RVOP_LOAD  } :
                $write ("lb          $%1d, %d($%1d)",  rd, immI, rs1);
            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_LH,    `RVOP_LOAD  } :
                $write ("lh          $%1d, %d($%1d)",  rd, immI, rs1);
            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_LW,    `RVOP_LOAD  } :
                $write ("lw          $%1d, %d($%1d)",  rd, immI, rs1);
            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_LBU,   `RVOP_LOAD  } :
                $write ("lbu         $%1d, %d($%1d)",  rd, immI, rs1);
            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_LHU,   `RVOP_LOAD  } :
                $write ("lhu         $%1d, %d($%1d)",  rd, immI, rs1);
            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_SB,    `RVOP_STORE } :
                $write ("sb          $%1d, %d($%1d)",  rd, immS, rs1);
            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_SH,    `RVOP_STORE } :
                $write ("sh          $%1d, %d($%1d)",  rd, immS, rs1);
            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_SW,    `RVOP_STORE } :
                $write ("sw          $%1d, %d($%1d)",  rd, immS, rs1);

            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_BEQ,   `RVOP_BNCH  } :
                $write ("beq         $%1d, $%1d, %1d", rs1, rs2, immB);
            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_BNE,   `RVOP_BNCH  } :
                $write ("bne         $%1d, $%1d, %1d", rs1, rs2, immB);
            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_BLT,   `RVOP_BNCH  } :
                $write ("blt         $%1d, $%1d, %1d", rs1, rs2, immB);
            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_BGE,   `RVOP_BNCH  } :
                $write ("bge         $%1d, $%1d, %1d", rs1, rs2, immB);
            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_BLTU,  `RVOP_BNCH  } :
                $write ("bltu        $%1d, $%1d, %1d", rs1, rs2, immB);
            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_BGEU,  `RVOP_BNCH  } :
                $write ("bgeu        $%1d, $%1d, %1d", rs1, rs2, immB);

            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_ANY,   `RVOP_JAL   } :
                $write ("jal         $%1d, %1d",       rd, immJ);
            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_JALR,  `RVOP_JALR  } :
                $write ("jalr        $%1d, $%1d, %1d", rd, rs1, immI);

            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_ANY,   `RVOP_LUI   } :
                $write ("lui         $%1d, 0x%8h",     rd, immU);
            { `RVF5_ANY,       `RVF7_ANY,        `RVF3_ANY,   `RVOP_AUIPC } :
                $write ("auipc       $%1d, 0x%8h",     rd, immU);

            { `RVF5_ANY,       `RVF7_AES32DSI,   `RVF3_AES,   `RVOP_AES   } :
                $write ("aes32dsi    $%1d, $%1d, $%1d, %1d", rd, rs1, rs2, cmdF7[6:5]);
            { `RVF5_ANY,       `RVF7_AES32DSMI,  `RVF3_AES,   `RVOP_AES   } :
                $write ("aes32dsmi   $%1d, $%1d, $%1d, %1d", rd, rs1, rs2, cmdF7[6:5]);
            { `RVF5_ANY,       `RVF7_AES32ESI,   `RVF3_AES,   `RVOP_AES   } :
                $write ("aes32esi    $%1d, $%1d, $%1d, %1d", rd, rs1, rs2, cmdF7[6:5]);
            { `RVF5_ANY,       `RVF7_AES32ESMI,  `RVF3_AES,   `RVOP_AES   } :
                $write ("aes32esmi   $%1d, $%1d, $%1d, %1d", rd, rs1, rs2, cmdF7[6:5]);

            { `RVF5_SHA256SIG0,`RVF7_SHA256,     `RVF3_SHA256,`RVOP_SHA256} :
                $write ("sha256sig0  $%1d, $%1d", rd, rs1);
            { `RVF5_SHA256SIG1,`RVF7_SHA256,     `RVF3_SHA256,`RVOP_SHA256} :
                $write ("sha256sig1  $%1d, $%1d", rd, rs1);
            { `RVF5_SHA256SUM0,`RVF7_SHA256,     `RVF3_SHA256,`RVOP_SHA256} :
                $write ("sha256sum0  $%1d, $%1d", rd, rs1);
            { `RVF5_SHA256SUM1,`RVF7_SHA256,     `RVF3_SHA256,`RVOP_SHA256} :
                $write ("sha256sum1  $%1d, $%1d", rd, rs1);

            { `RVF5_ANY,       `RVF7_SHA512SIG0H,`RVF3_SHA512,`RVOP_SHA512} :
                $write ("sha512sig0h $%1d, $%1d, $%1d", rd, rs1, rs2);
            { `RVF5_ANY,       `RVF7_SHA512SIG0L,`RVF3_SHA512,`RVOP_SHA512} :
                $write ("sha512sig0l $%1d, $%1d, $%1d", rd, rs1, rs2);
            { `RVF5_ANY,       `RVF7_SHA512SIG1H,`RVF3_SHA512,`RVOP_SHA512} :
                $write ("sha512sig1h $%1d, $%1d, $%1d", rd, rs1, rs2);
            { `RVF5_ANY,       `RVF7_SHA512SIG1L,`RVF3_SHA512,`RVOP_SHA512} :
                $write ("sha512sig1l $%1d, $%1d, $%1d", rd, rs1, rs2);
            { `RVF5_ANY,       `RVF7_SHA512SUM0R,`RVF3_SHA512,`RVOP_SHA512} :
                $write ("sha512sum0r $%1d, $%1d, $%1d", rd, rs1, rs2);
            { `RVF5_ANY,       `RVF7_SHA512SUM1R,`RVF3_SHA512,`RVOP_SHA512} :
                $write ("sha512sum1r $%1d, $%1d, $%1d", rd, rs1, rs2);
        endcase
    end
    endtask


    //simulation debug output
    integer cycle; initial cycle = 0;

    always @ (posedge clk)
    begin
        $write ("%5d  pc = %2h instr = %h   a0 = 0x%8h",
                  cycle, lab_top.sm_cpu.pc, lab_top.sm_cpu.instr, lab_top.sm_cpu.rf.rf[10]);
        // $display("imV=%b imR=%b imRv=%b imData=%h | ic_be_v=%b ic_be_r=%b ic_be_rv=%b ic_be_addr=%h ic_be_data=%h | instr_valid=%b im_pending=%b",
        //         lab_top.sm_cpu.imValid,
        //         lab_top.sm_cpu.imReady,
        //         lab_top.sm_cpu.imRvalid,
        //         lab_top.sm_cpu.imData,
        //         lab_top.ic_be_valid,
        //         lab_top.ic_be_ready,
        //         lab_top.ic_be_rvalid,
        //         lab_top.ic_be_addr,
        //         lab_top.ic_be_rdata,
        //         lab_top.sm_cpu.instr_valid,
        //         lab_top.sm_cpu.im_pending);

        // $display("%4d pc=%08x instr=%08x iv=%b | a0=%08x t0=%08x | wdSrc=%0d isL=%b isS=%b commit=%b lp=%b | dA=%08x dW=%08x dR=%08x wstrb=%04b dV=%b dRdy=%b dRv=%b fire=%b wd3=%08x",
        //             cycle,
        //             lab_top.sm_cpu.pc,
        //             lab_top.sm_cpu.instr,
        //             lab_top.sm_cpu.instr_valid,
        //             lab_top.sm_cpu.rf.rf[10],
        //             lab_top.sm_cpu.rf.rf[5],
        //             lab_top.sm_cpu.wdSrc,
        //             lab_top.sm_cpu.is_load,
        //             lab_top.sm_cpu.is_store,
        //             lab_top.sm_cpu.commit,
        //             lab_top.sm_cpu.load_pending,
        //             lab_top.sm_cpu.dmAddr,
        //             lab_top.sm_cpu.dmDataW,
        //             lab_top.sm_cpu.dmDataR,
        //             lab_top.sm_cpu.dmWstrb,
        //             lab_top.sm_cpu.dmValid,
        //             lab_top.sm_cpu.dmReady,
        //             lab_top.sm_cpu.dmRvalid,
        //             lab_top.sm_cpu.dm_fire,
        //             lab_top.sm_cpu.wd3);

        // $display("    D$-BE: v=%b r=%b rv=%b addr=%08x wstrb=%04b wdata=%08x rdata=%08x",
        //             lab_top.<dcache_or_backend_path>.valid,
        //             lab_top.<dcache_or_backend_path>.ready,
        //             lab_top.<dcache_or_backend_path>.rvalid,
        //             lab_top.<dcache_or_backend_path>.addr,
        //             lab_top.<dcache_or_backend_path>.wstrb,
        //             lab_top.<dcache_or_backend_path>.wdata,
        //             lab_top.<dcache_or_backend_path>.rdata);

        disasmInstr();

        $write("\n");

        cycle = cycle + 1;

        if (cycle > `SIMULATION_CYCLES)
        begin
            cycle = 0;
            $display ("Timeout");
            $stop;
        end
    end

endmodule
