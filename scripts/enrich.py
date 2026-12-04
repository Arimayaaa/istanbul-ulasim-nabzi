"""
Ulaşım verisini zenginleştirmek için dış kaynakları indirir:

  hava    İstanbul'un saatlik hava durumu (Open-Meteo Historical Weather API, ERA5)
          Sıcaklık, yağış, yağmur, kar, rüzgâr ve hava durumu kodu
  tatil   Türkiye resmi tatilleri (Python `holidays` paketi), dini bayramlar dahil

Neden? "Yağmurda insanlar metroya mı kayıyor?", "Bayramda şehir ne kadar boşalıyor?"
gibi soruları cevaplamak için ulaşım verisi bu tablolarla tarih/saat üzerinden birleştirilir.

Kullanım:
  python scripts/enrich.py
"""

import json
from datetime import date
from pathlib import Path

import duckdb
import holidays
import requests

from ingest import DATA_DIR, HEADERS, RAW_DIR, log

START, END = date(2020, 1, 1), date(2025, 12, 31)

# İstanbul merkezi (Fatih). Open-Meteo ~9 km çözünürlüklü ERA5-Land verisi döner.
LAT, LON = 41.01, 28.98
WEATHER_VARS = ["temperature_2m", "precipitation", "rain", "snowfall", "wind_speed_10m", "weather_code"]


def fetch_weather():
    url = "https://archive-api.open-meteo.com/v1/archive"
    params = {
        "latitude": LAT, "longitude": LON,
        "start_date": START.isoformat(), "end_date": END.isoformat(),
        "hourly": ",".join(WEATHER_VARS), "timezone": "Europe/Istanbul",
    }
    r = requests.get(url, params=params, headers={"User-Agent": HEADERS["User-Agent"]}, timeout=120)
    r.raise_for_status()
    hourly = r.json()["hourly"]

    out_dir = RAW_DIR / "hava"
    out_dir.mkdir(parents=True, exist_ok=True)
    tmp_json = DATA_DIR / "tmp" / "hava.json"
    tmp_json.parent.mkdir(parents=True, exist_ok=True)
    # Sütun bazlı JSON'u satır bazlı yaz, DuckDB ile Parquet'e çevir
    rows = [dict(zip(hourly, values)) for values in zip(*hourly.values())]
    tmp_json.write_text("\n".join(json.dumps(r) for r in rows), encoding="utf-8")
    out = out_dir / "hava_saatlik.parquet"
    duckdb.execute(f"""
        COPY (SELECT * FROM read_json('{tmp_json.as_posix()}', format='newline_delimited'))
        TO '{out.as_posix()}' (FORMAT parquet, COMPRESSION zstd)
    """)
    tmp_json.unlink()
    log(f"hava: TAMAM  {len(rows):,} saat ({rows[0]['time']} - {rows[-1]['time']})")


def build_holidays():
    tr = holidays.Turkey(years=range(START.year, END.year + 1), language="tr")
    rows = [{"tarih": d.isoformat(), "tatil_adi": name} for d, name in sorted(tr.items())]
    out_dir = RAW_DIR / "tatil"
    out_dir.mkdir(parents=True, exist_ok=True)
    out = out_dir / "tatiller.parquet"
    con = duckdb.connect()
    con.execute("CREATE TABLE t (tarih VARCHAR, tatil_adi VARCHAR)")
    con.executemany("INSERT INTO t VALUES (?, ?)", [(r["tarih"], r["tatil_adi"]) for r in rows])
    con.execute(f"COPY t TO '{out.as_posix()}' (FORMAT parquet)")
    log(f"tatil: TAMAM  {len(rows)} tatil günü ({START.year}-{END.year})")


if __name__ == "__main__":
    fetch_weather()
    build_holidays()
