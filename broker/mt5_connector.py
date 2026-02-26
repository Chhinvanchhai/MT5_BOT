import MetaTrader5 as mt5

class MT5Connector:

    def connect(self):
        if not mt5.initialize():
            raise Exception("MT5 Initialization Failed")

    def get_rates(self, symbol, timeframe, bars=300):
        return mt5.copy_rates_from_pos(symbol, timeframe, 0, bars)

    def execute_trade(self, symbol, signal):

        tick = mt5.symbol_info_tick(symbol)

        price = tick.ask if signal == "BUY" else tick.bid

        request = {
            "action": mt5.TRADE_ACTION_DEAL,
            "symbol": symbol,
            "volume": 0.1,
            "type": mt5.ORDER_TYPE_BUY if signal == "BUY" else mt5.ORDER_TYPE_SELL,
            "price": price,
            "deviation": 20,
            "magic": 10001,
            "comment": "Python Bot",
            "type_time": mt5.ORDER_TIME_GTC,
            "type_filling": mt5.ORDER_FILLING_IOC,
        }

        mt5.order_send(request)