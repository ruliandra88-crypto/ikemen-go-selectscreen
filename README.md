# Select screen gaya BlazBlue (v1) — original art

Layout: 3 baris series (scroll vertikal untuk series lain), 8 karakter per baris (scroll horizontal),
panel warna besar di kiri/kanan yang berganti sesuai series di bawah kursor, bar nama hitam di bawah.
Semua art dibuat sendiri (procedural), tidak memakai aset game lain.

## File
- `system.def`, `system.sff`, `selectui.sff` — layout dan art (kursor ada di system.sff, sisanya di selectui.sff)
- `theme_select.lua` — modul scroll tak terbatas (punyamu) + tampilan baru
- `theme_roster.lua` — daftar series (nama, warna, rentang slot). Warna boleh sama antar series
- `select.def` — roster uji (52 karakter, 7 series). Nama folder harus cocok dengan folder di `chars/`
- `sufont.def` + `Poppins-Bold.ttf` — font teks (lisensi OFL, `Poppins-OFL.txt`)

## Menambah series
Salin satu blok di `theme_roster.lua`: `{name = 'BLEACH', color = 'yellow', slots = {from = 31, to = 38}}`
Warna: red, blue, orange, purple, yellow, green, magenta, cyan (atau angka 1-8).

## Tinggi karakter besar (supaya kecil / sedang / raksasa tetap proporsional)
Karakter besar adalah animasi stand-nya sendiri. Lua mengukur frame pertama (dari kaki sampai ujung sprite):
tinggi sampai `knee` dibiarkan natural, kelebihannya hanya dihitung `ratio`, dan tidak pernah lewat `cap`.
Karakter kecil tidak pernah diperbesar. Ubah di `theme_roster.lua` (opsional):
`fighter = {scale = 1.15, knee = 470, ratio = 0.5, cap = 570}`
Posisi: kaki di y=650 (bar nama menutup bagian bawah), sumbu x 175 (P1) dan 1105 (P2) di `system.def`.

## Catatan jujur
- Belum dijalankan di Ikemen GO asli; diuji dengan mesin tiruan dan simulasi gambar. Kalau ada yang salah, kirim screenshot.
- "Baris fokus": engine memakai ukuran sel yang sama untuk semua baris, jadi baris fokus tidak benar-benar membesar.
  Efeknya dibuat dengan menggelapkan baris yang tidak dipilih + garis cahaya + kursor bersudut.
- Banner series sementara berupa nama teks. Untuk logo sendiri: masukkan ke selectui.sff dan ganti item banner (nanti kita atur).
- Stage select belum disesuaikan (posisinya masih bawaan lama dan bisa menimpa bar nama). Dikerjakan nanti.
- Tombol "Color Select / Preset" belum dipasang (menunggu cek controller).
- Layout team menu (Simul/Tag) belum disesuaikan dengan layout baru.
