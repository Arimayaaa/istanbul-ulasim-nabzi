-- Analizlerin ana tablosu: her gün için şehrin özeti.
-- Raylı sistem + trafik + hava durumu + takvim tek satırda.
with rayli as (
    select
        tarih,
        sum(yolculuk_sayisi)            as yolculuk,
        sum(yolcu_sayisi)               as yolcu,
        count(distinct istasyon_kodu)   as aktif_istasyon
    from {{ ref('fct_rayli_gunluk') }}
    group by tarih
),

/*
  VERİ KALİTESİ DÜZELTMESİ
  Normalde tekil yolcu / yolculuk oranı ~0,94'tür (çoğu yolcu günde bir kez geçer).
  Mart-Kasım 2022 arasında bu oran ~0,46'ya düşüyor: kaynakta turnike geçişleri
  iki kez sayılmış (tekil yolcu sayısı ise tutarlı). Oranı 0,7'nin altında olan günler
  şüpheli olarak işaretlenir ve yolculuk sayısı, tekil yolcu sayısının normal günlerdeki
  medyan orana bölünmesiyle tahmin edilir. Ham değer rayli_yolculuk_ham kolonunda kalır.
  (2021'de oran ~1,0; tanım farklı olabileceği için oran hesabına 2022 sonrası alınır.)
*/
normal_oran as (
    select median(yolcu / yolculuk) as oran
    from rayli
    where year(tarih) >= 2022 and yolcu / yolculuk >= 0.7
),

rayli_duzeltilmis as (
    select
        r.*,
        r.yolcu / r.yolculuk < 0.7                                  as rayli_veri_supheli_mi,
        case
            when r.yolcu / r.yolculuk < 0.7 then round(r.yolcu / n.oran)::bigint
            else r.yolculuk
        end                                                         as yolculuk_duzeltilmis
    from rayli r
    cross join normal_oran n
),

trafik as (
    select
        tarih,
        sum(arac_sayisi)                                                         as trafik_arac_sayisi,
        round(sum(agirlikli_ort_hiz * arac_sayisi) / nullif(sum(arac_sayisi), 0), 2) as trafik_ort_hiz,
        round(
            sum(agirlikli_ort_hiz * arac_sayisi) filter (where saat in (7, 8, 9, 17, 18, 19))
            / nullif(sum(arac_sayisi) filter (where saat in (7, 8, 9, 17, 18, 19)), 0)
        , 2)                                                                     as trafik_zirve_hizi,
        count(*)                                                                 as trafik_olculen_saat
    from {{ ref('fct_trafik_saatlik') }}
    group by tarih
)

select
    d.*,
    r.yolculuk_duzeltilmis      as rayli_yolculuk,
    r.yolculuk                  as rayli_yolculuk_ham,
    r.yolcu                     as rayli_tekil_yolcu,
    r.rayli_veri_supheli_mi,
    r.aktif_istasyon,
    t.trafik_arac_sayisi,
    t.trafik_ort_hiz,
    t.trafik_zirve_hizi,
    t.trafik_olculen_saat
from {{ ref('dim_tarih') }} d
left join rayli_duzeltilmis r on r.tarih = d.tarih
left join trafik t on t.tarih = d.tarih
