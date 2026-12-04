-- Her gün x istasyon tek satır olmalı (aynı gün iki kez sayılmamalı).
select tarih, istasyon_kodu, count(*) as n
from {{ ref('fct_rayli_gunluk') }}
group by 1, 2
having count(*) > 1
