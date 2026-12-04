-- Gün x istasyon x yaş grubu düzeyinde raylı sistem kullanımı (2022-2025).
select
    tarih,
    istasyon_kodu,
    yas_grubu,
    sum(yolculuk_sayisi)    as yolculuk_sayisi,
    sum(yolcu_sayisi)       as yolcu_sayisi
from {{ ref('stg_rayli_yas') }}
group by tarih, istasyon_kodu, yas_grubu
