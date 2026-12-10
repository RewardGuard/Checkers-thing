############################
###    COMPONENT FILE    ###
############################

# ====================
# Python imports
# ====================
import sys
import copy
import ctypes # Used if you define a __do_with_verilator()
from pyuvm import uvm_analysis_port, uvm_sequence_item

# ====================
# UVMEnv imports
# ====================
from utils import to_bin_repr
from RefModel import RefModel


class RefDefault(RefModel):
    def __init__(self, name, parent, abstract_param='default'):
        super().__init__(name, parent, abstract_param)
        self.__transaction = None
        # Uncomment the next two lines if you will use a verilated reference model
        ###self.__sim = ctypes.CDLL('../RTLRef/SOME_RTL_MODEL_DIRECTORY/libmodel.so')
        ###self.__sim.init()


    def build_phase(self):
        super().build_phase()
        self.send = uvm_analysis_port('send_refmodel', self)

    def set(self, transaction: uvm_sequence_item):
        self.__transaction = copy.copy(transaction)

        # Use __do_with_python or __do_with_verilator
        self.__do_with_python()
        self.send.write(self.__transaction)


    def __do_with_python(self):
        ''' Write here your Python model handling '''

        ref = MiniAluRef()

        result = ref.compute_expected_reg(
            self.__transaction.op,
            self.__transaction.x,
            self.__transaction.y
        )

        decode = ref.decode_7_segments(result)

        # All you need to analyse is to assign results to transaction signals, i.e.:
        # self.__transaction.SIGNAL = to_bin_repr(SIGNAL, SIGNAL_SIZE)
        # Where SIGNAL_SIZE is auto written by UVMEnv.
        self.__transaction.leds = to_bin_repr(decode, 7)
        self.__transaction.alu_reg = to_bin_repr(result, 4)


    def __do_with_verilator(self):
        ''' Write here your Verilated model handling '''

        # ====================================================
        # Send signals to verilated reference model and get the results like this:
        # self.__sim.set_a(self.a)
        # self.__sim.set_b(self.b)
        # sum = self.__sim.get_sum()
        # ====================================================

        # All you need to analyse is to assign results to transaction signals, i.e.:
        # self.__transaction.SIGNAL = to_bin_repr(CALCULATED_VALUE, SIGNAL_SIZE)
        # Where SIGNAL_SIZE is auto written by UVMEnv.
        self.__transaction.leds = to_bin_repr(0000000000000000, 7)
        self.__transaction.alu_reg = to_bin_repr(0000000000000000, 4)



sys.modules[__name__] = RefDefault




class MiniAluRef:
    def decode_7_segments(self, hex):
        if not isinstance(hex, int) or not (0 <= hex <= 15):
            return 0b0000000

        mapa = [
            0b1111110,
            0b0110000,
            0b1101101,
            0b1111001,
            0b0110011,
            0b1011011,
            0b1011111,
            0b1110000,
            0b1111111,
            0b1111011,
            0b1110111,
            0b1111100,
            0b0111001,
            0b1011110,
            0b1111001,
            0b1110001
        ]

        return mapa[hex]

    def compute_expected_reg(self, op, x, y):
        match op:
            case 0b000:  # ADD: x + y (la suma puede llegar hasta 4 bits: cout + sum)
                return (x + y) & 0xF

            case 0b001:  # SUB: x + (~y & 0x7) + 1
                # En complemento a 2 sobre 3 bits con acarreo del sumador:
                # El sumador calcula: total = x + (7 - y) + 1 = x - y + 8,
                # es decir, asegura operandos de 3 bits (max 7) y salida
                # de 4 (max 15), en otras palabras, se aplican máscaras de operación
                return (x + (y ^ 0x7) + 1) & 0xF

            # =================================================================
            # [TAREA]: Descomentar estos casos al habilitar las compuertas:
            # =================================================================
            # case 0b010:  # AND
            #     return x & y
            # case 0b011:  # OR
            #     return x | y
            # case 0b100:  # XOR
            #     return x ^ y
            # case 0b101:  # NAND
            #     return ~(x & y) & 0b111
            # case 0b110:  # NOR
            #     return ~(x | y) & 0b111

            case _:
                # 3'b111
                return 0x0


