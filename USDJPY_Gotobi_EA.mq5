//+------------------------------------------------------------------+
//| USDJPY_Gotobi_EA.mq5                                             |
//| SELL USDJPY at the Tokyo fix (09:55 JST) on Gotobi days and      |
//| close the position HoldMinutes later.                            |
//+------------------------------------------------------------------+
#property copyright "USDJPY Gotobi EA"
#property version   "1.00"

#include <Trade\Trade.mqh>
#include "GotobiCalendar.mqh"

//--- inputs
input double Lots                 = 1.0;     // Lot size
input bool   AutoDSTOffset        = true;    // Auto server offset (US DST: winter/summer)
input int    WinterGMTOffset      = 2;       // Server GMT offset outside US DST
input int    SummerGMTOffset      = 3;       // Server GMT offset during US DST
input int    ServerGMTOffset      = 2;       // Fixed server GMT offset (when Auto off)
input int    EntryHourJST         = 9;       // Entry hour (JST)
input int    EntryMinuteJST       = 55;      // Entry minute (JST)
input int    HoldMinutes          = 25;      // Close after N minutes
input int    EmergencySL_Pips     = 0;       // Emergency SL in pips (0 = off)
input int    MaxSpreadPoints      = 30;      // Max spread in points to enter
input bool   ShiftWeekendToFriday = true;    // Weekend Gotobi -> trade preceding Friday
input long   MagicNumber          = 550955;  // Magic number

CTrade trade;
int    g_doneKey      = 0;   // JST date we traded or gave up on
int    g_spreadLogKey = 0;   // JST date we already logged a spread skip

//+------------------------------------------------------------------+
int CurrentOffset(datetime serverTime)
{
   return ServerOffsetFor(serverTime, AutoDSTOffset, WinterGMTOffset, SummerGMTOffset, ServerGMTOffset);
}

double PipSize()
{
   return (_Digits == 3 || _Digits == 5) ? 10 * _Point : _Point;
}

bool IsOurPosition()
{
   return PositionGetInteger(POSITION_MAGIC) == MagicNumber
       && PositionGetString(POSITION_SYMBOL) == _Symbol;
}

//+------------------------------------------------------------------+
int OnInit()
{
   if(StringFind(_Symbol, "USDJPY") != 0)
      Print("WARNING: EA is designed for USDJPY, attached to ", _Symbol);

   if(Lots <= 0 || HoldMinutes <= 0 || EntryHourJST < 0 || EntryHourJST > 23
      || EntryMinuteJST < 0 || EntryMinuteJST > 59 || EmergencySL_Pips < 0)
   {
      Print("Invalid inputs: check Lots, HoldMinutes, Entry time, EmergencySL_Pips");
      return INIT_PARAMETERS_INCORRECT;
   }

   double vmin = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double vmax = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   if(Lots < vmin || Lots > vmax)
      PrintFormat("WARNING: Lots %.2f outside broker range [%.2f, %.2f]", Lots, vmin, vmax);

   // Live only: compare rule-based offset with the real server offset.
   if(!MQLInfoInteger(MQL_TESTER))
   {
      datetime srv = TimeTradeServer();
      int measured = (int)MathRound((double)(srv - TimeGMT()) / 3600.0);
      int rule     = CurrentOffset(srv);
      if(measured != rule)
         PrintFormat("WARNING: server GMT offset looks like %+d but EA uses %+d. "
                     "Set AutoDSTOffset=false and ServerGMTOffset=%d if entries are off by an hour.",
                     measured, rule, measured);
      else
         PrintFormat("Server GMT offset %+d matches EA setting.", rule);
   }

   trade.SetExpertMagicNumber(MagicNumber);
   trade.SetTypeFillingBySymbol(_Symbol);
   EventSetTimer(1);
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   EventKillTimer();
}

//+------------------------------------------------------------------+
//| True if we already have an open position, or already entered     |
//| during the current JST day (survives EA restart).                |
//+------------------------------------------------------------------+
bool AlreadyTradedToday(datetime jst, int dateKey)
{
   if(g_doneKey == dateKey) return true;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(PositionGetTicket(i) > 0 && IsOurPosition())
         return true;
   }

   MqlDateTime s;
   TimeToStruct(jst, s);
   datetime jstMidnight = jst - (s.hour * 3600 + s.min * 60 + s.sec);
   datetime now         = TimeCurrent();
   datetime srvStart    = jstMidnight - (JST_GMT_OFFSET - CurrentOffset(now)) * 3600;

   if(HistorySelect(srvStart, now + 60))
   {
      int n = HistoryDealsTotal();
      for(int i = 0; i < n; i++)
      {
         ulong d = HistoryDealGetTicket(i);
         if(d == 0) continue;
         if(HistoryDealGetInteger(d, DEAL_MAGIC) == MagicNumber
            && HistoryDealGetString(d, DEAL_SYMBOL) == _Symbol
            && HistoryDealGetInteger(d, DEAL_ENTRY) == DEAL_ENTRY_IN)
         {
            g_doneKey = dateKey;
            return true;
         }
      }
   }
   return false;
}

//+------------------------------------------------------------------+
void TryEntry()
{
   datetime srv = TimeCurrent();
   datetime jst = ServerToJST(srv, CurrentOffset(srv));

   if(!IsTradeDay(jst, ShiftWeekendToFriday)) return;
   if(!IsEntryMinute(jst, EntryHourJST, EntryMinuteJST)) return;

   int key = JstDateKey(jst);
   if(AlreadyTradedToday(jst, key)) return;

   // Spread: transient, keep retrying inside the entry minute, log once.
   long spread = SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
   if(spread > MaxSpreadPoints)
   {
      if(g_spreadLogKey != key)
      {
         PrintFormat("Gotobi %d: spread %d > %d points, waiting inside entry minute", key, spread, MaxSpreadPoints);
         g_spreadLogKey = key;
      }
      return;
   }

   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double margin = 0;
   if(!OrderCalcMargin(ORDER_TYPE_SELL, _Symbol, Lots, bid, margin)
      || margin > AccountInfoDouble(ACCOUNT_MARGIN_FREE))
   {
      PrintFormat("Gotobi %d: SKIP, margin needed %.2f > free %.2f", key, margin,
                  AccountInfoDouble(ACCOUNT_MARGIN_FREE));
      g_doneKey = key;
      return;
   }

   double sl = 0;
   if(EmergencySL_Pips > 0)
      sl = NormalizeDouble(bid + EmergencySL_Pips * PipSize(), _Digits);

   if(trade.Sell(Lots, _Symbol, 0, sl, 0, "Gotobi"))
   {
      PrintFormat("Gotobi %d: SELL %.2f @ %.3f | server %s | JST %s | SL %.3f",
                  key, Lots, trade.ResultPrice(), TimeToString(srv, TIME_DATE | TIME_SECONDS),
                  TimeToString(jst, TIME_DATE | TIME_SECONDS), sl);
   }
   else
   {
      PrintFormat("Gotobi %d: SELL failed, retcode %d (%s). Skipping today.",
                  key, trade.ResultRetcode(), trade.ResultRetcodeDescription());
   }
   g_doneKey = key;
}

//+------------------------------------------------------------------+
void TryExit()
{
   datetime now = TimeCurrent();
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || !IsOurPosition()) continue;

      datetime opened = (datetime)PositionGetInteger(POSITION_TIME);
      if(!ShouldClose(opened, now, HoldMinutes)) continue;

      double profit = PositionGetDouble(POSITION_PROFIT);   // read before close
      if(trade.PositionClose(ticket))
         PrintFormat("Gotobi: closed #%I64u after %d min @ %.3f, profit %.2f",
                     ticket, (int)((now - opened) / 60), trade.ResultPrice(), profit);
      else
         PrintFormat("Gotobi: close #%I64u failed, retcode %d (%s), will retry",
                     ticket, trade.ResultRetcode(), trade.ResultRetcodeDescription());
   }
}

//+------------------------------------------------------------------+
void OnTick()
{
   TryExit();
   TryEntry();
}

void OnTimer()
{
   TryExit();
}
//+------------------------------------------------------------------+
