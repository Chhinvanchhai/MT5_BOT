# core/trade_manager.py

import MetaTrader5 as mt5

def apply_trailing_stop(symbol, trailing_pips):
    positions = mt5.positions_get(symbol=symbol)
    if positions is None:
        return

    for pos in positions:
        point = mt5.symbol_info(symbol).point
        price = mt5.symbol_info_tick(symbol).bid if pos.type == 0 else mt5.symbol_info_tick(symbol).ask
        
        if pos.type == 0:  # BUY
            new_sl = price - trailing_pips * point
            if new_sl > pos.sl:
                modify_sl(pos.ticket, new_sl)

        else:  # SELL
            new_sl = price + trailing_pips * point
            if new_sl < pos.sl:
                modify_sl(pos.ticket, new_sl)


def apply_break_even(symbol, trigger_pips):
    positions = mt5.positions_get(symbol=symbol)
    if positions is None:
        return

    for pos in positions:
        point = mt5.symbol_info(symbol).point
        price = mt5.symbol_info_tick(symbol).bid if pos.type == 0 else mt5.symbol_info_tick(symbol).ask
        
        profit_pips = abs(price - pos.price_open) / point

        if profit_pips >= trigger_pips:
            modify_sl(pos.ticket, pos.price_open)


def modify_sl(ticket, new_sl):
    request = {
        "action": mt5.TRADE_ACTION_SLTP,
        "position": ticket,
        "sl": new_sl,
    }
    mt5.order_send(request)