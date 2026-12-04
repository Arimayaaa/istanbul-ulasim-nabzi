-- Düzeltilmiş istasyon koordinatları İstanbul (ve Marmaray'ın uzandığı Gebze) sınırları içinde olmalı.
select istasyon_kodu, istasyon_adi, enlem, boylam
from {{ ref('dim_istasyon') }}
where enlem is not null
  and (enlem not between 40.7 and 41.6 or boylam not between 27.9 and 29.95)
