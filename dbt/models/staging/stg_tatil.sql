select
    tarih::date   as tarih,
    tatil_adi
from {{ source('raw', 'tatil') }}
