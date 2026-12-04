-- Gün x bölge düzeyinde trafik; zirve saat (hafta içi 07-09 ve 17-19) hızı ayrıca hesaplanır.
select
    tarih_saat::date                                        as tarih,
    geohash,
    sum(arac_sayisi)                                        as arac_sayisi,
    round(sum(ort_hiz * arac_sayisi) / nullif(sum(arac_sayisi), 0), 2) as agirlikli_ort_hiz,
    round(
        sum(ort_hiz * arac_sayisi) filter (where hour(tarih_saat) in (7, 8, 9, 17, 18, 19))
        / nullif(sum(arac_sayisi) filter (where hour(tarih_saat) in (7, 8, 9, 17, 18, 19)), 0)
    , 2)                                                    as zirve_saat_hizi,
    count(*)                                                as olculen_saat_sayisi
from {{ ref('stg_trafik') }}
where ort_hiz between 1 and 200
group by 1, 2
