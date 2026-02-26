# filters/news_filter.py

from datetime import datetime

def allow_trading():
    now_hour = datetime.utcnow().hour
    
    # Example: avoid 12-14 UTC (simulate high impact news)
    if 12 <= now_hour <= 14:
        return False

    return True