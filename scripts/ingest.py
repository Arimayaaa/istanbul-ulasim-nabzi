"""
İBB Açık Veri Portalı'ndan ulaşım veri setlerini indirir ve Parquet'e çevirir.

Veri setleri:
  rayli      Raylı sistemler istasyon bazlı günlük yolcu sayıları (yıllık dosyalar)
  rayli_yas  Aynı veri, yaş grubu kırılımlı (yıllık dosyalar)
  trafik     Saatlik trafik yoğunluğu: bölge (geohash) bazında hız ve araç sayısı
             (aylık dosyalar, toplam ~7 GB / ~100 milyon satır)

Neden böyle çalışıyor? (Mülakatta anlatılabilir)
  - İBB sunucusu her bağlantıyı ~95 saniyede kesiyor ve yarım kalan indirmeye
    devam etmeyi (HTTP Range) desteklemiyor. Bu yüzden her dosya tek seferde
    indirilir, boyutu sunucunun bildirdiği değerle karşılaştırılır; eksikse
    baştan yeniden denenir.
  - İBB yurt dışı bağlantıları engellediği için (GitHub Actions denendi:
    ConnectTimeout) indirme yerelde çalışır.
  - Her dosya: indir -> DuckDB ile sıkıştırılmış Parquet'e çevir -> satır
    sayısını kaydet -> CSV'yi sil. Diskte aynı anda tek CSV bulunur.
  - "Kaldığı yerden devam eder": Parquet'i zaten olan dosyalar atlanır.

Ham veri değiştirilmeden saklanır (tüm kolonlar metin). Tip dönüşümleri ve
temizlik dbt aşamasında yapılır (ELT yaklaşımı).

Kullanım:
  python scripts/ingest.py --list                    # Tüm dosyaları listele
  python scripts/ingest.py --dataset rayli           # Bir veri seti
  python scripts/ingest.py --dataset trafik --keys 202411 202412
  python scripts/ingest.py --all                     # Hepsi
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

API = "https://data.ibb.gov.tr/api/3/action/package_show?id="
# identity: Sunucunun dosyayı anlık sıkıştırmasını (gzip) istemiyoruz. Böylece
# Content-Length başlığı gelir ve indirmenin eksiksiz olduğunu doğrulayabiliriz.
HEADERS = {"User-Agent": "istanbul-ulasim-nabzi/1.0 (open data research)", "Accept-Encoding": "identity"}

# İBB portalındaki veri seti kimlikleri ve dosya anahtarının türü (yıl / ay)
DATASETS = {
    "rayli": {"package": "rayli-sistemler-istasyon-bazli-yolcu-ve-yolculuk-sayilari", "period": "year"},
    "rayli_yas": {"package": "yas-grubuna-gore-rayli-sistemler-istasyon-bazli-yolcu-ve-yolculuk-sayilari",
                  "period": "year"},
    "trafik": {"package": "hourly-traffic-density-data-set", "period": "month"},
}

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


def file_key(resource, period):
    """Dosyanın dönemini bulur: yıllık dosyalar için 'YYYY', aylık için 'YYYYMM'.

    Önce Türkçe kaynak adından okur ("Ocak 2020 Trafik Yoğunluk Verisi",
    "2024 Yılı Raylı Sistemler ..."), olmazsa dosya adına bakar.
    """
    name = resource.get("name", "").lower()
    if period == "month":
        m = re.match(r"(\w+)\s+(\d{4})", name)
        if m and m.group(1) in TR_MONTHS:
            return f"{m.group(2)}{TR_MONTHS[m.group(1)]:02d}"
        m = re.search(r"_(\d{6})\.csv", resource.get("url", ""))
        return m.group(1) if m else None
    m = re.search(r"\b(20\d{2})\b", name) or re.search(r"(20\d{2})", resource.get("url", ""))
    return m.group(1) if m else None


def list_resources(dataset):
    info = DATASETS[dataset]
    r = requests.get(API + info["package"], headers=HEADERS, timeout=60)
    r.raise_for_status()
    resources = []
    for res in r.json()["result"]["resources"]:
        key = file_key(res, info["period"])
        if key:
            resources.append({"dataset": dataset, "key": key, "url": res["url"],
                              "format": (res.get("format") or "").upper(), "size": res.get("size") or 0})
    return sorted(resources, key=lambda x: x["key"])


def download(url, dest, retries=4):
    """Dosyayı akış halinde indirir ve eksiksiz geldiğini doğrular."""
    part = dest.with_suffix(".part")
    for attempt in range(1, retries + 1):
        try:
            t0 = time.time()
            with requests.get(url, headers=HEADERS, stream=True, timeout=(30, 120)) as r:
                r.raise_for_status()
                expected = int(r.headers.get("Content-Length", 0))
                done = 0
                with open(part, "wb") as f:
                    for chunk in r.iter_content(chunk_size=4 * 1024**2):
                        f.write(chunk)
                        done += len(chunk)
            # Bütünlük kontrolü: sunucunun bildirdiği boyut kadar veri gelmiş olmalı
            if expected and done != expected:
                raise OSError(f"eksik indirme: {done:,} / {expected:,} bayt")
            part.replace(dest)
            log(f"    indirildi: {done / 1024**2:,.1f} MB, {time.time() - t0:.0f} sn")
            return done
        except (requests.RequestException, OSError) as e:
            log(f"    indirme hatası (deneme {attempt}/{retries}): {e}")
            time.sleep(10 * attempt)
    part.unlink(missing_ok=True)
    raise RuntimeError(f"İndirilemedi: {url}")


def ensure_utf8(csv_path):
    """Dosya UTF-8 değilse Windows-1254'ten (eski Türkçe kodlama) UTF-8'e çevirir.

    İBB'nin bazı yıllık dosyaları (ör. 2022-2023 raylı sistem) Windows-1254 ile
    kaydedilmiş: "Beyoğlu" içindeki "ğ" tek bayt (0xF0). DuckDB yalnızca UTF-8
    okuduğu için bu dosyalar önce dönüştürülür. Döndürdüğü değer: bulunan kodlama.
    """
    import codecs
    decoder = codecs.getincrementaldecoder("utf-8")()
    try:
        with open(csv_path, "rb") as f:
            while chunk := f.read(8 * 1024**2):
                decoder.decode(chunk)
            decoder.decode(b"", final=True)
        return "utf-8"
    except UnicodeDecodeError:
        pass
    converted = csv_path.with_suffix(".utf8")
    with open(csv_path, "r", encoding="cp1254", newline="") as src, \
         open(converted, "w", encoding="utf-8", newline="") as dst:
        while text := src.read(8 * 1024**2):
            dst.write(text)
    converted.replace(csv_path)
    return "cp1254"


def convert(csv_path, parquet_path):
    """CSV'yi Parquet'e çevirir, satır sayısını ve kolonları döner."""
    con = duckdb.connect()
    src = f"read_csv('{csv_path.as_posix()}', header=true, all_varchar=true)"
    columns = [row[0] for row in con.execute(f"DESCRIBE SELECT * FROM {src}").fetchall()]
    tmp_parquet = parquet_path.with_suffix(".tmp")
    con.execute(f"COPY (SELECT * FROM {src}) TO '{tmp_parquet.as_posix()}' (FORMAT parquet, COMPRESSION zstd)")
    rows = con.execute(f"SELECT count(*) FROM read_parquet('{tmp_parquet.as_posix()}')").fetchone()[0]
    con.close()
    tmp_parquet.replace(parquet_path)
    return rows, columns


def process(res):
    ds, key = res["dataset"], res["key"]
    label = f"{ds}/{key}"
    out_dir = RAW_DIR / ds
    out_dir.mkdir(parents=True, exist_ok=True)
    parquet_path = out_dir / f"{ds}_{key}.parquet"
    if parquet_path.exists():
        log(f"{label}: zaten var, atlanıyor")
        return
    if res["format"] != "CSV":
        log(f"{label}: {res['format']} formatında, CSV değil; atlanıyor")
        _write_manifest(res, status="skipped_format")
        return

    log(f"{label}: indiriliyor (portal: {res['size'] / 1024**2:,.0f} MB)")
    csv_path = TMP_DIR / f"{ds}_{key}.csv"
    t0 = time.time()
    csv_bytes = download(res["url"], csv_path)

    if csv_bytes < 1024:
        log(f"{label}: dosya boş ({csv_bytes} bayt), atlanıyor")
        csv_path.unlink()
        _write_manifest(res, status="empty", csv_bytes=csv_bytes)
        return

    encoding = ensure_utf8(csv_path)
    if encoding != "utf-8":
        log(f"    kodlama {encoding}, UTF-8'e çevrildi")
    rows, columns = convert(csv_path, parquet_path)
    parquet_bytes = parquet_path.stat().st_size
    csv_path.unlink()
    log(f"{label}: TAMAM  {rows:,} satır | {csv_bytes / 1024**2:,.0f} MB -> {parquet_bytes / 1024**2:,.0f} MB")
    _write_manifest(res, status="ok", encoding=encoding, rows=rows, columns=columns, csv_bytes=csv_bytes,
                    parquet_bytes=parquet_bytes, seconds=round(time.time() - t0))


def _write_manifest(res, **info):
    entry = {"dataset": res["dataset"], "key": res["key"], **info,
             "source_url": res["url"], "at": datetime.now().isoformat(timespec="seconds")}
    with open(MANIFEST, "a", encoding="utf-8") as f:
        f.write(json.dumps(entry, ensure_ascii=False) + "\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--list", action="store_true", help="Tüm dosyaları ve boyutları listele")
    group.add_argument("--dataset", nargs="+", choices=DATASETS, help="İşlenecek veri setleri")
    group.add_argument("--all", action="store_true", help="Tüm veri setlerini işle")
    parser.add_argument("--keys", nargs="+", help="Sadece bu dönemler (YYYY veya YYYYMM)")
    args = parser.parse_args()

    for d in (RAW_DIR, TMP_DIR):
        d.mkdir(parents=True, exist_ok=True)

    names = list(DATASETS) if (args.all or args.list) else args.dataset
    resources = [r for ds in names for r in list_resources(ds)]

    if args.list:
        for ds in names:
            items = [r for r in resources if r["dataset"] == ds]
            total = sum(r["size"] for r in items)
            print(f"{ds}: {len(items)} dosya, {total / 1024**3:,.2f} GB "
                  f"({items[0]['key']} - {items[-1]['key']})")
        return

    if args.keys:
        resources = [r for r in resources if r["key"] in set(args.keys)]
    if not resources:
        sys.exit("Seçilen dosya bulunamadı.")

    log(f"Başlıyor: {len(resources)} dosya | veri klasörü: {DATA_DIR}")
    failed = []
    for res in resources:
        try:
            process(res)
        except Exception as e:  # Bir dosya hata verirse diğerlerine devam et
            log(f"{res['dataset']}/{res['key']}: HATA {e}")
            failed.append(f"{res['dataset']}/{res['key']}")
    log(f"Bitti. Hatalı dosyalar: {failed or 'yok'}")
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    main()
