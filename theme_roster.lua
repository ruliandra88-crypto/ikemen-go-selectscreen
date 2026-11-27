-- Kategori layar select (tiap baris horizontal = satu series).
-- `slots` mengacu pada urutan SLOT di [Characters] select.def.
-- Menambah series: salin satu blok, isi name/color/slots. Warna boleh sama antar series.
-- color: 'red' 'blue' 'orange' 'purple' 'yellow' 'green' 'magenta' 'cyan' (atau angka 1-8)
return {
    enabled = true,
    wrapping = true,
    other_name = 'LAINNYA',
    categories = {
        {name = 'STREET FIGHTER',       color = 'red',     slots = {from = 1,  to = 8}},
        {name = 'THE KING OF FIGHTERS', color = 'blue',    slots = {from = 9,  to = 16}},
        {name = 'DRAGON BALL',          color = 'orange',  slots = {from = 17, to = 26}},
        {name = 'JOJO',                 color = 'purple',  slots = {from = 27, to = 30}},
        {name = 'BLEACH',               color = 'yellow',  slots = {from = 31, to = 38}},
        {name = 'ONE PIECE',            color = 'green',   slots = {from = 39, to = 47}},
        {name = 'MAGICAL GIRL',         color = 'magenta', slots = {from = 48, to = 52}},
    },
}
