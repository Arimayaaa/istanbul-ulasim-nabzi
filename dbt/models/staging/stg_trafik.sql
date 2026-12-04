-- Saatlik trafik yoğunluğu (~100 milyon satır). View olarak kalır; özetler fct katmanında.
select
    "DATE_TIME"::timestamp            as tarih_saat,
    "GEOHASH"                         as geohash,
    "LATITUDE"::double                as enlem,
    "LONGITUDE"::double               as boylam,
    "MINIMUM_SPEED"::int              as min_hiz,
    "MAXIMUM_SPEED"::int              as max_hiz,
    "AVERAGE_SPEED"::int              as ort_hiz,
    "NUMBER_OF_VEHICLES"::int         as arac_sayisi
from {{ source('raw', 'trafik') }}
