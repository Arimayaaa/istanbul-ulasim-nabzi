-- Tekil yolcu sayısı, yolculuk (turnike geçişi) sayısından fazla olamaz.
-- Turnike verisi toplandığında küçük sapmalar olabileceği için uyarı seviyesinde.
{{ config(severity='warn') }}
select tarih, istasyon_kodu, yolcu_sayisi, yolculuk_sayisi
from {{ ref('fct_rayli_gunluk') }}
where yolcu_sayisi > yolculuk_sayisi
