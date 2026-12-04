-- Yaş grubuna göre raylı sistem günlük yolcu verisi.
select
    make_date(transaction_year::int, transaction_month::int, transaction_day::int) as tarih,
    {{ hat_kodu('line') }}                                as hat_kodu,
    -- T3 Kadıköy-Moda tramvayında kaynakta istasyon bilgisi yok: hat düzeyinde tek kayıt
    coalesce(nullif(upper(trim(station_number)), ''), {{ hat_kodu('line') }} || '-HAT') as istasyon_kodu,
    case trim(age)
        when '<20'   then '0-19'
        when '20-30' then '20-30'
        when '30-60' then '30-60'
        when '60+'   then '60+'
        else 'Bilinmiyor'  -- kaynakta hem 'Unknown' hem yazım hatalı 'Unkown' var
    end                                                   as yas_grubu,
    passage_cnt::bigint                                   as yolculuk_sayisi,
    passanger_cnt::bigint                                 as yolcu_sayisi
from {{ source('raw', 'rayli_yas') }}
