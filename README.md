# USDJPY Gotobi EA

Expert Advisor MT5: **SELL USDJPY jam 09:55 JST (07:55 WIB) di hari Gotobi**, lalu close otomatis 25 menit kemudian.

- Hari Gotobi: tanggal 5, 10, 15, 20, 25, dan hari terakhir bulan. Jika jatuh Sabtu/Minggu → entry hari Jumat sebelumnya.
- Maksimal 1 posisi per hari. Aman di-restart (cek posisi & history berdasarkan magic number).
- Jam server broker disesuaikan otomatis (GMT+2 musim dingin / GMT+3 saat US DST).
- Tidak ada filter news, TP, atau trailing.

## Install
1. Copy `USDJPY_Gotobi_EA.mq5` dan `GotobiCalendar.mqh` ke folder `MQL5/Experts/USDJPY_Gotobi_EA/`.
2. Compile di MetaEditor.
3. Pasang di chart USDJPY (timeframe bebas, M1 disarankan), aktifkan Algo Trading.

## Input
| Input | Default | Keterangan |
|---|---|---|
| `Lots` | 1.0 | Ukuran lot |
| `AutoDSTOffset` | true | Offset server otomatis ikut US DST |
| `WinterGMTOffset` | 2 | Offset server di luar US DST |
| `SummerGMTOffset` | 3 | Offset server saat US DST |
| `ServerGMTOffset` | 2 | Offset tetap (dipakai jika Auto = false) |
| `EntryHourJST` / `EntryMinuteJST` | 9 / 55 | Jam entry (JST) |
| `HoldMinutes` | 25 | Close setelah N menit |
| `EmergencySL_Pips` | 0 | SL darurat dalam pips (0 = mati) |
| `MaxSpreadPoints` | 30 | Tidak entry jika spread lebih lebar |
| `ShiftWeekendToFriday` | true | Gotobi akhir pekan → Jumat |
| `MagicNumber` | 550955 | ID posisi EA |

## Risiko
Lot 1.0 dengan modal $1000 (leverage 1:500): margin ±$200, tapi setiap 10 pips melawan ≈ -$64 (±6% modal). Tanpa SL secara default.

Backtest: lihat `Tests/BACKTESTING.md`.
