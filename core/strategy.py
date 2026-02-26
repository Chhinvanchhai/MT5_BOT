import pandas as pd
from core.indicators import ema, rsi

class Strategy:

    def generate_signal(self, rates):
        df = pd.DataFrame(rates)

        df['ema50'] = ema(df['close'], 50)
        df['ema200'] = ema(df['close'], 200)
        df['rsi'] = rsi(df['close'])

        last = df.iloc[-1]

        if last['ema50'] > last['ema200'] and last['rsi'] > 55:
            return "BUY"
        elif last['ema50'] < last['ema200'] and last['rsi'] < 45:
            return "SELL"
        else:
            return None