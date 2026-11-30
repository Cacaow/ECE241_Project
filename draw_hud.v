`timescale 1ns / 1ps
`default_nettype none

// Draws a compact opaque HUD: SCORE: nnn and COMBO: Xnnn.
module draw_hud (
    input wire clk,
    input wire resetn,
    input wire start,
    input wire [9:0] score,
    input wire [10:0] multiplier,
    output reg [7:0] x,
    output reg [6:0] y,
    output reg [8:0] color,
    output reg plot,
    output reg done
);
    localparam [8:0] HUD_BLUE = 9'b000_000_100;
    localparam [6:0] HUD_W = 7'd44;
    localparam [4:0] HUD_H = 5'd13;

    reg busy;
    reg [6:0] px;
    reg [4:0] py;
    reg [9:0] score_copy;
    reg [10:0] multiplier_copy;

    wire [3:0] score_hundreds = score_copy / 10'd100;
    wire [3:0] score_tens = (score_copy / 10'd10) % 10'd10;
    wire [3:0] score_ones = score_copy % 10'd10;
    wire [3:0] combo_hundreds = multiplier_copy / 11'd100;
    wire [3:0] combo_tens = (multiplier_copy / 11'd10) % 11'd10;
    wire [3:0] combo_ones = multiplier_copy % 11'd10;

    wire [3:0] cell_index = px / 7'd4;
    wire [2:0] glyph_row = (py < 5'd5) ? py[2:0] : (py - 5'd7);
    wire [1:0] glyph_col = px % 7'd4;
    reg [7:0] character;
    reg [2:0] glyph_bits;
    wire [2:0] pixel_bit = 3'b100 >> glyph_col;
    wire text_line = (py < 5'd5) || ((py >= 5'd7) && (py < 5'd12));
    wire glyph_on = text_line && (glyph_col < 2'd3) && ((glyph_bits & pixel_bit) != 0);

    always @* begin
        character = 8'd32;
        if (py < 5'd5) begin
            case (cell_index)
                0: character = "S";
                1: character = "C";
                2: character = "O";
                3: character = "R";
                4: character = "E";
                5: character = ":";
                7: character = 8'd48 + score_hundreds;
                8: character = 8'd48 + score_tens;
                9: character = 8'd48 + score_ones;
                default: character = 8'd32;
            endcase
        end else if ((py >= 5'd7) && (py < 5'd12)) begin
            case (cell_index)
                0: character = "C";
                1: character = "O";
                2: character = "M";
                3: character = "B";
                4: character = "O";
                5: character = ":";
                7: character = "X";
                8: character = (multiplier_copy < 11'd100) ? 8'd32 : 8'd48 + combo_hundreds;
                9: character = (multiplier_copy < 11'd10) ? 8'd32 : 8'd48 + combo_tens;
                10: character = 8'd48 + combo_ones;
                default: character = 8'd32;
            endcase
        end
    end

    function [2:0] glyph;
        input [7:0] ch;
        input [2:0] row_num;
        begin
            case (ch)
                "0": case (row_num) 0:glyph=3'b111; 1:glyph=3'b101; 2:glyph=3'b101; 3:glyph=3'b101; default:glyph=3'b111; endcase
                "1": case (row_num) 0:glyph=3'b010; 1:glyph=3'b110; 2:glyph=3'b010; 3:glyph=3'b010; default:glyph=3'b111; endcase
                "2": case (row_num) 0:glyph=3'b110; 1:glyph=3'b001; 2:glyph=3'b010; 3:glyph=3'b100; default:glyph=3'b111; endcase
                "3": case (row_num) 0:glyph=3'b110; 1:glyph=3'b001; 2:glyph=3'b010; 3:glyph=3'b001; default:glyph=3'b110; endcase
                "4": case (row_num) 0:glyph=3'b101; 1:glyph=3'b101; 2:glyph=3'b111; 3:glyph=3'b001; default:glyph=3'b001; endcase
                "5": case (row_num) 0:glyph=3'b111; 1:glyph=3'b100; 2:glyph=3'b110; 3:glyph=3'b001; default:glyph=3'b110; endcase
                "6": case (row_num) 0:glyph=3'b011; 1:glyph=3'b100; 2:glyph=3'b110; 3:glyph=3'b101; default:glyph=3'b111; endcase
                "7": case (row_num) 0:glyph=3'b111; 1:glyph=3'b001; 2:glyph=3'b010; 3:glyph=3'b010; default:glyph=3'b010; endcase
                "8": case (row_num) 0:glyph=3'b111; 1:glyph=3'b101; 2:glyph=3'b111; 3:glyph=3'b101; default:glyph=3'b111; endcase
                "9": case (row_num) 0:glyph=3'b111; 1:glyph=3'b101; 2:glyph=3'b111; 3:glyph=3'b001; default:glyph=3'b110; endcase
                "S": case (row_num) 0:glyph=3'b111; 1:glyph=3'b100; 2:glyph=3'b111; 3:glyph=3'b001; default:glyph=3'b110; endcase
                "C": case (row_num) 0:glyph=3'b011; 1:glyph=3'b100; 2:glyph=3'b100; 3:glyph=3'b100; default:glyph=3'b011; endcase
                "O": case (row_num) 0:glyph=3'b111; 1:glyph=3'b101; 2:glyph=3'b101; 3:glyph=3'b101; default:glyph=3'b111; endcase
                "R": case (row_num) 0:glyph=3'b110; 1:glyph=3'b101; 2:glyph=3'b110; 3:glyph=3'b101; default:glyph=3'b101; endcase
                "E": case (row_num) 0:glyph=3'b111; 1:glyph=3'b100; 2:glyph=3'b110; 3:glyph=3'b100; default:glyph=3'b111; endcase
                "M": case (row_num) 0:glyph=3'b101; 1:glyph=3'b111; 2:glyph=3'b111; 3:glyph=3'b101; default:glyph=3'b101; endcase
                "B": case (row_num) 0:glyph=3'b110; 1:glyph=3'b101; 2:glyph=3'b110; 3:glyph=3'b101; default:glyph=3'b110; endcase
                "X": case (row_num) 0:glyph=3'b101; 1:glyph=3'b101; 2:glyph=3'b010; 3:glyph=3'b101; default:glyph=3'b101; endcase
                ":": case (row_num) 0:glyph=3'b000; 1:glyph=3'b010; 2:glyph=3'b000; 3:glyph=3'b010; default:glyph=3'b000; endcase
                default: glyph = 3'b000;
            endcase
        end
    endfunction

    always @* begin
        glyph_bits = glyph(character, glyph_row);
    end

    always @(posedge clk) begin
        if (!resetn) begin
            busy <= 1'b0;
            px <= 7'd0;
            py <= 5'd0;
            score_copy <= 10'd0;
            multiplier_copy <= 11'd0;
            x <= 8'd0;
            y <= 7'd0;
            color <= 9'd0;
            plot <= 1'b0;
            done <= 1'b0;
        end else begin
            plot <= 1'b0;
            done <= 1'b0;
            if (start && !busy) begin
                busy <= 1'b1;
                px <= 7'd0;
                py <= 5'd0;
                score_copy <= score;
                multiplier_copy <= multiplier;
            end else if (busy) begin
                x <= 8'd2 + px;
                y <= 7'd2 + py;
                color <= glyph_on ? HUD_BLUE : 9'b111_111_111;
                plot <= 1'b1;
                if (px == HUD_W - 1'b1) begin
                    px <= 7'd0;
                    if (py == HUD_H - 1'b1) begin
                        busy <= 1'b0;
                        done <= 1'b1;
                    end else py <= py + 1'b1;
                end else px <= px + 1'b1;
            end
        end
    end
endmodule

`default_nettype wire
