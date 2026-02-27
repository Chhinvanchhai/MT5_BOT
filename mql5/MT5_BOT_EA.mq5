#property strict
#property version   "1.10"
#property description "Converted from Python MT5 bot: strategy + risk + trade management"

#include <Trade/Trade.mqh>

input string InpSymbol                    = "XAUUSD";
input ENUM_TIMEFRAMES InpTF               = PERIOD_M15;

// Strategy (core/strategy.py)
input int InpRSIPeriod                    = 14;
input int InpFastEMA                      = 50;
input int InpSlowEMA                      = 200;
input double InpBuyRSIThreshold           = 55.0;
input double InpSellRSIThreshold          = 45.0;

// Risk (core/risk.py)
input bool InpUseRiskBasedLot             = false;
input double InpLotSize                   = 0.10;
input double InpRiskPercent               = 1.0;
input int InpSLPips                       = 300;
input int InpTPPips                       = 600;

// Trade management (core/trade_manager.py)
input bool InpUseTrailingStop             = true;
input int InpTrailingPips                 = 200;
input bool InpUseBreakEven                = true;
input int InpBreakEvenTriggerPips         = 150;

// Execution
input long InpMagic                       = 10001;
input int InpSlippagePoints               = 20;

CTrade trade;
datetime lastBarTime = 0;

bool IsNewBar()
{
   datetime currentBarTime = iTime(InpSymbol, InpTF, 0);
   if(currentBarTime <= 0)
      return false;

   if(currentBarTime != lastBarTime)
   {
      lastBarTime = currentBarTime;
      return true;
   }

   return false;
}

int GetSignal()
{
   // Use closed bar (shift=1) to avoid repainting intrabar values
   double emaFast = iMA(InpSymbol, InpTF, InpFastEMA, 0, MODE_EMA, PRICE_CLOSE, 1);
   double emaSlow = iMA(InpSymbol, InpTF, InpSlowEMA, 0, MODE_EMA, PRICE_CLOSE, 1);
   double rsi     = iRSI(InpSymbol, InpTF, InpRSIPeriod, PRICE_CLOSE, 1);

   if(emaFast > emaSlow && rsi > InpBuyRSIThreshold)
      return 1;  // BUY

   if(emaFast < emaSlow && rsi < InpSellRSIThreshold)
      return -1; // SELL

   return 0;
}

double PipSize()
{
   int digits = (int)SymbolInfoInteger(InpSymbol, SYMBOL_DIGITS);
   double point = SymbolInfoDouble(InpSymbol, SYMBOL_POINT);
   // For 5/3-digit symbols, 1 pip = 10 points
   return (digits == 3 || digits == 5) ? point * 10.0 : point;
}

void CalculateSLTP(const int signal, const double entryPrice, double &sl, double &tp)
{
   double pip = PipSize();
   int digits = (int)SymbolInfoInteger(InpSymbol, SYMBOL_DIGITS);

   if(signal > 0)
   {
      sl = NormalizeDouble(entryPrice - InpSLPips * pip, digits);
      tp = NormalizeDouble(entryPrice + InpTPPips * pip, digits);
   }
   else
   {
      sl = NormalizeDouble(entryPrice + InpSLPips * pip, digits);
      tp = NormalizeDouble(entryPrice - InpTPPips * pip, digits);
   }
}

double CalculateLotByRisk()
{
   if(InpSLPips <= 0)
      return InpLotSize;

   double balance = AccountInfoDouble(ACCOUNT_BALANCE);
   double riskAmount = balance * (InpRiskPercent / 100.0);

   double tickValue = SymbolInfoDouble(InpSymbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize  = SymbolInfoDouble(InpSymbol, SYMBOL_TRADE_TICK_SIZE);
   double pip       = PipSize();

   if(tickValue <= 0.0 || tickSize <= 0.0 || pip <= 0.0)
      return InpLotSize;

   // Value per pip for 1 lot
   double pipValuePerLot = tickValue * (pip / tickSize);
   if(pipValuePerLot <= 0.0)
      return InpLotSize;

   double lots = riskAmount / (InpSLPips * pipValuePerLot);

   double minLot  = SymbolInfoDouble(InpSymbol, SYMBOL_VOLUME_MIN);
   double maxLot  = SymbolInfoDouble(InpSymbol, SYMBOL_VOLUME_MAX);
   double stepLot = SymbolInfoDouble(InpSymbol, SYMBOL_VOLUME_STEP);

   if(stepLot <= 0.0)
      return InpLotSize;

   lots = MathFloor(lots / stepLot) * stepLot;
   lots = MathMax(minLot, MathMin(maxLot, lots));

   return lots;
}

bool HasOpenPosition()
{
   for(int i = PositionsTotal() - 1; i >= 0; --i)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || !PositionSelectByTicket(ticket))
         continue;

      string symbol = PositionGetString(POSITION_SYMBOL);
      long magic    = PositionGetInteger(POSITION_MAGIC);

      if(symbol == InpSymbol && magic == InpMagic)
         return true;
   }
   return false;
}

void ApplyTrailingStop()
{
   if(!InpUseTrailingStop || InpTrailingPips <= 0)
      return;

   double pip = PipSize();
   int digits = (int)SymbolInfoInteger(InpSymbol, SYMBOL_DIGITS);

   for(int i = PositionsTotal() - 1; i >= 0; --i)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || !PositionSelectByTicket(ticket))
         continue;

      if(PositionGetString(POSITION_SYMBOL) != InpSymbol)
         continue;
      if(PositionGetInteger(POSITION_MAGIC) != InpMagic)
         continue;

      long posType = PositionGetInteger(POSITION_TYPE);
      double currentSL = PositionGetDouble(POSITION_SL);
      
      double bid = SymbolInfoDouble(InpSymbol, SYMBOL_BID);
      double ask = SymbolInfoDouble(InpSymbol, SYMBOL_ASK);

      if(posType == POSITION_TYPE_BUY)
      {
         double newSL = NormalizeDouble(bid - InpTrailingPips * pip, digits);
         if(currentSL == 0.0 || newSL > currentSL)
            trade.PositionModify(ticket, newSL, PositionGetDouble(POSITION_TP));
      }
      else if(posType == POSITION_TYPE_SELL)
      {
         double newSL = NormalizeDouble(ask + InpTrailingPips * pip, digits);
         if(currentSL == 0.0 || newSL < currentSL)
            trade.PositionModify(ticket, newSL, PositionGetDouble(POSITION_TP));
      }
   }
}

void ApplyBreakEven()
{
   if(!InpUseBreakEven || InpBreakEvenTriggerPips <= 0)
      return;

   double pip = PipSize();
   int digits = (int)SymbolInfoInteger(InpSymbol, SYMBOL_DIGITS);

   for(int i = PositionsTotal() - 1; i >= 0; --i)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || !PositionSelectByTicket(ticket))
         continue;

      if(PositionGetString(POSITION_SYMBOL) != InpSymbol)
         continue;
      if(PositionGetInteger(POSITION_MAGIC) != InpMagic)
         continue;

      long posType = PositionGetInteger(POSITION_TYPE);
      double openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
      double currentSL = PositionGetDouble(POSITION_SL);
      double currentTP = PositionGetDouble(POSITION_TP);
      
      double bid = SymbolInfoDouble(InpSymbol, SYMBOL_BID);
      double ask = SymbolInfoDouble(InpSymbol, SYMBOL_ASK);

      if(posType == POSITION_TYPE_BUY)
      {
         double profitPips = (bid - openPrice) / pip;
         double bePrice = NormalizeDouble(openPrice, digits);
         if(profitPips >= InpBreakEvenTriggerPips && (currentSL == 0.0 || currentSL < bePrice))
            trade.PositionModify(ticket, bePrice, currentTP);
      }
      else if(posType == POSITION_TYPE_SELL)
      {
         double profitPips = (openPrice - ask) / pip;
         double bePrice = NormalizeDouble(openPrice, digits);
         if(profitPips >= InpBreakEvenTriggerPips && (currentSL == 0.0 || currentSL > bePrice))
            trade.PositionModify(ticket, bePrice, currentTP);
      }
   }
}

void PlaceOrder(int signal)
{
   if(signal == 0)
      return;

   if(!SymbolSelect(InpSymbol, true))
      return;

   double ask = SymbolInfoDouble(InpSymbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(InpSymbol, SYMBOL_BID);
   double price = (signal > 0) ? ask : bid;

   double sl = 0.0;
   double tp = 0.0;
   CalculateSLTP(signal, price, sl, tp);

   double lots = InpUseRiskBasedLot ? CalculateLotByRisk() : InpLotSize;

   trade.SetExpertMagicNumber(InpMagic);
   trade.SetDeviationInPoints(InpSlippagePoints);

   if(signal > 0)
      trade.Buy(lots, InpSymbol, ask, sl, tp, "EMA+RSI EA");
   else
      trade.Sell(lots, InpSymbol, bid, sl, tp, "EMA+RSI EA");
}

int OnInit()
{
   if(!SymbolSelect(InpSymbol, true))
   {
      Print("Failed to select symbol: ", InpSymbol);
      return INIT_FAILED;
   }

   return INIT_SUCCEEDED;
}

void OnTick()
{
   ApplyBreakEven();
   ApplyTrailingStop();

   if(!IsNewBar())
      return;

   if(HasOpenPosition())
      return;

   int signal = GetSignal();
   PlaceOrder(signal);
}
