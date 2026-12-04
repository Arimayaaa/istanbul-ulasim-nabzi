-- SORU: Bayramlarda ve Ramazan'da şehir nasıl hareket ediyor?

-- 3a) Gün tipine göre ortalama raylı sistem ve trafik (2023-2024; iki temiz ve tam yıl)
select
    case
        when dini_bayram_mi then '4) Dini bayram'
        when resmi_tatil_mi then '3) Diğer resmi tatil'
        when hafta_sonu_mu  then '2) Hafta sonu'
        else '1) İş günü'
    end                                            as gun_tipi,
    count(*)                                       as gun,
    round(avg(rayli_yolculuk) / 1e6, 2)            as rayli_milyon,
    round(avg(trafik_arac_sayisi) / 1e3)           as arac_bin,
    round(avg(trafik_ort_hiz), 1)                  as ort_hiz
from mart_sehir_gunluk
where yil in (2023, 2024)
group by 1
order by 1;

-- 3b) Ramazan'da saatlik trafik: iftar saatinde ne oluyor?
-- Mevsim etkisini ayırmak için Ramazan günleri, Ramazan'dan hemen önceki 30 gün ve
-- bayramdan sonraki 30 günle karşılaştırılır (iş günleri, 2021-2024).
with ramazan_donemleri as (
    select yil, min(tarih) as basla, max(tarih) as bitis
    from dim_tarih where ramazan_mi group by yil
),
gunler as (
    select d.tarih,
           d.ramazan_mi
    from dim_tarih d
    join ramazan_donemleri r on r.yil = d.yil
    where d.is_gunu_mu and d.yil between 2021 and 2024
      and (d.ramazan_mi
           or d.tarih between r.basla - interval 30 day and r.basla - interval 1 day
           or d.tarih between r.bitis + interval 5 day and r.bitis + interval 35 day)  -- bayram tatili sonrası
)
select
    t.saat,
    round(avg(t.agirlikli_ort_hiz) filter (where g.ramazan_mi), 1)          as ramazan_hiz,
    round(avg(t.agirlikli_ort_hiz) filter (where not g.ramazan_mi), 1)      as cevre_gunler_hiz,
    round(100 * (avg(t.arac_sayisi) filter (where g.ramazan_mi)
               / avg(t.arac_sayisi) filter (where not g.ramazan_mi) - 1), 1) as arac_farki_yuzde
from fct_trafik_saatlik t
join gunler g using (tarih)
group by t.saat
order by t.saat;

-- 3c) Bayram arifesi ve bayram: Kurban Bayramı 2024 çevresinde günlük seyir
select d.tarih, d.gun_adi, coalesce(d.tatil_adi, '') as tatil,
       round(m.rayli_yolculuk / 1e6, 2) as rayli_milyon,
       round(m.trafik_arac_sayisi / 1e3) as arac_bin,
       m.trafik_ort_hiz
from dim_tarih d
join mart_sehir_gunluk m using (tarih)
where d.tarih between date '2024-06-10' and date '2024-06-25'
order by d.tarih;
