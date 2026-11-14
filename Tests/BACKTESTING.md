# Backtest & Verifikasi

## 1. Jalankan TestRunner (cek logika kalender)
1. Copy `Tests/TestRunner.mq5` ke `MQL5/Scripts/` **dan** `GotobiCalendar.mqh` ke `MQL5/` (karena include-nya `../GotobiCalendar.mqh`), lalu compile dari `MQL5/Scripts/`.
2. Compile, lalu drag script ke chart mana pun.
3. Tab **Experts** harus menunjukkan `TestRunner done: 36 passed, 0 failed`.

## 2. Strategy Tester
- Expert: `USDJPY_Gotobi_EA`, Symbol: **USDJPY**, Period: **M1**.
- Modelling: **Every tick based on real ticks** (atau minimal "Every tick"). Hindari "Open prices only" — entry bisa terlewat.
- Deposit 1000 USD, Leverage 1:500.
- Rentang tanggal: minimal 1 tahun, supaya mencakup musim panas & musim dingin.

## 3. Jam broker (DST)
- 09:55 JST = 00:55 GMT. Server GMT+2 → **02:55**, server GMT+3 → **03:55**.
- `AutoDSTOffset=true` (default):
  - **Akun live:** offset diukur langsung dari jam broker setiap saat (`TimeTradeServer() - TimeGMT()`), jadi benar untuk broker US-DST, EU-DST, maupun offset tetap.
  - **Strategy Tester:** tidak ada jam GMT asli, jadi memakai aturan US DST (GMT+2, GMT+3 dari Minggu ke-2 Maret s/d Minggu ke-1 November) — pola sebagian besar broker MT5.
- Cara cek: di journal tester, setiap entry tercetak `server ... | JST ...`. JST harus selalu `09:55:xx`. Lalu buka chart M1 di jam server tersebut: harga harus di sekitar Tokyo fix.
- Di akun live, saat EA dipasang akan muncul `Server GMT offset now +X ... 09:55 JST = HH:55 server time`.
- Backtest untuk broker non-US-DST: ubah `WinterGMTOffset`/`SummerGMTOffset`, atau `AutoDSTOffset=false` + `ServerGMTOffset` untuk broker offset tetap. Broker EU-DST akan meleset 1 jam di tester selama ±3 minggu/tahun (pertengahan–akhir Maret, akhir Oktober).

## 4. Yang dicek di hasil
- Entry hanya di hari Gotobi (atau Jumat sebelum Gotobi akhir pekan), satu kali per hari.
- Setiap posisi close ±25 menit setelah open.
- Bandingkan winrate / profit factor per tahun dan per musim (DST vs non-DST).
- Coba variasi `HoldMinutes` dan `EntryMinuteJST` via Optimization bila perlu.
