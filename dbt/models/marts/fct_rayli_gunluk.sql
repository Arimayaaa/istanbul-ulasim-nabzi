-- Gün x istasyon düzeyinde raylı sistem kullanımı.
-- 2021 ve 2024 turnike bazında geldiği için istasyon düzeyine toplanır. Not: yolcu_sayisi
-- (tekil kart) turnikeler toplanınca az miktarda fazla sayılabilir; ana ölçü yolculuk_sayisi.
select
    tarih,
    istasyon_kodu,
    sum(yolculuk_sayisi)    as yolculuk_sayisi,
    sum(yolcu_sayisi)       as yolcu_sayisi
from {{ ref('stg_rayli') }}
group by tarih, istasyon_kodu
