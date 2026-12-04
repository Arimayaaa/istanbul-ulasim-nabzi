-- SORU: Yağmur ve kar trafiği ve raylı sistemi nasıl etkiliyor?
-- YÖNTEM: Mevsim ve yıllık trendin etkisini ayırmak için her günü, AYNI AYIN kuru iş günleri
-- ortalamasıyla karşılaştırıyoruz. Sadece iş günleri (hafta sonu ve tatiller hariç).

-- 1a) Hava tipine göre, aynı ayın kuru iş günlerine kıyasla değişim (%)
with is_gunleri as (
    select * from mart_sehir_gunluk where is_gunu_mu
),
kuru_ay_ortalamasi as (
    select yil_ay,
           avg(rayli_yolculuk)     as rayli_kuru,
           avg(trafik_arac_sayisi) as arac_kuru,
           avg(trafik_zirve_hizi)  as hiz_kuru
    from is_gunleri
    where hava_tipi = 'Kuru'
    group by yil_ay
)
select
    g.hava_tipi,
    count(*)                                                            as gun_sayisi,
    round(100 * avg(g.rayli_yolculuk / k.rayli_kuru - 1), 1)            as rayli_degisim_yuzde,
    round(100 * avg(g.trafik_arac_sayisi / k.arac_kuru - 1), 1)         as arac_degisim_yuzde,
    round(100 * avg(g.trafik_zirve_hizi / k.hiz_kuru - 1), 1)           as zirve_hiz_degisim_yuzde
from is_gunleri g
join kuru_ay_ortalamasi k using (yil_ay)
group by g.hava_tipi
order by case g.hava_tipi when 'Kuru' then 1 when 'Yağışlı' then 2 when 'Çok yağışlı' then 3 else 4 end;

-- 1b) Yağış miktarı arttıkça zirve saat hızı nasıl değişiyor? (dozaj-etki ilişkisi)
with is_gunleri as (
    select *, avg(trafik_zirve_hizi) over (partition by yil_ay) as ay_ort_hiz
    from mart_sehir_gunluk
    where is_gunu_mu and trafik_zirve_hizi is not null and toplam_kar_cm = 0
)
select
    case
        when toplam_yagis_mm < 1  then '1) 0-1 mm'
        when toplam_yagis_mm < 5  then '2) 1-5 mm'
        when toplam_yagis_mm < 10 then '3) 5-10 mm'
        when toplam_yagis_mm < 20 then '4) 10-20 mm'
        else '5) 20+ mm'
    end                                                       as yagis_araligi,
    count(*)                                                  as gun_sayisi,
    round(avg(trafik_zirve_hizi), 1)                          as ort_zirve_hizi,
    round(100 * avg(trafik_zirve_hizi / ay_ort_hiz - 1), 1)   as ay_ortalamasina_gore_yuzde
from is_gunleri
group by 1
order by 1;

-- 1c) En karlı ve en yağışlı iş günleri (2025 sonrası trafik verisi yok)
select tarih, gun_adi, toplam_yagis_mm, toplam_kar_cm, ort_sicaklik_c,
       round(rayli_yolculuk / 1e6, 2) as rayli_milyon, trafik_zirve_hizi
from mart_sehir_gunluk
where is_gunu_mu and (toplam_kar_cm > 0.5 or toplam_yagis_mm >= 20)
order by toplam_kar_cm desc, toplam_yagis_mm desc
limit 8;
