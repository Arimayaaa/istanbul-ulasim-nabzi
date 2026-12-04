"""
İBB saatlik toplu taşıma verisini indirir ve Parquet'e çevirir.

Neden böyle çalışıyor? (Mülakatta anlatılabilir)
  Veri seti 58 aylık CSV dosyasından oluşuyor, toplamı ~65 GB. Hepsini birden
  indirip saklamak yerine her ay için:
    1) CSV'yi indir (akış halinde, belleğe almadan)
    2) DuckDB ile sıkıştırılmış Parquet'e çevir (~10 kat küçülür)
    3) Satır sayılarını doğrula, CSV'yi sil
  Böylece diskte aynı anda tek bir aylık CSV bulunur.

  Script "kaldığı yerden devam eder": Parquet'i zaten olan aylar atlanır.
  İnternet kesilirse yeniden çalıştırmak yeterlidir.

Ham veri değiştirilmeden saklanır (tüm kolonlar metin). Tip dönüşümleri ve
temizlik dbt aşamasında yapılır (ELT yaklaşımı).

Kullanım:
  python scripts/ingest.py --list            # Ayları ve boyutları listele
  python scripts/ingest.py --months 202110   # Tek ay
  python scripts/ingest.py --all             # Tüm aylar
"""

import argparse
import json
import os
import re
import sys
import time
from datetime import datetime
from pathlib import Path

import duckdb
import requests

API_URL = "https://data.ibb.gov.tr/api/3/action/package_show?id=hourly-public-transport-data-set"
# identity: Sunucunun dosyayı anlık sıkıştırmasını (gzip) istemiyoruz. Böylece
# Content-Length başlığı gelir ve indirmenin eksiksiz olduğunu doğrulayabiliriz.
HEADERS = {"User-Agent": "istanbul-ulasim-nabzi/1.0 (open data research)", "Accept-Encoding": "identity"}

# Veri klasörü OneDrive dışında tutulur: GB'larca dosya buluta senkronize olmasın.
DATA_DIR = Path(os.environ.get("IUN_DATA_DIR", Path.home() / "veri" / "istanbul-ulasim-nabzi"))
RAW_DIR = DATA_DIR / "raw_parquet"
TMP_DIR = DATA_DIR / "tmp"
MANIFEST = DATA_DIR / "manifest.jsonl"
LOG_FILE = DATA_DIR / "ingest.log"

TR_MONTHS = {
    "ocak": 1, "şubat": 2, "mart": 3, "nisan": 4, "mayıs": 5, "haziran": 6,
    "temmuz": 7, "ağustos": 8, "eylül": 9, "ekim": 10, "kasım": 11, "aralık": 12,
}


def log(msg):
    line = f"{datetime.now():%Y-%m-%d %H:%M:%S}  {msg}"
    print(line, flush=True)
    with open(LOG_FILE, "a", encoding="utf-8") as f:
        f.write(line + "\n")


def month_key(resource):
    """Kaynağın ayını 'YYYYMM' olarak bulur.

    Önce Türkçe kaynak adından ("Ocak 2020 Toplu Ulaşım Verisi") okur; çünkü
    portalda en az bir dosya adı hatalı (Aralık 2024 -> ..._202512.csv).
    """
    name = resource.get("name", "").lower()
    m = re.match(r"(\w+)\s+(\d{4})", name)
    if m and m.group(1) in TR_MONTHS:
        return f"{m.group(2)}{TR_MONTHS[m.group(1)]:02d}"
    m = re.search(r"_(\d{6})\.csv", resource.get("url", ""))
    return m.group(1) if m else None


def list_resources():
    r = requests.get(API_URL, headers=HEADERS, timeout=60)
    r.raise_for_status()
    resources = []
    for res in r.json()["result"]["resources"]:
        key = month_key(res)
        if key:
            resources.append({"month": key, "url": res["url"], "size": res.get("size") or 0})
    return sorted(resources, key=lambda x: x["month"])


def download(url, dest, retries=3):
    """Dosyayı parça parça indirir; yarım kalan indirme .part olarak kalır."""
    part = dest.with_suffix(".part")
    for attempt in range(1, retries + 1):
        try:
            t0 = time.time()
            with requests.get(url, headers=HEADERS, stream=True, timeout=(30, 300)) as r:
                r.raise_for_status()
                expected = int(r.headers.get("Content-Length", 0))
                done, next_report = 0, 200 * 1024**2
                with open(part, "wb") as f:
                    for chunk in r.iter_content(chunk_size=8 * 1024**2):
                        f.write(chunk)
                        done += len(chunk)
                        if done >= next_report:
                            log(f"    ... {done / 1024**2:,.0f} MB indirildi ({done / 1024**2 / (time.time() - t0):.1f} MB/sn)")
                            next_report += 200 * 1024**2
            # Bütünlük kontrolü: sunucunun bildirdiği boyut kadar veri gelmiş olmalı
            if expected and done != expected:
                raise OSError(f"eksik indirme: {done:,} / {expected:,} bayt")
            part.replace(dest)
            return dest.stat().st_size
        except (requests.RequestException, OSError) as e:
            log(f"    indirme hatası (deneme {attempt}/{retries}): {e}")
            time.sleep(10 * attempt)
    raise RuntimeError(f"İndirilemedi: {url}")


def convert(csv_path, parquet_path):
    """CSV'yi Parquet'e çevirir, satır sayısını ve kolonları döner."""
    con = duckdb.connect()
    src = f"read_csv('{csv_path.as_posix()}', header=true, all_varchar=true)"
    columns = [row[0] for row in con.execute(f"DESCRIBE SELECT * FROM {src}").fetchall()]
    tmp_parquet = parquet_path.with_suffix(".tmp")
    con.execute(f"COPY (SELECT * FROM {src}) TO '{tmp_parquet.as_posix()}' (FORMAT parquet, COMPRESSION zstd)")
    rows = con.execute(f"SELECT count(*) FROM '{tmp_parquet.as_posix()}'").fetchone()[0]
    con.close()
    tmp_parquet.replace(parquet_path)
    return rows, columns


def process(res):
    month = res["month"]
    parquet_path = RAW_DIR / f"hourly_transportation_{month}.parquet"
    if parquet_path.exists():
        log(f"{month}: zaten var, atlanıyor")
        return

    log(f"{month}: indiriliyor ({res['size'] / 1024**2:,.0f} MB bekleniyor)")
    csv_path = TMP_DIR / f"hourly_transportation_{month}.csv"
    t0 = time.time()
    csv_bytes = download(res["url"], csv_path)
    t_download = time.time() - t0

    if csv_bytes < 1024:
        log(f"{month}: dosya boş ({csv_bytes} bayt), atlanıyor")
        csv_path.unlink()
        _write_manifest(month, rows=0, columns=[], csv_bytes=csv_bytes, parquet_bytes=0,
                        status="empty", seconds=round(t_download))
        return

    log(f"{month}: Parquet'e çevriliyor ({csv_bytes / 1024**2:,.0f} MB CSV)")
    t1 = time.time()
    rows, columns = convert(csv_path, parquet_path)
    parquet_bytes = parquet_path.stat().st_size
    csv_path.unlink()
    log(f"{month}: TAMAM  {rows:,} satır | {csv_bytes / 1024**2:,.0f} MB -> {parquet_bytes / 1024**2:,.0f} MB "
        f"| indirme {t_download:.0f} sn, dönüşüm {time.time() - t1:.0f} sn")
    _write_manifest(month, rows=rows, columns=columns, csv_bytes=csv_bytes,
                    parquet_bytes=parquet_bytes, status="ok", seconds=round(time.time() - t0))


def _write_manifest(month, **info):
    with open(MANIFEST, "a", encoding="utf-8") as f:
        f.write(json.dumps({"month": month, **info, "at": datetime.now().isoformat(timespec="seconds")},
                           ensure_ascii=False) + "\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--list", action="store_true", help="Ayları ve boyutları listele")
    group.add_argument("--months", nargs="+", help="İşlenecek aylar (YYYYMM)")
    group.add_argument("--all", action="store_true", help="Tüm ayları işle")
    group.add_argument("--plan", metavar="SECIM",
                       help="GitHub Actions için: 'all' veya boşlukla ayrılmış aylar -> months=[...] JSON çıktısı")
    args = parser.parse_args()

    resources = list_resources()

    if args.plan:
        wanted = set(args.plan.split())
        months = [r["month"] for r in resources if "all" in wanted or r["month"] in wanted]
        print(f"months={json.dumps(months)}")
        return

    for d in (RAW_DIR, TMP_DIR):
        d.mkdir(parents=True, exist_ok=True)
    if args.list:
        total = sum(r["size"] for r in resources)
        for r in resources:
            print(f"{r['month']}  {r['size'] / 1024**2:>8,.0f} MB")
        print(f"Toplam: {len(resources)} ay, {total / 1024**3:,.1f} GB")
        return

    selected = resources if args.all else [r for r in resources if r["month"] in set(args.months)]
    if not selected:
        sys.exit("Seçilen ay bulunamadı.")

    log(f"Başlıyor: {len(selected)} ay | veri klasörü: {DATA_DIR}")
    failed = []
    for res in selected:
        try:
            process(res)
        except Exception as e:  # Bir ay hata verirse diğerlerine devam et
            log(f"{res['month']}: HATA {e}")
            failed.append(res["month"])
    log(f"Bitti. Hatalı aylar: {failed or 'yok'}")
    if failed:
        sys.exit(1)  # GitHub Actions'ta işin başarısız görünmesi için


if __name__ == "__main__":
    main()
