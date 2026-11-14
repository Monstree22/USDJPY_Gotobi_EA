//+------------------------------------------------------------------+
//| GotobiCalendar.mqh                                               |
//| Pure calendar/time helpers for the USDJPY Gotobi EA.             |
//| No trading calls here so everything is assertable from a script. |
//+------------------------------------------------------------------+
#ifndef GOTOBI_CALENDAR_MQH
#define GOTOBI_CALENDAR_MQH

#define JST_GMT_OFFSET 9

//--- true for leap years (Gregorian)
bool IsLeapYear(int year)
{
   return (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0);
}

//--- number of days in the given month (1..12)
int LastDayOfMonth(int year, int month)
{
   switch(month)
   {
      case 2:  return IsLeapYear(year) ? 29 : 28;
      case 4: case 6: case 9: case 11: return 30;
      default: return 31;
   }
}

//--- raw Gotobi rule: 5,10,15,20,25 and last day of month (weekday ignored)
bool IsGotobiDay(int year, int month, int day)
{
   if(day == LastDayOfMonth(year, month)) return true;
   return (day % 5 == 0 && day <= 25);
}

//--- Gotobi test for a datetime's calendar date
bool IsGotobiDate(datetime t)
{
   MqlDateTime s;
   TimeToStruct(t, s);
   return IsGotobiDay(s.year, s.mon, s.day);
}

//--- should we trade on this JST date?
//    Mon-Fri Gotobi -> yes. Sat/Sun -> never.
//    Friday also trades when the following Sat or Sun is Gotobi (if shift on).
bool IsTradeDay(datetime jst, bool shiftWeekendToFriday)
{
   MqlDateTime s;
   TimeToStruct(jst, s);
   if(s.day_of_week == 0 || s.day_of_week == 6) return false;
   if(IsGotobiDay(s.year, s.mon, s.day)) return true;
   if(shiftWeekendToFriday && s.day_of_week == 5)
   {
      if(IsGotobiDate(jst + 86400))     return true;   // Saturday
      if(IsGotobiDate(jst + 2 * 86400)) return true;   // Sunday
   }
   return false;
}

//--- server time -> JST
datetime ServerToJST(datetime serverTime, int serverGmtOffset)
{
   return serverTime + (JST_GMT_OFFSET - serverGmtOffset) * 3600;
}

//--- true for hh:mm:00 .. hh:mm:59
bool IsEntryMinute(datetime jst, int hourJST, int minuteJST)
{
   MqlDateTime s;
   TimeToStruct(jst, s);
   return (s.hour == hourJST && s.min == minuteJST);
}

//--- has the position been held at least holdMinutes?
bool ShouldClose(datetime openTime, datetime now, int holdMinutes)
{
   return (now - openTime) >= (long)holdMinutes * 60;
}

//--- yyyymmdd key for once-per-day guard
int JstDateKey(datetime jst)
{
   MqlDateTime s;
   TimeToStruct(jst, s);
   return s.year * 10000 + s.mon * 100 + s.day;
}

//--- day-of-month of the n-th Sunday (n>=1) of a month
int NthSunday(int year, int month, int n)
{
   MqlDateTime s;
   ZeroMemory(s);
   s.year = year; s.mon = month; s.day = 1;
   datetime first = StructToTime(s);
   MqlDateTime f;
   TimeToStruct(first, f);
   int firstSunday = 1 + (7 - f.day_of_week) % 7;
   return firstSunday + (n - 1) * 7;
}

//--- US DST at date precision: [2nd Sunday March, 1st Sunday November)
bool IsUSDST(datetime t)
{
   MqlDateTime s;
   TimeToStruct(t, s);
   if(s.mon < 3 || s.mon > 11) return false;
   if(s.mon > 3 && s.mon < 11) return true;
   if(s.mon == 3)  return s.day >= NthSunday(s.year, 3, 2);
   return s.day < NthSunday(s.year, 11, 1);   // November
}

//--- server GMT offset to use for this server time
int ServerOffsetFor(datetime serverTime, bool autoDst, int winterOffset, int summerOffset, int fixedOffset)
{
   if(!autoDst) return fixedOffset;
   return IsUSDST(serverTime) ? summerOffset : winterOffset;
}

//--- live broker offset in whole hours from server clock vs GMT clock
int MeasuredOffsetHours(datetime serverTime, datetime gmtTime)
{
   return (int)MathRound((double)(serverTime - gmtTime) / 3600.0);
}

#endif // GOTOBI_CALENDAR_MQH
