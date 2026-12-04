-- Trafik verisinde 2020-01-01 ile 2025-01-31 arasında eksik saat olmamalı.
-- Eksik saatler kaynakta yok demektir; uyarı olarak raporlanır.
{{ config(severity='warn') }}
with beklenen as (
    select unnest(generate_series(timestamp '2020-01-01', timestamp '2025-01-31 23:00', interval 1 hour)) as tarih_saat
)
select b.tarih_saat
from beklenen b
left join {{ ref('fct_trafik_saatlik') }} t using (tarih_saat)
where t.tarih_saat is null
