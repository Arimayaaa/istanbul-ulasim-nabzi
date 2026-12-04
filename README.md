# 🚇 İstanbul'un Nabzı – Raylı Sistem ve Trafik Analizi

İBB Açık Veri Portalı'ndaki **raylı sistem yolcu verisi** ile **saatlik trafik yoğunluğu verisini**
hava durumu ve resmi tatillerle birleştiren uçtan uca bir büyük veri ve analiz projesi.

> 🚧 Proje geliştirme aşamasındadır.

## Cevaplanacak sorular

- Yağmurlu ve karlı günlerde insanlar metroya mı kayıyor, trafik ne kadar yavaşlıyor?
- Pandemi sonrası trafik ve raylı sistem kullanımı nasıl değişti?
- Hangi istasyonlar ve ilçeler büyüyor, hangileri küçülüyor?
- Hangi yaş grubu raylı sistemi ne kadar kullanıyor?
- Bayramlarda ve tatillerde şehir nasıl boşalıyor?
- Trafiğin en sıkışık olduğu saatler ve bölgeler hangileri?

## Veri setleri

| Veri seti | Kapsam | Ayrıntı | Boyut |
|---|---|---|---|
| [Raylı sistemler istasyon bazlı yolcu sayıları](https://data.ibb.gov.tr/dataset/rayli-sistemler-istasyon-bazli-yolcu-ve-yolculuk-sayilari) | 2021-2025 | Günlük, istasyon ve turnike bazında | ~0,2 GB |
| [Yaş grubuna göre raylı sistem yolcuları](https://data.ibb.gov.tr/dataset/yas-grubuna-gore-rayli-sistemler-istasyon-bazli-yolcu-ve-yolculuk-sayilari) | 2022-2025 | Günlük, istasyon ve yaş grubu bazında | ~0,25 GB |
| [Saatlik trafik yoğunluğu](https://data.ibb.gov.tr/dataset/hourly-traffic-density-data-set) | 2020-01 – 2025-01 | Saatlik, geohash bölgesi bazında hız ve araç sayısı | ~7 GB, ~100 milyon satır |

Kaynak: İBB Açık Veri Portalı (İBB Açık Veri Lisansı).

Zenginleştirme ([`scripts/enrich.py`](scripts/enrich.py)):

| Veri | Kaynak | Ayrıntı |
|---|---|---|
| Saatlik hava durumu | [Open-Meteo Historical Weather API](https://open-meteo.com/en/docs/historical-weather-api) | 2020-2025, sıcaklık, yağış, kar, rüzgâr (52.608 saat) |
| Resmi tatiller | Python [`holidays`](https://pypi.org/project/holidays/) paketi | Dini bayramlar dahil 83 gün |

**Toplam: ~104 milyon satır.** CSV'de ~7,4 GB olan veri Parquet'te ~0,7 GB yer kaplıyor.

## Veri hattı

```
İBB Açık Veri (71 CSV dosyası, ~7,4 GB)
   │  scripts/ingest.py: indir → boyut kontrolü → DuckDB ile Parquet'e çevir → manifest
   ▼
Yerel Parquet deposu (~10 kat daha küçük)
   │  dbt + DuckDB: temizlik, modelleme, veri testleri
   ▼
Analiz ve Evidence ile canlı web dashboard
```

### İndirme sırasında karşılaşılan sorunlar ve çözümler

- **Sunucu bağlantıları ~95 saniyede kesiyor ve yarım kalan indirmeye devam etmeyi (HTTP Range) desteklemiyor.**
  Her dosya tek seferde indirilir. Gelen bayt sayısı sunucunun bildirdiği `Content-Length` ile
  karşılaştırılır; eksikse dosya baştan yeniden indirilir.
- **İBB yurt dışından gelen bağlantıları engelliyor.** İndirmeyi GitHub Actions üzerinde çalıştırmak
  denendi, ancak bağlantı hiç kurulamadı (`ConnectTimeout`). Bu yüzden indirme yerelde çalışır.
- **Portal meta verisi güvenilir değil.** Dosya boyutları ve bazı dosya adları hatalı. Dönem, Türkçe
  kaynak adından ("Ocak 2020 ...") okunur ve her dosyanın gerçek satır sayısı `manifest.jsonl` dosyasına yazılır.
- **Dosyalar farklı karakter kodlamalarıyla kaydedilmiş.** 2022-2023 raylı sistem dosyaları UTF-8 değil,
  Windows-1254 ile kaydedilmiş ("Beyoğlu" içindeki "ğ" tek bayt). Script kodlamayı tespit edip UTF-8'e çevirir
  ve kullanılan kodlamayı manifest'e yazar. Bu yıllarda kolon sırası da farklı ve turnike kolonu yok.
- **Ham veri değiştirilmez.** Tüm kolonlar metin olarak saklanır; tip dönüşümleri dbt'de yapılır (ELT).

## Çalıştırma

```bash
python -m venv .venv
.venv\Scripts\pip install -r requirements-ingest.txt
.venv\Scripts\python scripts/ingest.py --list     # dosyaları listele
.venv\Scripts\python scripts/ingest.py --all      # hepsini indir (kaldığı yerden devam eder)
.venv\Scripts\python scripts/enrich.py            # hava durumu ve tatiller
```
