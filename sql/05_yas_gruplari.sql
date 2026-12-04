-- SORU: Hangi yaş grubu raylı sistemi nasıl kullanıyor?
-- Not: Yaş bilgisi yalnızca kişiselleştirilmiş İstanbulkart'larda var; 'Bilinmiyor' hariç tutulur.

-- 5a) Yaş gruplarının payı: iş günü ve hafta sonu (2023-2025)
select f.yas_grubu,
       round(100 * sum(f.yolculuk_sayisi) filter (where d.is_gunu_mu)
             / sum(sum(f.yolculuk_sayisi) filter (where d.is_gunu_mu)) over (), 1)      as is_gunu_pay,
       round(100 * sum(f.yolculuk_sayisi) filter (where d.hafta_sonu_mu)
             / sum(sum(f.yolculuk_sayisi) filter (where d.hafta_sonu_mu)) over (), 1)   as hafta_sonu_pay
from fct_rayli_yas_gunluk f
join dim_tarih d using (tarih)
where f.yas_grubu <> 'Bilinmiyor' and d.yil between 2023 and 2025
group by 1
order by 1;

-- 5b) Sistem türüne göre yaş dağılımı (2025, %)
select s.sistem_turu,
       round(100 * sum(f.yolculuk_sayisi) filter (where f.yas_grubu = '0-19')  / sum(f.yolculuk_sayisi), 1) as yas_0_19,
       round(100 * sum(f.yolculuk_sayisi) filter (where f.yas_grubu = '20-30') / sum(f.yolculuk_sayisi), 1) as yas_20_30,
       round(100 * sum(f.yolculuk_sayisi) filter (where f.yas_grubu = '30-60') / sum(f.yolculuk_sayisi), 1) as yas_30_60,
       round(100 * sum(f.yolculuk_sayisi) filter (where f.yas_grubu = '60+')   / sum(f.yolculuk_sayisi), 1) as yas_60_ustu
from fct_rayli_yas_gunluk f
join dim_istasyon s using (istasyon_kodu)
where f.yas_grubu <> 'Bilinmiyor' and year(f.tarih) = 2025
group by 1
order by sum(f.yolculuk_sayisi) desc;

-- 5c) Okul dönemi etkisi: 0-19 yaş grubunun aylara göre payı (2023-2025 iş günleri)
select d.ay,
       round(100 * sum(f.yolculuk_sayisi) filter (where f.yas_grubu = '0-19')
             / sum(f.yolculuk_sayisi), 1)                                     as genc_payi
from fct_rayli_yas_gunluk f
join dim_tarih d using (tarih)
where f.yas_grubu <> 'Bilinmiyor' and d.is_gunu_mu and d.yil between 2023 and 2025
group by 1
order by 1;

-- 5d) 60 yaş üstünün en yoğun olduğu istasyonlar (2025, payı)
select s.istasyon_adi, s.hat_kodu, s.ilce,
       round(100 * sum(f.yolculuk_sayisi) filter (where f.yas_grubu = '60+') / sum(f.yolculuk_sayisi), 1) as yas_60_ustu_pay,
       sum(f.yolculuk_sayisi) as toplam
from fct_rayli_yas_gunluk f
join dim_istasyon s using (istasyon_kodu)
where f.yas_grubu <> 'Bilinmiyor' and year(f.tarih) = 2025
group by all
having sum(f.yolculuk_sayisi) > 500000
order by yas_60_ustu_pay desc
limit 5;
