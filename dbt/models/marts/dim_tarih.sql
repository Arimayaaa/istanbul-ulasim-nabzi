-- Takvim boyutu: her gün için tatil, bayram, Ramazan, pandemi dönemi ve günlük hava durumu.
with gunler as (
    select unnest(generate_series(date '2020-01-01', date '2025-12-31', interval 1 day))::date as tarih
),

tatiller as (
    select tarih, string_agg(tatil_adi, ', ') as tatil_adi
    from {{ ref('stg_tatil') }}
    group by tarih
),

-- Ramazan ayı: Ramazan Bayramı'nın ilk gününden önceki 30 gün (yaklaşık; ay 29 veya 30 gün sürer)
ramazan_bayrami_ilk_gun as (
    select min(tarih) as bayram_tarihi
    from {{ ref('stg_tatil') }}
    where tatil_adi like 'Ramazan Bayramı%'
    group by year(tarih)
),

hava as (
    select
        tarih_saat::date                    as tarih,
        round(avg(sicaklik_c), 1)           as ort_sicaklik_c,
        max(sicaklik_c)                     as max_sicaklik_c,
        min(sicaklik_c)                     as min_sicaklik_c,
        round(sum(yagis_mm), 1)             as toplam_yagis_mm,
        round(sum(kar_cm), 1)               as toplam_kar_cm,
        round(max(ruzgar_kmh), 1)           as max_ruzgar_kmh
    from {{ ref('stg_hava') }}
    group by 1
)

select
    g.tarih,
    year(g.tarih)                                       as yil,
    quarter(g.tarih)                                    as ceyrek,
    month(g.tarih)                                      as ay,
    strftime(g.tarih, '%Y-%m')                          as yil_ay,
    day(g.tarih)                                        as gun,
    isodow(g.tarih)                                     as haftanin_gunu,   -- 1 = Pazartesi
    case isodow(g.tarih)
        when 1 then 'Pazartesi' when 2 then 'Salı' when 3 then 'Çarşamba' when 4 then 'Perşembe'
        when 5 then 'Cuma' when 6 then 'Cumartesi' else 'Pazar'
    end                                                 as gun_adi,
    isodow(g.tarih) in (6, 7)                           as hafta_sonu_mu,
    t.tarih is not null                                 as resmi_tatil_mi,
    t.tatil_adi,
    coalesce(t.tatil_adi like '%Ramazan Bayramı%' or t.tatil_adi like '%Kurban Bayramı%', false)
                                                        as dini_bayram_mi,
    exists (
        select 1 from ramazan_bayrami_ilk_gun r
        where g.tarih between r.bayram_tarihi - interval 30 day and r.bayram_tarihi - interval 1 day
    )                                                   as ramazan_mi,
    not (isodow(g.tarih) in (6, 7) or t.tarih is not null) as is_gunu_mu,
    case
        when g.tarih < date '2020-03-11' then '1 - Pandemi öncesi'       -- Türkiye'de ilk vaka
        when g.tarih < date '2021-07-01' then '2 - Pandemi kısıtlamaları' -- kısıtlamaların büyük ölçüde kalkması
        else '3 - Normalleşme sonrası'
    end                                                 as pandemi_donemi,
    h.ort_sicaklik_c,
    h.max_sicaklik_c,
    h.min_sicaklik_c,
    h.toplam_yagis_mm,
    h.toplam_kar_cm,
    h.max_ruzgar_kmh,
    case
        when h.toplam_kar_cm > 0.5  then 'Karlı'
        when h.toplam_yagis_mm >= 10 then 'Çok yağışlı'
        when h.toplam_yagis_mm >= 1  then 'Yağışlı'
        else 'Kuru'
    end                                                 as hava_tipi
from gunler g
left join tatiller t on t.tarih = g.tarih
left join hava h on h.tarih = g.tarih
