# USDJPY Gotobi EA — Design (short)

## Intent
Automate the user's own Gotobi rule on MT5: on Gotobi days, Japanese importers buy USD
into the Tokyo fix (9:55 JST); the user sells USDJPY at the fix and exits 25 minutes later.

## Rules (from the user)
- Symbol: USDJPY. Direction: SELL only.
- Entry: 9:55 JST (= 7:55 WIB), only on Gotobi days.
- Exit: close the position 25 minutes after entry.
- Lot 1.0, account ~$1000, leverage 1:500 (margin ~ $200/lot — fits).
- News filter: explicitly dropped for now ("lewati news aja").
- Platform: MQL5 Expert Advisor (Pine Script considered and dropped by the user).

## Goals / non-goals
- Goal: exact, reliable time-based execution; backtestable in MT5 Strategy Tester.
- Non-goals: news filter, trailing/TP logic, other symbols, buy side.
- Anti-goal: entering twice in one day, or entering at the wrong clock time because of
  broker server-time offset.

## Approaches
1. Single-file time/calendar EA (chosen) — logic is pure schedule, no pattern detection.
2. Modular multi-file structure like XAUUSD_Scalper_EA — rejected, no signal modules to separate.
3. Pine Script on TradingView — rejected by user; cannot execute on MT5 without a paid bridge.

## Design
- Gotobi days: day-of-month 5, 10, 15, 20, 25 and last day of month. If that falls on
  Sat/Sun, trade the preceding Friday instead (Claude's call; input `ShiftWeekendToFriday`, default true).
- Time: convert server time -> JST (JST = GMT+9, no DST). Server offset is automatic by default
  (user: "sesuaikan aja jamnya"): `AutoDSTOffset=true` uses `WinterGMTOffset`=2 / `SummerGMTOffset`=3
  following the US DST calendar (2nd Sunday March -> 1st Sunday November), the common MT5 broker
  convention; works in Strategy Tester. `AutoDSTOffset=false` uses fixed `ServerGMTOffset`.
  Inputs `EntryHourJST`=9, `EntryMinuteJST`=55.
- Entry: market SELL when JST clock reaches entry time on a Gotobi day; max 1 trade/day
  (tracked by date + magic number, robust to EA restart by checking history/open positions).
- Exit: close after `HoldMinutes` (default 25) from actual open time.
- Inputs also: `Lots`=1.0, `EmergencySL_Pips`=0 (0 = off), `MaxSpreadPoints` (skip if wider),
  `MagicNumber`.
- Margin check before sending; if insufficient, log a warning and skip (no forced order).

## Claude's calls (user may override)
- Weekend shift to Friday; spread filter; optional emergency SL default off.

## Verification
- Compile via MetaEditor under Wine: 0 errors, 0 warnings.
- Backtest runbook for MT5 Strategy Tester (manual step for the user).
