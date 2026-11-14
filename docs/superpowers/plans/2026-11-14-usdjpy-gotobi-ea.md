# USDJPY Gotobi EA Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** MT5 EA that SELLs USDJPY at 9:55 JST on Gotobi days and closes 25 minutes later.

**Architecture:** Pure calendar/time functions live in one include (`GotobiCalendar.mqh`) so they can be asserted by a test script; the EA file (`USDJPY_Gotobi_EA.mq5`) only wires inputs, trading, and the once-per-day guard.

**Tech Stack:** MQL5, `Trade\Trade.mqh` (CTrade), MetaEditor via Wine for compile checks.

**Spec:** `docs/superpowers/specs/2026-11-14-usdjpy-gotobi-ea-design.md`

## Global Constraints

- Symbol USDJPY, SELL only, max 1 trade per JST calendar day per magic number.
- Entry default 09:55 JST; JST = GMT+9 (no DST); server→JST offset automatic by default: `AutoDSTOffset=true` → `WinterGMTOffset`(2) outside US DST, `SummerGMTOffset`(3) inside US DST (from 2nd Sunday of March to 1st Sunday of November, date-level precision); `AutoDSTOffset=false` → fixed `ServerGMTOffset`.
- Gotobi = day 5, 10, 15, 20, 25, and the last day of the month; Sat/Sun Gotobi → preceding Friday when `ShiftWeekendToFriday=true`.
- Exit after `HoldMinutes` (default 25) measured from the position's actual open time.
- Inputs and defaults: `Lots=1.0`, `AutoDSTOffset=true`, `WinterGMTOffset=2`, `SummerGMTOffset=3`, `ServerGMTOffset=2`, `EntryHourJST=9`, `EntryMinuteJST=55`, `HoldMinutes=25`, `EmergencySL_Pips=0` (0 = off), `MaxSpreadPoints=30`, `ShiftWeekendToFriday=true`, `MagicNumber=550955`.
- No news filter. No TP, no trailing.
- Compile bar: `Result: 0 errors, 0 warnings`. Command (from project root):
  `WINEDEBUG=-all wine "/home/monskyy/.mt5/drive_c/Program Files/MetaTrader 5/MetaEditor64.exe" /compile:"<file>" /log:"$(pwd)/compile_tmp.log"; sleep 2; iconv -f UTF-16 -t UTF-8 compile_tmp.log | grep -E "error|warning|Result"; rm -f compile_tmp.log <file-without-ext>.ex5`
- Never commit `.ex5` or `.log` files (add `.gitignore` in Task 1).
- Test scripts cannot be executed headlessly; compile-clean is the automated bar, running `Tests/TestRunner.mq5` on a chart is a manual user step.

## Review Focus

1. Broker DST: offset auto-switches 2↔3 on US DST dates. Expected: entries land at 09:55 JST in both seasons, including the weeks right after the March/November switches. Tests for `IsUSDST`/`ServerOffsetFor` (Task 1); EA prints server+JST time on every entry and, live only, warns if `TimeTradeServer()-TimeGMT()` disagrees with the rule (Task 2); doc explains fallback to fixed mode (Task 3).
2. No tick exactly at 09:55:00 (quiet market / tester "OHLC M1" mode). Expected: entry fires on the first tick anywhere inside the 09:55 JST minute, never later. Test `IsEntryMinute` boundaries (Task 1).
3. EA restarted/re-attached after entry the same day. Expected: no second entry — guard checks open positions and today's deal history by magic, not only a memory flag (Task 2).
4. Month-end edge: February (28/29), 30-day months, and a Gotobi on Sat 30th + Sun 31st. Expected: last day detected correctly; Friday trades once. Tests in Task 1.
5. Order rejected (insufficient margin, spread too wide, market closed). Expected: log a reason and skip the day without retry spam (Task 2).

---

### Task 1: Calendar/time library + tests

**Files:**
- Create: `GotobiCalendar.mqh`
- Create: `Tests/TestRunner.mq5`
- Create: `.gitignore` (contents: `*.ex5`, `*.log`)

**Interfaces:**
- Produces (all in `GotobiCalendar.mqh`):
  - `int  LastDayOfMonth(int year, int month)`
  - `bool IsGotobiDay(int year, int month, int day)` — raw rule, ignores weekday.
  - `bool IsTradeDay(datetime jst, bool shiftWeekendToFriday)` — true if jst's date is a Gotobi weekday (Mon–Fri), or (when shift on) jst is Friday and Saturday or Sunday after it is Gotobi. Sat/Sun always false.
  - `datetime ServerToJST(datetime serverTime, int serverGmtOffset)` — `serverTime + (9 - serverGmtOffset) * 3600`.
  - `bool IsUSDST(datetime t)` — true when t's date is ≥ 2nd Sunday of March and < 1st Sunday of November (same year).
  - `int  ServerOffsetFor(datetime serverTime, bool autoDst, int winterOffset, int summerOffset, int fixedOffset)` — autoDst ? (IsUSDST ? summer : winter) : fixed.
  - `bool IsEntryMinute(datetime jst, int hourJST, int minuteJST)` — true for hh:mm:00 through hh:mm:59.
  - `bool ShouldClose(datetime openTime, datetime now, int holdMinutes)` — `now - openTime >= holdMinutes*60`.
  - `int  JstDateKey(datetime jst)` — `yyyymmdd` integer for the once-per-day guard.

- [ ] **Step 1: Write `Tests/TestRunner.mq5`** (script, `#include "../GotobiCalendar.mqh"`, an `Assert(bool cond, string name)` helper printing PASS/FAIL and a final count). Assertions:
  - `LastDayOfMonth(2024,2)==29`, `(2026,2)==28`, `(2026,4)==30`, `(2026,12)==31`
  - `IsGotobiDay(2026,11,5)`, `(2026,11,30)`, `(2026,12,31)`, `(2026,2,28)` true; `(2026,12,30)` false; `(2026,11,6)` false
  - `IsTradeDay(D'2026.11.05 09:55', true)` true (Thu)
  - Weekend shift (Sat 2026.08.15 is Gotobi): `IsTradeDay(D'2026.08.14 09:55', true)` true (Fri), `IsTradeDay(D'2026.08.15 09:55', true)` false, `IsTradeDay(D'2026.08.14 09:55', false)` false
  - Sat 30 + Sun 31 case: 2026.05.30 is Sat, 05.31 Sun → `IsTradeDay(D'2026.05.29 09:55', true)` true
  - `ServerToJST(D'2026.11.05 02:55', 2) == D'2026.11.05 09:55'`; with offset 3: `D'2026.11.05 03:55'` → 09:55
  - `IsEntryMinute(D'2026.11.05 09:55:00',9,55)` true, `09:55:59` true, `09:54:59` false, `09:56:00` false
  - `ShouldClose(D'2026.11.05 09:55:10', D'2026.11.05 10:20:09', 25)` false, `10:20:10` true
  - `JstDateKey(D'2026.11.05 09:55') == 20261105`
  - 2026 US DST: starts Sun 2026.03.08, ends Sun 2026.11.01 → `IsUSDST(D'2026.03.06')` false, `(D'2026.03.09')` true, `(D'2026.10.30')` true, `(D'2026.11.02')` false, `(D'2026.01.15')` false, `(D'2026.07.15')` true
  - `ServerOffsetFor(D'2026.07.15 03:55', true,2,3,2)==3`, `(D'2026.12.15 02:55', true,2,3,2)==2`, `(D'2026.07.15 03:55', false,2,3,5)==5`
  (Weekdays verified: 2026-11-05 Thu, 08-14 Fri, 08-15 Sat, 05-29 Fri, 05-30 Sat, 05-31 Sun.)

- [ ] **Step 2: Compile `Tests/TestRunner.mq5`** — Expected: fails (missing include).

- [ ] **Step 3: Implement `GotobiCalendar.mqh`** with the signatures above using `MqlDateTime`/`TimeToStruct`/`StructToTime`; leap year = div by 4 and (not 100 or div by 400).

- [ ] **Step 4: Compile `GotobiCalendar.mqh` and `Tests/TestRunner.mq5`** — Expected: `0 errors, 0 warnings` for both.

- [ ] **Step 5: Commit** `feat: Gotobi calendar/time helpers with test script`

### Task 2: EA

**Files:**
- Create: `USDJPY_Gotobi_EA.mq5`

**Interfaces:**
- Consumes: all Task 1 functions.
- Inputs exactly as Global Constraints.

- [ ] **Step 1: Implement `OnInit`** — warn (Print, don't fail) if `_Symbol` doesn't start with "USDJPY"; validate `HoldMinutes>0`, `Lots>0` else `INIT_PARAMETERS_INCORRECT`; when not `MQLInfoInteger(MQL_TESTER)`, compare `(int)MathRound((TimeTradeServer()-TimeGMT())/3600.0)` with the rule's offset and Print a warning if they differ; `EventSetTimer(1)`; `trade.SetExpertMagicNumber(MagicNumber)`.

- [ ] **Step 2: Implement `bool AlreadyTradedToday(int dateKey)`** — true if an open position with our magic+symbol exists, or `HistorySelect` over the current JST day (converted back to server time) contains an `DEAL_ENTRY_IN` deal with our magic+symbol. Also keep a `g_lastTradedKey` cache.

- [ ] **Step 3: Implement `void TryEntry()`** (called from `OnTick`): compute `jst = ServerToJST(TimeCurrent(), ServerOffsetFor(TimeCurrent(), AutoDSTOffset, WinterGMTOffset, SummerGMTOffset, ServerGMTOffset))`; require `IsTradeDay`, `IsEntryMinute`, `!AlreadyTradedToday(JstDateKey(jst))`; spread `<= MaxSpreadPoints`; `OrderCalcMargin` ≤ free margin. SL = `Bid + EmergencySL_Pips*10*_Point` when >0 (USDJPY 3-digit: 1 pip = 10 points), else 0. `trade.Sell(Lots, _Symbol, 0, sl, 0, "Gotobi")`. On every skip/failure inside the entry minute, Print reason once per day (set `g_lastTradedKey` after a hard skip so it doesn't spam). On success Print server time, computed JST time, price.

- [ ] **Step 4: Implement `void TryExit()`** (called from `OnTick` and `OnTimer`): for each position with our magic+symbol, if `ShouldClose(POSITION_TIME, TimeCurrent(), HoldMinutes)` → `trade.PositionClose(ticket)`; Print result.

- [ ] **Step 5: Compile `USDJPY_Gotobi_EA.mq5`** — Expected: `0 errors, 0 warnings`.

- [ ] **Step 6: Commit** `feat: USDJPY Gotobi EA entry/exit`

### Task 3: Backtest runbook

**Files:**
- Create: `Tests/BACKTESTING.md`
- Create: `README.md` (short: what it does, inputs table, install steps)

- [ ] **Step 1: Write `Tests/BACKTESTING.md`**: Strategy Tester settings (USDJPY, M1, "Every tick based on real ticks", date range), auto DST offset explained (GMT+2/+3, US DST dates) and how to verify it (journal entry lines show 09:55 JST; live startup warning), fallback: set `AutoDSTOffset=false` + `ServerGMTOffset` for brokers on another scheme, what to check in the journal (entry log shows 09:55 JST on Gotobi days only; positions close 25 min later), and how to run `Tests/TestRunner.mq5` on a chart for PASS/FAIL.

- [ ] **Step 2: Final compile of all three `.mq5`/`.mqh`** — Expected: 0/0 each; `git status` shows no `.ex5`/`.log`.

- [ ] **Step 3: Commit** `docs: README and backtesting runbook`
