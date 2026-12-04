-- İstasyon boyutu. İstasyon adları yıllara göre farklı yazıldığı için ad olarak en güncel
-- kullanılan alınır; koordinat olarak geçerli değerlerin medyanı.
select
    istasyon_kodu,
    coalesce(arg_max(istasyon_adi, tarih) filter (where istasyon_adi is not null),
             arg_max(hat_adi, tarih))                   as istasyon_adi,  -- Tünel'de ad yok
    arg_max(hat_kodu, tarih)                            as hat_kodu,
    arg_max(hat_adi, tarih)                             as hat_adi,
    case
        when arg_max(hat_kodu, tarih) like 'M%'  then 'Metro'
        when arg_max(hat_kodu, tarih) like 'T%' and arg_max(hat_kodu, tarih) not like 'TF%'
                                                 and arg_max(hat_kodu, tarih) <> 'TCDD' then 'Tramvay'
        when arg_max(hat_kodu, tarih) like 'F%'  then 'Füniküler'
        when arg_max(hat_kodu, tarih) like 'TF%' then 'Teleferik'
        when arg_max(hat_kodu, tarih) = 'TCDD'   then 'Marmaray / Banliyö'
        when arg_max(hat_kodu, tarih) = 'IETT'   then 'Tünel'
        else 'Diğer'
    end                                                 as sistem_turu,
    mode(ilce)                                          as ilce,
    median(enlem) filter (where enlem between 40.7 and 41.6)     as enlem,
    median(boylam) filter (where boylam between 27.9 and 29.95)  as boylam,
    min(tarih)                                          as ilk_veri_tarihi,
    max(tarih)                                          as son_veri_tarihi
from {{ ref('stg_rayli') }}
group by istasyon_kodu
