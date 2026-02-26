import time
import MetaTrader5 as mt5
from broker.mt5_connector import MT5Connector
from core.strategy import generate_signal

SYMBOL = "XAUUSD"
TIMEFRAME = mt5.TIMEFRAME_M15

# Create bot instance
bot = MT5Connector()

# Connect to MT5
bot.connect()

while True:

    rates = bot.get_rates(SYMBOL, TIMEFRAME)
    signal = generate_signal(rates)

    if signal:
        bot.execute_trade(SYMBOL, signal)

    time.sleep(60)