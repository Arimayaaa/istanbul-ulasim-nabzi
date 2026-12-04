-- Trafik bölgeleri: 6 karakterli geohash (~1,2 km x 0,6 km'lik kareler).
select
    geohash,
    left(geohash, 5)                as geohash_5,   -- ~4,9 km x 4,9 km, haritada gruplamak için
    avg(enlem)                      as enlem,
    avg(boylam)                     as boylam,
    count(*)                        as olcum_sayisi,
    min(tarih_saat)::date           as ilk_olcum,
    max(tarih_saat)::date           as son_olcum
from {{ ref('stg_trafik') }}
group by geohash
