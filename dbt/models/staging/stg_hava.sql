select
    "time"::timestamp         as tarih_saat,
    temperature_2m::double    as sicaklik_c,
    precipitation::double     as yagis_mm,
    rain::double              as yagmur_mm,
    snowfall::double          as kar_cm,
    wind_speed_10m::double    as ruzgar_kmh,
    weather_code::int         as hava_kodu
from {{ source('raw', 'hava') }}
