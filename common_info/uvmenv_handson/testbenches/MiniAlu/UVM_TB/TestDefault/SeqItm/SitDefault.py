############################
###    COMPONENT FILE    ###
############################

# ====================
# Python imports
# ====================
import sys
import random
import json
from pyuvm import uvm_sequence_item

# ====================
# UVMEnv imports
# ====================
from utils import process_unkn_val


class SitDefault(uvm_sequence_item):
    def __init__(self, name="alu_item"):
        super().__init__(name)
        self.clk = 0
        self.rst_n = 0
        self.op = 0
        self.x = 0
        self.y = 0
        self.leds = 0
        self.alu_reg = 0


    def randomize(self):
        self.clk = random.randint(0, 1)
        self.rst_n = random.randint(0, 1)
        self.op = random.randint(0, 7)
        self.x = random.randint(0, 7)
        self.y = random.randint(0, 7)
    
    def pretty_print(self):
        print(json.dumps(
            self.__get_transaction(),
            indent=4,
            default=str
        ))

    def get_ins_only(self):
        return self.__request_dict()
    
    def get_outs_only(self):
        return self.__response_dict()



    def __request_dict(self):
        return {
            'clk': self.clk,
            'rst_n': self.rst_n,
            'op': self.op,
            'x': self.x,
            'y': self.y
        }

    def __response_dict(self):
        try:
            return {
                'leds': self.leds,
                'alu_reg': self.alu_reg
            }
        except ValueError as err:
            return {
                'leds': process_unkn_val(self.leds),
                'alu_reg': process_unkn_val(self.alu_reg)
            }

    def __get_transaction(self):
        convert_to_hex = lambda d: {k: hex(v) for k, v in d.items()}
        return {
            'request': convert_to_hex(self.__request_dict()),
            'response': convert_to_hex(self.__response_dict())
        }



    def __str__(self):
        return str( self.__get_transaction() )
        

sys.modules[__name__] = SitDefault

