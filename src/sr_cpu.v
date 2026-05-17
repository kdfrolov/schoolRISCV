/*
 * schoolRISCV - small RISC-V CPU
 *
 * originally based on Sarah L. Harris MIPS CPU
 *                   & schoolMIPS project
 */

`include "sr_cpu.vh"

module sr_cpu
(
    input           clk,
    input           rst_n,

    input           hold_ext_i,

    input   [ 4:0]  regAddr,
    output  [31:0]  regData,

    // Instruction memory / IOb-like read interface
    output  [31:0]  imAddr,
    output          imValid,
    input           imReady,
    input           imRvalid,
    input   [31:0]  imData,

    // Data memory / IOb-like interface
    output  [31:0]  dmAddr,
    output  [31:0]  dmDataW,
    output  [ 3:0]  dmWstrb,
    output          dmValid,
    input           dmReady,
    input           dmRvalid,
    input   [31:0]  dmDataR
);

    // ============================================================
    // Fetch state
    // ============================================================
    reg  [31:0] pc;
    reg  [31:0] instr_reg;
    reg         instr_valid;
    reg         im_pending;
    reg         load_pending;

    wire [31:0] instr = instr_valid ? instr_reg : 32'b0;

    assign imAddr  = pc;
    assign imValid = ~hold_ext_i & ~instr_valid & ~im_pending;

    wire im_fire = imValid & imReady;
    wire im_take = imRvalid & (im_pending | im_fire);

    // ============================================================
    // Decode
    // ============================================================
    wire [ 6:0] cmdOp;
    wire [ 4:0] rd;
    wire [ 2:0] cmdF3;
    wire [ 4:0] rs1;
    wire [ 4:0] rs2;
    wire [ 6:0] cmdF7;
    wire [31:0] immI;
    wire [31:0] immB;
    wire [31:0] immU;
    wire [31:0] immS;
    wire [31:0] immJ;

    sr_decode id (
        .instr      ( instr   ),
        .cmdOp      ( cmdOp   ),
        .rd         ( rd      ),
        .cmdF3      ( cmdF3   ),
        .rs1        ( rs1     ),
        .rs2        ( rs2     ),
        .cmdF7      ( cmdF7   ),
        .immI       ( immI    ),
        .immB       ( immB    ),
        .immU       ( immU    ),
        .immS       ( immS    ),
        .immJ       ( immJ    )
    );

    // ============================================================
    // Register file
    // ============================================================
    wire [31:0] rd0;
    wire [31:0] rd1;
    wire [31:0] rd2;
    reg  [31:0] wd3;

    wire        regWrite_ctrl;
    wire        regWrite_rf;

    sm_register_file rf (
        .clk        ( clk         ),
        .rst_n      ( rst_n       ),
        .a0         ( regAddr     ),
        .a1         ( rs1         ),
        .a2         ( rs2         ),
        .a3         ( rd          ),
        .rd0        ( rd0         ),
        .rd1        ( rd1         ),
        .rd2        ( rd2         ),
        .wd3        ( wd3         ),
        .we3        ( regWrite_rf )
    );

    assign regData = (regAddr != 0) ? rd0 : pc;

    // ============================================================
    // ALU
    // ============================================================
    wire        aluZero;
    wire        aluSrc1;
    wire [ 1:0] aluSrc2;
    wire [ 3:0] aluControl;

    wire [31:0] aluSrc1In = aluSrc1 ? pc : rd1;
    reg  [31:0] aluSrc2In;
    wire [31:0] aluResult;

    always @(*) begin
        case (aluSrc2)
            `ALU_SRC2_RD2  : aluSrc2In = rd2;
            `ALU_SRC2_IMMI : aluSrc2In = immI;
            `ALU_SRC2_IMMS : aluSrc2In = immS;
            `ALU_SRC2_IMMU : aluSrc2In = immU;
            default        : aluSrc2In = rd2;
        endcase
    end

    sr_alu alu (
        .srcA       ( aluSrc1In   ),
        .srcB       ( aluSrc2In   ),
        .oper       ( aluControl  ),
        .zero       ( aluZero     ),
        .result     ( aluResult   )
    );

    // ============================================================
    // Crypto
    // ============================================================
    wire [20:0] cryptMode;
    wire [31:0] cryResult;
    wire        pc_hold;
    wire        core_hold;

    assign core_hold = pc_hold | hold_ext_i;

    riscv_crypto_fu_rv32 crypto_module (
        .g_clk             ( clk           ),
        .g_resetn          ( rst_n         ),

        .valid             ( 1'b1                   ),
        .rs1               ( rd1                    ),
        .rs2               ( rd2                    ),
        .imm               ( {2'b00, instr[31:30]}  ),

        .op_lut4lo         ( cryptMode[ 0] ),
        .op_lut4hi         ( cryptMode[ 1] ),
        .op_lut4           ( cryptMode[ 2] ),
        .op_saes32_encs    ( cryptMode[ 3] ),
        .op_saes32_encsm   ( cryptMode[ 4] ),
        .op_saes32_decs    ( cryptMode[ 5] ),
        .op_saes32_decsm   ( cryptMode[ 6] ),
        .op_ssha256_sig0   ( cryptMode[ 7] ),
        .op_ssha256_sig1   ( cryptMode[ 8] ),
        .op_ssha256_sum0   ( cryptMode[ 9] ),
        .op_ssha256_sum1   ( cryptMode[10] ),
        .op_ssha512_sum0r  ( cryptMode[11] ),
        .op_ssha512_sum1r  ( cryptMode[12] ),
        .op_ssha512_sig0l  ( cryptMode[13] ),
        .op_ssha512_sig0h  ( cryptMode[14] ),
        .op_ssha512_sig1l  ( cryptMode[15] ),
        .op_ssha512_sig1h  ( cryptMode[16] ),
        .op_ssm3_p0        ( cryptMode[17] ),
        .op_ssm3_p1        ( cryptMode[18] ),
        .op_ssm4_ks        ( cryptMode[19] ),
        .op_ssm4_ed        ( cryptMode[20] ),

        .rd                ( cryResult     )
    );

    // ============================================================
    // Control
    // ============================================================
    wire [ 1:0] pcSrc1;
    wire        pcSrc2;
    wire [ 2:0] wdSrc;
    wire        dmWe;
    wire        dmSign;
    wire        op_byte;
    wire        op_half;
    wire        op_word;

    sr_control control_unit (
        .clk        ( clk           ),
        .rst_n      ( rst_n         ),

        .cmdOp      ( cmdOp         ),
        .cmdF3      ( cmdF3         ),
        .cmdF7      ( cmdF7         ),
        .cmdF5_rs2  ( rs2           ),
        .aluZero    ( aluZero       ),

        .hold       ( pc_hold       ),
        .regWrite   ( regWrite_ctrl ),

        .aluSrc1    ( aluSrc1       ),
        .aluSrc2    ( aluSrc2       ),
        .aluControl ( aluControl    ),
        .pcSrc1     ( pcSrc1        ),
        .pcSrc2     ( pcSrc2        ),
        .wdSrc      ( wdSrc         ),

        .dmWe       ( dmWe          ),
        .dmSign     ( dmSign        ),
        .dmOpByte   ( op_byte       ),
        .dmOpHalf   ( op_half       ),
        .dmOpWord   ( op_word       ),

        .cryptMode  ( cryptMode     )
    );

    // ============================================================
    // PC next
    // ============================================================
    reg  [31:0] pcSrc1In;
    wire [31:0] pcSrc2In = pcSrc2 ? rd1 : pc;
    wire        is_jalr  = (pcSrc1 == `PC_SRC1_IMMI) && (pcSrc2 == `PC_SRC2_RD1);
    wire [31:0] pcTargetRaw = pcSrc1In + pcSrc2In;
    wire [31:0] pcNext = is_jalr ? {pcTargetRaw[31:1], 1'b0} : pcTargetRaw;

    always @(*) begin
        case (pcSrc1)
            `PC_SRC1_4    : pcSrc1In = 32'h00000004;
            `PC_SRC1_IMMB : pcSrc1In = immB;
            `PC_SRC1_IMMJ : pcSrc1In = immJ;
            `PC_SRC1_IMMI : pcSrc1In = immI;
            default       : pcSrc1In = 32'h00000004;
        endcase
    end

    // ============================================================
    // Data memory formatting
    // ============================================================
    assign dmAddr = aluResult;

    wire [1:0] dm_byte_off = dmAddr[1:0];

    reg [31:0] dmDataW_shifted;
    reg [ 3:0] wstrb_raw;

    always @(*) begin
        dmDataW_shifted = rd2;
        wstrb_raw       = 4'b1111;

        if (op_byte) begin
            case (dm_byte_off)
                2'b00: begin dmDataW_shifted = {24'b0,            rd2[ 7:0]}; wstrb_raw = 4'b0001; end
                2'b01: begin dmDataW_shifted = {16'b0, rd2[ 7:0],  8'b0   }; wstrb_raw = 4'b0010; end
                2'b10: begin dmDataW_shifted = { 8'b0, rd2[ 7:0], 16'b0   }; wstrb_raw = 4'b0100; end
                2'b11: begin dmDataW_shifted = {       rd2[ 7:0], 24'b0   }; wstrb_raw = 4'b1000; end
            endcase
        end else if (op_half) begin
            case (dm_byte_off[1])
                1'b0: begin dmDataW_shifted = {16'b0, rd2[15:0]}; wstrb_raw = 4'b0011; end
                1'b1: begin dmDataW_shifted = {rd2[15:0], 16'b0}; wstrb_raw = 4'b1100; end
            endcase
        end else begin
            dmDataW_shifted = rd2;
            wstrb_raw       = 4'b1111;
        end
    end

    assign dmDataW = dmDataW_shifted;

    wire is_load  = instr_valid && (wdSrc == `WD_SRC_MEM) && ~dmWe;
    wire is_store = instr_valid && dmWe;

    assign dmWstrb = is_store ? wstrb_raw : 4'b0000;
    assign dmValid = ~hold_ext_i && instr_valid && ((is_load && ~load_pending) || is_store);

    wire dm_fire = dmValid && dmReady;

    // ============================================================
    // Data memory read extraction / sign extension
    // ============================================================
    reg [31:0] dm_extracted;
    reg [31:0] dm_rdata_ext;

    always @(*) begin
        dm_extracted = dmDataR;

        if (op_byte) begin
            case (dm_byte_off)
                2'b00: dm_extracted = {24'b0, dmDataR[ 7: 0]};
                2'b01: dm_extracted = {24'b0, dmDataR[15: 8]};
                2'b10: dm_extracted = {24'b0, dmDataR[23:16]};
                2'b11: dm_extracted = {24'b0, dmDataR[31:24]};
            endcase
        end else if (op_half) begin
            case (dm_byte_off[1])
                1'b0: dm_extracted = {16'b0, dmDataR[15: 0]};
                1'b1: dm_extracted = {16'b0, dmDataR[31:16]};
            endcase
        end else begin
            dm_extracted = dmDataR;
        end
    end

    always @(*) begin
        dm_rdata_ext = dm_extracted;

        if (op_byte) begin
            dm_rdata_ext = dmSign
                ? {{24{dm_extracted[7]}},  dm_extracted[7:0]}
                : dm_extracted;
        end else if (op_half) begin
            dm_rdata_ext = dmSign
                ? {{16{dm_extracted[15]}}, dm_extracted[15:0]}
                : dm_extracted;
        end
    end

    // ============================================================
    // Writeback / commit
    // ============================================================
    wire load_data_now = is_load && dm_fire && dmRvalid;
    wire load_resp     = load_pending && dmRvalid;
    wire load_done     = load_data_now || load_resp;
    wire store_done    = is_store && dm_fire;
    wire exec_done     = instr_valid && ~is_load && ~is_store && ~core_hold;
    wire commit        = exec_done || store_done || load_done;

    always @(*) begin
        case (wdSrc)
            `WD_SRC_ALU   : wd3 = aluResult;
            `WD_SRC_MEM   : wd3 = dm_rdata_ext;
            `WD_SRC_IMMU  : wd3 = immU;
            `WD_SRC_PC4   : wd3 = pc + 4;
            `WD_SRC_CRYPT : wd3 = cryResult;
            default       : wd3 = aluResult;
        endcase
    end

    assign regWrite_rf = commit && regWrite_ctrl;

    // ============================================================
    // Sequential control
    // ============================================================
    always @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            pc           <= 32'b0;
            instr_reg    <= 32'b0;
            instr_valid  <= 1'b0;
            im_pending   <= 1'b0;
            load_pending <= 1'b0;
        end else begin
            if (im_fire)
                im_pending <= 1'b1;

            if (im_take)
                im_pending <= 1'b0;

            if (is_load && dm_fire && ~dmRvalid)
                load_pending <= 1'b1;

            if (load_resp)
                load_pending <= 1'b0;

            if (commit) begin
                pc           <= pcNext;
                load_pending <= 1'b0;

                if (im_take) begin
                    instr_reg   <= imData;
                    instr_valid <= 1'b1;
                end else begin
                    instr_valid <= 1'b0;
                end
            end else if (im_take) begin
                instr_reg   <= imData;
                instr_valid <= 1'b1;
            end
        end
    end

endmodule


module sr_alu
(
    input      [31:0] srcA,
    input      [31:0] srcB,
    input      [ 3:0] oper,
    output            zero,
    output reg [31:0] result
);
    always @ (*) begin
        case (oper)
            default   : result = srcA + srcB;
            `ALU_ADD  : result = srcA + srcB;
            `ALU_OR   : result = srcA | srcB;
            `ALU_SRL  : result = srcA >> srcB[4:0];
            `ALU_LTU  : result = (srcA < srcB) ? 1 : 0;
            `ALU_SUB  : result = srcA - srcB;
            `ALU_XOR  : result = srcA ^ srcB;
            `ALU_AND  : result = srcA & srcB;
            `ALU_SLL  : result = srcA << srcB[4:0];
            `ALU_SRA  : result = $signed(srcA) >>> srcB[4:0];
            `ALU_LT   : result = ($signed(srcA) < $signed(srcB)) ? 1 : 0;
        endcase
    end

    assign zero   = (result == 0);
endmodule

module sm_register_file
(
    input         clk,
    input         rst_n,
    input  [ 4:0] a0,
    input  [ 4:0] a1,
    input  [ 4:0] a2,
    input  [ 4:0] a3,
    output [31:0] rd0,
    output [31:0] rd1,
    output [31:0] rd2,
    input  [31:0] wd3,
    input         we3
);
    reg [31:0] rf [31:0];
    integer i;

    assign rd0 = (a0 != 0) ? rf [a0] : 32'b0;
    assign rd1 = (a1 != 0) ? rf [a1] : 32'b0;
    assign rd2 = (a2 != 0) ? rf [a2] : 32'b0;

    always @ (posedge clk or negedge rst_n)
        if(~rst_n)
            for (i = 0; i < 32; i = i + 1)
                rf[i] <= 32'b0;
        else
            if(we3) rf [a3] <= wd3;

endmodule
