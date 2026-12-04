-- Şehir geneli saatlik trafik: ~100 milyon satır saat başına tek satıra iner.
-- Ortalama hız araç sayısıyla ağırlıklandırılır (yoğun yollar daha çok etkiler).
select
    tarih_saat,
    tarih_saat::date                                        as tarih,
    hour(tarih_saat)                                        as saat,
    sum(arac_sayisi)                                        as arac_sayisi,
    round(sum(ort_hiz * arac_sayisi) / nullif(sum(arac_sayisi), 0), 2) as agirlikli_ort_hiz,
    round(avg(ort_hiz), 2)                                  as basit_ort_hiz,
    count(*)                                                as olculen_bolge_sayisi
from {{ ref('stg_trafik') }}
where ort_hiz between 1 and 200   -- gerçek dışı hızlar (ör. 243 km/sa) dışarıda
group by tarih_saat
