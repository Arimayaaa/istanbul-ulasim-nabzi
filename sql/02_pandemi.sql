-- SORU: Pandemi trafiği ve raylı sistemi nasıl etkiledi, toparlanma ne kadar sürdü?
-- Trafik verisi 2020 başından var: Ocak-Şubat 2020 (pandemi öncesi) = 100 kabul edilir.
-- Raylı sistem verisi 2021'de başlıyor: 2024 aynı ayı = 100 kabul edilir.

-- 2a) Aylık trafik endeksi (iş günleri, Ocak-Şubat 2020 = 100)
with aylik as (
    select yil_ay,
           avg(trafik_arac_sayisi) as arac,
           avg(trafik_zirve_hizi)  as zirve_hiz
    from mart_sehir_gunluk
    where is_gunu_mu and trafik_arac_sayisi is not null
    group by yil_ay
),
baz as (
    select avg(arac) as arac, avg(zirve_hiz) as zirve_hiz from aylik where yil_ay in ('2020-01', '2020-02')
)
select a.yil_ay,
       round(100 * a.arac / b.arac)           as arac_endeksi,
       round(a.zirve_hiz, 1)                  as zirve_hizi_kmh
from aylik a cross join baz b
order by a.yil_ay;

-- 2b) Raylı sistem: her ayın günlük ortalaması, 2024'ün aynı ayına göre (%)
with aylik as (
    select yil, ay, avg(rayli_yolculuk) as rayli
    from mart_sehir_gunluk
    where is_gunu_mu and rayli_yolculuk is not null
    group by yil, ay
)
select a.yil, a.ay,
       round(a.rayli / 1e6, 2)                         as gunluk_milyon,
       round(100 * a.rayli / b.rayli)                  as endeks_2024_ayni_ay
from aylik a
join aylik b on b.ay = a.ay and b.yil = 2024
where a.yil in (2021, 2022)
order by a.yil, a.ay;

-- 2c) Dönem özeti (iş günleri)
select pandemi_donemi,
       count(*)                                         as is_gunu,
       round(avg(trafik_arac_sayisi) / 1e3)             as ort_arac_bin,
       round(avg(trafik_zirve_hizi), 1)                 as ort_zirve_hizi,
       round(avg(rayli_yolculuk) / 1e6, 2)              as ort_rayli_milyon
from mart_sehir_gunluk
where is_gunu_mu
group by 1
order by 1;
