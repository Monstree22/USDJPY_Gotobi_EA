//+------------------------------------------------------------------+
//| TestRunner.mq5 - assertions for GotobiCalendar.mqh               |
//| Run: drag onto any chart, read PASS/FAIL in the Experts tab.     |
//+------------------------------------------------------------------+
#property script_show_inputs
#include "../GotobiCalendar.mqh"

int g_pass = 0, g_fail = 0;

void Assert(bool cond, string name)
{
   if(cond) { g_pass++; Print("PASS: ", name); }
   else     { g_fail++; Print("FAIL: ", name); }
}

void OnStart()
{
   // LastDayOfMonth
   Assert(LastDayOfMonth(2024, 2) == 29, "LastDay 2024-02 = 29 (leap)");
   Assert(LastDayOfMonth(2026, 2) == 28, "LastDay 2026-02 = 28");
   Assert(LastDayOfMonth(2026, 4) == 30, "LastDay 2026-04 = 30");
   Assert(LastDayOfMonth(2026, 12) == 31, "LastDay 2026-12 = 31");

   // IsGotobiDay (raw)
   Assert(IsGotobiDay(2026, 11, 5),   "Gotobi 11-05");
   Assert(IsGotobiDay(2026, 11, 30),  "Gotobi 11-30 (last day)");
   Assert(IsGotobiDay(2026, 12, 31),  "Gotobi 12-31 (last day)");
   Assert(IsGotobiDay(2026, 2, 28),   "Gotobi 02-28 (last day Feb)");
   Assert(!IsGotobiDay(2026, 12, 30), "Not Gotobi 12-30 (31-day month)");
   Assert(!IsGotobiDay(2026, 11, 6),  "Not Gotobi 11-06");

   // IsTradeDay
   Assert(IsTradeDay(D'2026.11.05 09:55', true),   "TradeDay Thu 11-05");
   Assert(IsTradeDay(D'2026.08.14 09:55', true),   "TradeDay Fri 08-14 (Sat 15 shifted)");
   Assert(!IsTradeDay(D'2026.08.15 09:55', true),  "Not TradeDay Sat 08-15");
   Assert(!IsTradeDay(D'2026.08.14 09:55', false), "Not TradeDay Fri 08-14 when shift off");
   Assert(IsTradeDay(D'2026.05.29 09:55', true),   "TradeDay Fri 05-29 (Sat 30 + Sun 31)");

   // ServerToJST
   Assert(ServerToJST(D'2026.11.05 02:55', 2) == D'2026.11.05 09:55', "ServerToJST offset 2");
   Assert(ServerToJST(D'2026.11.05 03:55', 3) == D'2026.11.05 09:55', "ServerToJST offset 3");

   // IsEntryMinute
   Assert(IsEntryMinute(D'2026.11.05 09:55:00', 9, 55),  "EntryMinute 09:55:00");
   Assert(IsEntryMinute(D'2026.11.05 09:55:59', 9, 55),  "EntryMinute 09:55:59");
   Assert(!IsEntryMinute(D'2026.11.05 09:54:59', 9, 55), "Not EntryMinute 09:54:59");
   Assert(!IsEntryMinute(D'2026.11.05 09:56:00', 9, 55), "Not EntryMinute 09:56:00");

   // ShouldClose
   Assert(!ShouldClose(D'2026.11.05 09:55:10', D'2026.11.05 10:20:09', 25), "Not close at 24m59s");
   Assert(ShouldClose(D'2026.11.05 09:55:10', D'2026.11.05 10:20:10', 25),  "Close at 25m00s");

   // JstDateKey
   Assert(JstDateKey(D'2026.11.05 09:55') == 20261105, "JstDateKey 20261105");

   // IsUSDST (2026: starts Sun 03-08, ends Sun 11-01)
   Assert(!IsUSDST(D'2026.03.06'), "Not DST 03-06");
   Assert(IsUSDST(D'2026.03.09'),  "DST 03-09");
   Assert(IsUSDST(D'2026.10.30'),  "DST 10-30");
   Assert(!IsUSDST(D'2026.11.02'), "Not DST 11-02");
   Assert(!IsUSDST(D'2026.01.15'), "Not DST 01-15");
   Assert(IsUSDST(D'2026.07.15'),  "DST 07-15");

   // ServerOffsetFor
   Assert(ServerOffsetFor(D'2026.07.15 03:55', true, 2, 3, 2) == 3,  "Offset summer auto = 3");
   Assert(ServerOffsetFor(D'2026.12.15 02:55', true, 2, 3, 2) == 2,  "Offset winter auto = 2");
   Assert(ServerOffsetFor(D'2026.07.15 03:55', false, 2, 3, 5) == 5, "Offset fixed = 5");

   // MeasuredOffsetHours (live broker clock -> whole hours)
   Assert(MeasuredOffsetHours(D'2026.03.16 02:55:00', D'2026.03.16 00:55:00') == 2, "Measured offset +2 (EU-DST broker, mid March)");
   Assert(MeasuredOffsetHours(D'2026.07.15 03:55:07', D'2026.07.15 00:55:00') == 3, "Measured offset +3 with 7s drift");
   Assert(MeasuredOffsetHours(D'2026.07.15 00:54:50', D'2026.07.15 00:55:00') == 0, "Measured offset 0 with -10s drift");

   PrintFormat("TestRunner done: %d passed, %d failed", g_pass, g_fail);
}
