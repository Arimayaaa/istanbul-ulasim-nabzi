-- SORU: Trafik ne zaman ve nerede en sıkışık?

-- 6a) Haftanın günü x saat: ortalama hız (2023-2024, tatiller hariç) - ısı haritası verisi
select d.haftanin_gunu, d.gun_adi, t.saat,
       round(avg(t.agirlikli_ort_hiz), 1) as ort_hiz
from fct_trafik_saatlik t
join dim_tarih d using (tarih)
where d.yil in (2023, 2024) and not d.resmi_tatil_mi
group by all
order by d.haftanin_gunu, t.saat;

-- 6b) Haftanın en yavaş 5 saati
select d.gun_adi, t.saat,
       round(avg(t.agirlikli_ort_hiz), 1) as ort_hiz
from fct_trafik_saatlik t
join dim_tarih d using (tarih)
where d.yil in (2023, 2024) and not d.resmi_tatil_mi
group by all
order by ort_hiz
limit 5;

-- 6c) Zirve saatlerde en yavaş bölgeler (2024 iş günleri, yeterli ölçümü olan bölgeler)
select b.geohash, b.yaklasik_ilce, b.en_yakin_istasyon, round(b.enlem, 4) as enlem, round(b.boylam, 4) as boylam,
       round(avg(f.zirve_saat_hizi), 1) as zirve_hizi,
       round(avg(f.arac_sayisi))        as gunluk_arac
from fct_trafik_gunluk_bolge f
join dim_bolge b using (geohash)
join dim_tarih d using (tarih)
where d.yil = 2024 and d.is_gunu_mu and f.zirve_saat_hizi is not null
group by all
having count(*) >= 200 and avg(f.arac_sayisi) >= 2000
order by zirve_hizi
limit 10;

-- 6d) Yıllara göre zirve saat hızı (trafik kötüleşiyor mu?)
select yil,
       round(avg(trafik_zirve_hizi), 1) as is_gunu_zirve_hizi,
       round(avg(trafik_arac_sayisi) / 1e3) as is_gunu_arac_bin
from mart_sehir_gunluk
where is_gunu_mu and trafik_zirve_hizi is not null and yil <= 2024
group by 1
order by 1;
