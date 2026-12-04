-- SORU: Hangi istasyonlar ve hatlar büyüyor, hangileri küçülüyor?
-- 2023 ve 2025 karşılaştırılır (ikisi de veri kalitesi sorunu olmayan tam yıllar).

-- 4a) Sistem türüne göre yıllık yolculuk (milyon) - AYNI KAPSAM
-- DİKKAT: 2022-2023 kaynak dosyalarında M8, M9 ve F4 hatları yok (o yıllarda çalışıyorlardı).
-- Adil karşılaştırma için yalnızca her iki yılda da verisi olan hatlar alınır.
with ortak_hatlar as (
    select s.hat_kodu
    from fct_rayli_gunluk f join dim_istasyon s using (istasyon_kodu)
    where year(f.tarih) in (2023, 2025)
    group by 1
    having count(distinct year(f.tarih)) = 2
)
select s.sistem_turu,
       round(sum(f.yolculuk_sayisi) filter (where year(f.tarih) = 2023) / 1e6, 1) as y2023_milyon,
       round(sum(f.yolculuk_sayisi) filter (where year(f.tarih) = 2025) / 1e6, 1) as y2025_milyon,
       round(100 * (sum(f.yolculuk_sayisi) filter (where year(f.tarih) = 2025)
                  / sum(f.yolculuk_sayisi) filter (where year(f.tarih) = 2023) - 1), 1) as degisim_yuzde
from fct_rayli_gunluk f
join dim_istasyon s using (istasyon_kodu)
where s.hat_kodu in (select hat_kodu from ortak_hatlar)
group by 1
order by y2025_milyon desc;

-- 4b) Hatlara göre 2023 -> 2025 değişim
select s.hat_kodu,
       any_value(s.hat_adi)                                                        as hat_adi,
       round(sum(f.yolculuk_sayisi) filter (where year(f.tarih) = 2023) / 1e6, 1) as y2023_milyon,
       round(sum(f.yolculuk_sayisi) filter (where year(f.tarih) = 2025) / 1e6, 1) as y2025_milyon,
       round(100 * (sum(f.yolculuk_sayisi) filter (where year(f.tarih) = 2025)
                  / nullif(sum(f.yolculuk_sayisi) filter (where year(f.tarih) = 2023), 0) - 1), 1) as degisim_yuzde
from fct_rayli_gunluk f
join dim_istasyon s using (istasyon_kodu)
group by 1
order by y2025_milyon desc;

-- 4c) En yoğun 10 istasyon (2025, günlük ortalama)
select s.istasyon_adi, s.hat_kodu, s.ilce,
       round(sum(f.yolculuk_sayisi) / count(distinct f.tarih)) as gunluk_ort_yolculuk
from fct_rayli_gunluk f
join dim_istasyon s using (istasyon_kodu)
where year(f.tarih) = 2025
group by all
order by gunluk_ort_yolculuk desc
limit 10;

-- 4d) En çok büyüyen ve küçülen istasyonlar (2023'te günde en az 2.000 yolculuk olanlar)
with yillik as (
    select istasyon_kodu,
           sum(yolculuk_sayisi) filter (where year(tarih) = 2023) / count(distinct tarih) filter (where year(tarih) = 2023) as g2023,
           sum(yolculuk_sayisi) filter (where year(tarih) = 2025) / count(distinct tarih) filter (where year(tarih) = 2025) as g2025
    from fct_rayli_gunluk
    group by 1
)
(select 'Büyüyen' as yon, s.istasyon_adi, s.hat_kodu, s.ilce, round(y.g2023) g2023, round(y.g2025) g2025,
        round(100 * (y.g2025 / y.g2023 - 1), 1) as degisim_yuzde
 from yillik y join dim_istasyon s using (istasyon_kodu)
 where y.g2023 >= 2000 and y.g2025 is not null
 order by degisim_yuzde desc limit 5)
union all
(select 'Küçülen', s.istasyon_adi, s.hat_kodu, s.ilce, round(y.g2023), round(y.g2025),
        round(100 * (y.g2025 / y.g2023 - 1), 1)
 from yillik y join dim_istasyon s using (istasyon_kodu)
 where y.g2023 >= 2000 and y.g2025 is not null
 order by 7 asc limit 5);
