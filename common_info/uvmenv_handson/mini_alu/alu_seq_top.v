module alu_seq_top (
    input            clk,      // Reloj del sistema
    input            rst_n,    // Reset asíncrono activo en bajo
    input      [2:0] op,       // Selector de operaciones (3 bits)
    input      [2:0] x,        // Operando A (3 bits)
    input      [2:0] y,        // Operando B (3 bits)
    output     [6:0] leds,     // Salida al display de 7 segmentos
    output reg [3:0] alu_reg   // Registro de salida [3]=Cout/0, [2:0]=Resultado
);

    // =========================================================================
    // SECCIÓN 1: Unidad Aritmética (ADD / SUB)
    // [Versión con resta optimizada que se puede deducir a partir de lo visto 
    // en la sesión]
    // =========================================================================
    // op[0] se reutiliza:
    //   - Si op[0] == 0: y_conditioned = y, cin = 0 -> Suma (x + y + 0)
    //   - Si op[0] == 1: y_conditioned = ~y, cin = 1 -> Resta (x + ~y + 1)
    wire [2:0] y_conditioned;
    wire       cin_val;
    wire [2:0] sum_out;
    wire       cout_out;

    assign y_conditioned = y ^ {3{op[0]}};
    assign cin_val       = op[0];

    // Se utiliza el sumador de N bits, como este tiene el parámetro WIDTH,
    // entonces se puede utilizar para hacer un sumador de cualquier ancho.
    // [Descripción estructual]
    adder_nbit #(.WIDTH(3)) u_adder_3bit (
        .x    (x),
        .y    (y_conditioned),
        .cin  (cin_val),
        .s    (sum_out),
        .cout (cout_out)
    );

    // =========================================================================
    // SECCIÓN 2: Guías para Tarea - Operaciones Lógicas
    // =========================================================================
    // [TAREA]: Descomentar las siguientes líneas para calcular cada operación:
    // [Recordar que la palabra reservada "wire" es para "conectar un cable"]
    // wire [2:0] logic_and  = x & y;
    // wire [2:0] logic_or   = x | y;
    // wire [2:0] logic_xor  = x ^ y;
    // wire [2:0] logic_nand = ~(x & y);
    // wire [2:0] logic_nor  = ~(x | y);

    // =========================================================================
    // SECCIÓN 3: Multiplexor de Selección
    // =========================================================================
    reg [3:0] alu_comb;

    always @(*) begin
        case (op)
            // Operaciones Aritméticas (implementadas son el sumador de N bits)
            3'b000: alu_comb = {cout_out, sum_out}; // ADD
            3'b001: alu_comb = {cout_out, sum_out}; // SUB

            // =================================================================
            // [TAREA]: Reemplazar 4'b0000 asignando {1'b0, logic_xxx} a cada caso:
            // =================================================================
            3'b010: alu_comb = 4'b0000; // TAREA: Asignar {1'b0, logic_and}
            3'b011: alu_comb = 4'b0000; // TAREA: Asignar {1'b0, logic_or}
            3'b100: alu_comb = 4'b0000; // TAREA: Asignar {1'b0, logic_xor}
            3'b101: alu_comb = 4'b0000; // TAREA: Asignar {1'b0, logic_nand}
            3'b110: alu_comb = 4'b0000; // TAREA: Asignar {1'b0, logic_nor}

            default: alu_comb = 4'b0000;
        endcase
    end

    // =========================================================================
    // SECCIÓN 4: Etapa Secuencial (Flip-Flops con Reset Asíncrono activo en bajo)
    // =========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            alu_reg <= 4'b0000;
        end else begin
            alu_reg <= alu_comb;
        end
    end

    // =========================================================================
    // SECCIÓN 5: Visualización en Display de 7 Segmentos
    // =========================================================================
    decoder7seg u_decoder7seg (
        .hex  (alu_reg),
        .leds (leds)
    );

endmodule


