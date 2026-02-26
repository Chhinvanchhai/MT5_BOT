# core/session.py

import MetaTrader5 as mt5
from datetime import datetime

START_BALANCE = None
MAX_DAILY_LOSS_PERCENT = 3

def check_daily_loss():
    global START_BALANCE

    account = mt5.account_info()
    today = datetime.now().date()

    if START_BALANCE is None:
        START_BALANCE = account.balance

    loss_percent = (START_BALANCE - account.balance) / START_BALANCE * 100

    if loss_percent >= MAX_DAILY_LOSS_PERCENT:
        print("Daily loss limit reached")
        return False

    return True