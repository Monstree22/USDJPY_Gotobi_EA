# Backtest & Verifikasi

## 1. Jalankan TestRunner (cek logika kalender)
1. Copy `Tests/TestRunner.mq5` ke `MQL5/Scripts/` **dan** `GotobiCalendar.mqh` ke `MQL5/` (karena include-nya `../GotobiCalendar.mqh`), atau pertahankan struktur folder project apa adanya di dalam `MQL5/Experts/USDJPY_Gotobi_EA/`.
2. Compile, lalu drag script ke chart mana pun.
3. Tab **Experts** harus menunjukkan `TestRunner done: 33 passed, 0 failed`.

## 2. Strategy Tester
- Expert: `USDJPY_Gotobi_EA`, Symbol: **USDJPY**, Period: **M1**.
- Modelling: **Every tick based on real ticks** (atau minimal "Every tick"). Hindari "Open prices only" — entry bisa terlewat.
- Deposit 1000 USD, Leverage 1:500.
- Rentang tanggal: minimal 1 tahun, supaya mencakup musim panas & musim dingin.

## 3. Jam broker (DST)
- 09:55 JST = 00:55 GMT. Server GMT+2 → **02:55**, server GMT+3 → **03:55**.
- `AutoDSTOffset=true` (default) mengikuti US DST (Minggu ke-2 Maret s/d Minggu ke-1 November) — pola sebagian besar broker MT5.
- Cara cek: di journal tester, setiap entry tercetak `server ... | JST ...`. JST harus selalu `09:55:xx`. Lalu buka chart M1 di jam server tersebut: harga harus di sekitar Tokyo fix.
- Di akun live, saat EA dipasang akan muncul pesan `Server GMT offset ... matches` atau `WARNING` jika tidak cocok.
- Broker dengan skema lain (mis. GMT+0 tetap, atau GMT+3 sepanjang tahun): set `AutoDSTOffset=false` dan isi `ServerGMTOffset`.

## 4. Yang dicek di hasil
- Entry hanya di hari Gotobi (atau Jumat sebelum Gotobi akhir pekan), satu kali per hari.
- Setiap posisi close ±25 menit setelah open.
- Bandingkan winrate / profit factor per tahun dan per musim (DST vs non-DST).
- Coba variasi `HoldMinutes` dan `EntryMinuteJST` via Optimization bila perlu.
