import sqlite3

def init_db():
    conn = sqlite3.connect("trades.db")
    c = conn.cursor()

    c.execute("""
    CREATE TABLE IF NOT EXISTS trades (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        symbol TEXT,
        type TEXT,
        lot REAL,
        open_price REAL,
        sl REAL,
        tp REAL,
        time TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )
    """)

    conn.commit()
    conn.close()


def save_trade(symbol, trade_type, lot, price, sl, tp):
    conn = sqlite3.connect("trades.db")
    c = conn.cursor()

    c.execute("""
        INSERT INTO trades (symbol, type, lot, open_price, sl, tp)
        VALUES (?, ?, ?, ?, ?, ?)
    """, (symbol, trade_type, lot, price, sl, tp))

    conn.commit()
    conn.close()