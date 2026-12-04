"""
Web dashboard'u için özet veriyi DuckDB'den çıkarır: site/data/dashboard.json

~104 milyon satırlık veri, tarayıcıda hızlı açılacak birkaç yüz KB'lık bir dosyaya özetlenir.
Site (site/index.html) bu dosyayı okuyup grafikleri çizer ve GitHub Pages'te yayınlanır.

Kullanım:
  python scripts/build_dashboard.py
"""
import json
import os
from datetime import date, datetime
from decimal import Decimal
from pathlib import Path

import duckdb

DATA_DIR = Path(os.environ.get("IUN_DATA_DIR", Path.home() / "veri" / "istanbul-ulasim-nabzi"))
OUT = Path(__file__).resolve().parent.parent / "site" / "data" / "dashboard.json"


def rows(con, sql):
    """Sorgu sonucunu sözlük listesi olarak döner."""
    rel = con.sql(sql)
    cols = rel.columns
    return [dict(zip(cols, r)) for r in rel.fetchall()]


def to_json(o):
    if isinstance(o, (date, datetime)):
        return o.isoformat()
    if isinstance(o, Decimal):
        return float(o)
    raise TypeError(type(o))


def main():
    con = duckdb.connect(str(DATA_DIR / "istanbul.duckdb"), read_only=True)
    d = {"olusturulma": datetime.now().isoformat(timespec="minutes")}

    # --- Genel sayılar
    d["kpi"] = rows(con, """
        select
            (select count(*) from stg_trafik)                         as trafik_satir,
            (select count(*) from stg_rayli)                          as rayli_satir,
            (select count(*) from stg_rayli_yas)                      as rayli_yas_satir,
            (select count(*) from dim_istasyon)                       as istasyon,
            (select count(*) from dim_bolge)                          as bolge,
            (select count(distinct hat_kodu) from dim_istasyon)       as hat,
            (select round(sum(rayli_yolculuk) / 1e6) from mart_sehir_gunluk where yil = 2025) as rayli_2025_milyon
    """)[0]

    # --- Günlük seri (7 günlük hareketli ortalama ile)
    d["gunluk"] = rows(con, """
        select tarih,
               round(avg(rayli_yolculuk) over w / 1e6, 3)  as rayli_7g,
               round(avg(trafik_ort_hiz) over w, 2)        as hiz_7g,
               round(toplam_yagis_mm, 1)                   as yagis,
               rayli_veri_supheli_mi                       as supheli
        from mart_sehir_gunluk
        window w as (order by tarih rows between 6 preceding and current row)
        order by tarih
    """)

    # --- Hava etkisi (aynı ayın kuru iş günlerine göre)
    d["hava"] = rows(con, """
        with g as (select * from mart_sehir_gunluk where is_gunu_mu),
        k as (select yil_ay, avg(rayli_yolculuk) r, avg(trafik_arac_sayisi) a, avg(trafik_zirve_hizi) h
              from g where hava_tipi = 'Kuru' group by 1)
        select g.hava_tipi, count(*) as gun,
               round(100 * avg(g.rayli_yolculuk / k.r - 1), 1)     as rayli,
               round(100 * avg(g.trafik_arac_sayisi / k.a - 1), 1) as arac,
               round(100 * avg(g.trafik_zirve_hizi / k.h - 1), 1)  as hiz
        from g join k using (yil_ay)
        where g.hava_tipi <> 'Kuru'
        group by 1
        order by case g.hava_tipi when 'Yağışlı' then 1 when 'Çok yağışlı' then 2 else 3 end
    """)
    d["yagis_doz"] = rows(con, """
        with g as (select *, avg(trafik_zirve_hizi) over (partition by yil_ay) ay_ort
                   from mart_sehir_gunluk
                   where is_gunu_mu and trafik_zirve_hizi is not null and toplam_kar_cm = 0)
        select case when toplam_yagis_mm < 1 then '0-1 mm' when toplam_yagis_mm < 5 then '1-5 mm'
                    when toplam_yagis_mm < 10 then '5-10 mm' when toplam_yagis_mm < 20 then '10-20 mm'
                    else '20+ mm' end as aralik,
               min(toplam_yagis_mm) as sira, count(*) as gun,
               round(100 * avg(trafik_zirve_hizi / ay_ort - 1), 1) as hiz
        from g group by 1 order by sira
    """)

    # --- Ramazan: saatlik trafik (Ramazan vs. öncesi/sonrası 30 gün)
    d["ramazan"] = rows(con, """
        with r as (select yil, min(tarih) basla, max(tarih) bitis from dim_tarih where ramazan_mi group by yil),
        g as (select dt.tarih, dt.ramazan_mi from dim_tarih dt join r on r.yil = dt.yil
              where dt.is_gunu_mu and dt.yil between 2021 and 2024
                and (dt.ramazan_mi
                     or dt.tarih between r.basla - interval 30 day and r.basla - interval 1 day
                     or dt.tarih between r.bitis + interval 5 day and r.bitis + interval 35 day))
        select t.saat,
               round(avg(t.agirlikli_ort_hiz) filter (where g.ramazan_mi), 1)     as ramazan_hiz,
               round(avg(t.agirlikli_ort_hiz) filter (where not g.ramazan_mi), 1) as normal_hiz,
               round(100 * (avg(t.arac_sayisi) filter (where g.ramazan_mi)
                          / avg(t.arac_sayisi) filter (where not g.ramazan_mi) - 1), 1) as arac_fark
        from fct_trafik_saatlik t join g using (tarih)
        group by 1 order by 1
    """)
    d["gun_tipi"] = rows(con, """
        select case when dini_bayram_mi then 'Dini bayram' when resmi_tatil_mi then 'Diğer resmi tatil'
                    when hafta_sonu_mu then 'Hafta sonu' else 'İş günü' end as tip,
               round(avg(rayli_yolculuk) / 1e6, 2) as rayli,
               round(avg(trafik_ort_hiz), 1)      as hiz
        from mart_sehir_gunluk where yil in (2023, 2024)
        group by 1 order by rayli desc
    """)

    # --- Isı haritası: haftanın günü x saat ortalama hız
    d["isi"] = rows(con, """
        select d.haftanin_gunu as g, t.saat as s, round(avg(t.agirlikli_ort_hiz), 1) as v
        from fct_trafik_saatlik t join dim_tarih d using (tarih)
        where d.yil in (2023, 2024) and not d.resmi_tatil_mi
        group by 1, 2 order by 1, 2
    """)

    # --- Harita: istasyonlar (2025 günlük ortalama yolculuk)
    d["istasyonlar"] = rows(con, """
        select s.istasyon_adi as ad, s.hat_kodu as hat, s.sistem_turu as tur, s.ilce,
               round(s.enlem, 5) as lat, round(s.boylam, 5) as lon,
               round(sum(f.yolculuk_sayisi) / count(distinct f.tarih)) as gunluk
        from fct_rayli_gunluk f join dim_istasyon s using (istasyon_kodu)
        where year(f.tarih) = 2025 and s.enlem is not null
        group by all
        having gunluk > 0
        order by gunluk desc
    """)
    # --- Harita: trafik bölgeleri (2024 iş günleri, zirve saat hızı)
    d["bolgeler"] = rows(con, """
        select round(b.enlem, 4) as lat, round(b.boylam, 4) as lon, b.yaklasik_ilce as ilce,
               round(avg(f.zirve_saat_hizi), 1) as hiz,
               round(avg(f.arac_sayisi)) as arac
        from fct_trafik_gunluk_bolge f
        join dim_bolge b using (geohash)
        join dim_tarih d using (tarih)
        where d.yil = 2024 and d.is_gunu_mu and f.zirve_saat_hizi is not null
        group by all
        having count(*) >= 200 and avg(f.arac_sayisi) >= 500
    """)

    # --- Hatlar: 2023 -> 2025 (ortak hatlar) ve 2025 hacmi
    d["hatlar"] = rows(con, """
        select s.hat_kodu as hat, any_value(s.sistem_turu) as tur,
               round(sum(f.yolculuk_sayisi) filter (where year(f.tarih) = 2023) / 1e6, 1) as y2023,
               round(sum(f.yolculuk_sayisi) filter (where year(f.tarih) = 2025) / 1e6, 1) as y2025
        from fct_rayli_gunluk f join dim_istasyon s using (istasyon_kodu)
        group by 1
        having y2025 >= 1
        order by y2025 desc
    """)

    # --- Yaş grupları
    d["yas_sistem"] = rows(con, """
        select s.sistem_turu as tur, f.yas_grubu as yas,
               round(100 * sum(f.yolculuk_sayisi) / sum(sum(f.yolculuk_sayisi)) over (partition by s.sistem_turu), 1) as pay
        from fct_rayli_yas_gunluk f join dim_istasyon s using (istasyon_kodu)
        where f.yas_grubu <> 'Bilinmiyor' and year(f.tarih) = 2025
        group by 1, 2 order by 1, 2
    """)
    d["yas_okul"] = rows(con, """
        select d.ay,
               round(100 * sum(f.yolculuk_sayisi) filter (where f.yas_grubu = '0-19') / sum(f.yolculuk_sayisi), 1) as genc
        from fct_rayli_yas_gunluk f join dim_tarih d using (tarih)
        where f.yas_grubu <> 'Bilinmiyor' and d.is_gunu_mu and d.yil between 2023 and 2025
        group by 1 order by 1
    """)

    # --- Pandemi: aylık zirve hızı ve raylı sistem endeksi
    d["pandemi_trafik"] = rows(con, """
        select yil_ay as ay, round(avg(trafik_zirve_hizi), 1) as zirve_hiz
        from mart_sehir_gunluk
        where is_gunu_mu and trafik_zirve_hizi is not null and yil_ay <= '2022-12'
        group by 1 order by 1
    """)
    d["pandemi_rayli"] = rows(con, """
        with a as (select yil, ay, yil_ay, avg(rayli_yolculuk) r from mart_sehir_gunluk
                   where is_gunu_mu and rayli_yolculuk is not null group by all)
        select a.yil_ay as ay, round(100 * a.r / b.r) as endeks
        from a join a b on b.ay = a.ay and b.yil = 2024
        where a.yil in (2021, 2022) order by 1
    """)

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(d, ensure_ascii=False, default=to_json, separators=(",", ":")), encoding="utf-8")
    print(f"{OUT}  {OUT.stat().st_size / 1024:,.0f} KB")
    for k, v in d.items():
        if isinstance(v, list):
            print(f"  {k:15} {len(v):>6} satır")


if __name__ == "__main__":
    main()
