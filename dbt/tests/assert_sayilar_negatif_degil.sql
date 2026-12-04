-- Yolculuk, yolcu ve araç sayıları negatif olamaz.
select 'rayli' as kaynak, tarih, yolculuk_sayisi as deger from {{ ref('fct_rayli_gunluk') }}
where yolculuk_sayisi < 0 or yolcu_sayisi < 0
union all
select 'trafik', tarih, arac_sayisi from {{ ref('fct_trafik_saatlik') }}
where arac_sayisi < 0
