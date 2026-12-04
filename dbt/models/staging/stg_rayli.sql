-- Raylı sistem günlük yolcu verisi, tüm yıllar tek tabloda.
-- Not: 2021 ve 2024 turnike bazında, diğer yıllar istasyon bazında; birleştirme fct katmanında.
select
    make_date(transaction_year::int, transaction_month::int, transaction_day::int) as tarih,
    {{ hat_kodu('line') }}                                as hat_kodu,
    trim(line)                                            as hat_adi,
    -- T3 Kadıköy-Moda tramvayında kaynakta istasyon bilgisi yok: hat düzeyinde tek kayıt
    coalesce(nullif(upper(trim(station_number)), ''), {{ hat_kodu('line') }} || '-HAT') as istasyon_kodu,
    trim(station_name)                                    as istasyon_adi,
    nullif(trim(terminal_number), '')                     as turnike_kodu,
    nullif(trim(town), '')                                as ilce,
    {{ duzelt_koordinat('latitude') }}                    as enlem,
    {{ duzelt_koordinat('longitude') }}                   as boylam,
    passage_cnt::bigint                                   as yolculuk_sayisi,  -- turnike geçişi
    passanger_cnt::bigint                                 as yolcu_sayisi      -- tekil kart
from {{ source('raw', 'rayli') }}
