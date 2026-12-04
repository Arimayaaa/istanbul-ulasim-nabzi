-- Trafik bölgeleri: 6 karakterli geohash (~1,2 km x 0,6 km'lik kareler).
-- Okunabilir konum için her bölgeye en yakın raylı sistem istasyonunun ilçesi atanır
-- (yaklaşık; ilçe sınırı verisi kullanılmadığı için sınıra yakın bölgelerde yanılabilir).
with bolgeler as (
    select
        geohash,
        avg(enlem)              as enlem,
        avg(boylam)             as boylam,
        count(*)                as olcum_sayisi,
        min(tarih_saat)::date   as ilk_olcum,
        max(tarih_saat)::date   as son_olcum
    from {{ ref('stg_trafik') }}
    group by geohash
),

istasyonlar as (
    select istasyon_adi, ilce, enlem, boylam
    from {{ ref('dim_istasyon') }}
    where enlem is not null and ilce is not null
),

en_yakin as (
    select
        b.geohash,
        -- İstanbul enleminde 1 derece boylam ~84 km, 1 derece enlem ~111 km
        arg_min(i.ilce, sqrt(power((b.enlem - i.enlem) * 111, 2) + power((b.boylam - i.boylam) * 84, 2)))         as ilce,
        arg_min(i.istasyon_adi, sqrt(power((b.enlem - i.enlem) * 111, 2) + power((b.boylam - i.boylam) * 84, 2))) as en_yakin_istasyon,
        min(sqrt(power((b.enlem - i.enlem) * 111, 2) + power((b.boylam - i.boylam) * 84, 2)))                   as istasyona_uzaklik_km
    from bolgeler b
    cross join istasyonlar i
    group by b.geohash
)

select
    b.geohash,
    left(b.geohash, 5)                              as geohash_5,   -- ~4,9 km x 4,9 km
    b.enlem,
    b.boylam,
    case when e.istasyona_uzaklik_km <= 5 then e.ilce end  as yaklasik_ilce,
    e.en_yakin_istasyon,
    round(e.istasyona_uzaklik_km, 2)                as istasyona_uzaklik_km,
    b.olcum_sayisi,
    b.ilk_olcum,
    b.son_olcum
from bolgeler b
left join en_yakin e using (geohash)
