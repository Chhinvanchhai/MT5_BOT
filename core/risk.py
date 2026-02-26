def calculate_lot(balance, risk_percent, stop_loss_pips, pip_value=1):
    risk_amount = balance * (risk_percent / 100)
    lot = risk_amount / (stop_loss_pips * pip_value)
    return round(lot, 2)

def calculate_sl_tp(price, signal, sl_pips, tp_pips, point):
    if signal == "BUY":
        sl = price - sl_pips * point
        tp = price + tp_pips * point
    else:
        sl = price + sl_pips * point
        tp = price - tp_pips * point
    return sl, tp