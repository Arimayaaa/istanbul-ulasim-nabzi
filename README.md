# 🚇 İstanbul'un Nabzı – Toplu Taşıma Analizi

İBB'nin İstanbulkart kaynaklı **saatlik toplu taşıma verisi** (Ocak 2020 – Ekim 2024, 58 ay, ~65 GB)
üzerinde uçtan uca bir büyük veri ve analiz projesi.

> 🚧 Proje geliştirme aşamasındadır.

## Cevaplanacak sorular

- Pandemi toplu taşımayı ne kadar etkiledi ve toparlanma ne kadar sürdü?
- Yağmur ve kar toplu taşıma kullanımını nasıl değiştiriyor?
- Bayramlar, Ramazan ve okul tatilleri şehrin hareketini nasıl etkiliyor?
- Hangi ulaşım türü, hat ve ilçe büyüyor ya da küçülüyor?
- Gelecek haftanın yolcu sayısı tahmin edilebilir mi?

## Veri hattı

```
İBB Açık Veri (58 × ~1,5 GB CSV)
   │  GitHub Actions: bulutta indir → DuckDB ile Parquet'e çevir → bütünlük kontrolü
   ▼
GitHub Release "raw-data" (aylık Parquet dosyaları)
   │  dbt + DuckDB: temizlik, modelleme, veri testleri
   ▼
Analiz ve Evidence ile canlı web dashboard
```

### Neden bulutta indirme?
İBB sunucusu her bağlantıyı yaklaşık 95 saniyede kesiyor ve kaldığı yerden devam etmeyi
(HTTP Range) desteklemiyor. Ev bağlantısıyla bu sürede en fazla ~420 MB iniyor, oysa aylık
dosyalar 1-1,7 GB. İndirme bu yüzden GitHub Actions üzerinde, ay başına ayrı bir iş olarak
çalışır ([`ingest.yml`](.github/workflows/ingest.yml)). Her iş:

1. CSV'yi akış halinde indirir ve boyutunu sunucunun bildirdiği değerle karşılaştırır.
2. DuckDB ile sıkıştırılmış Parquet'e çevirir (ham veri değiştirilmez, tüm kolonlar metin).
3. Satır sayısını ve kolonları bir manifest dosyasına yazar.
4. Parquet'i ve manifest'i Release'e yükler. Zaten yüklenmiş aylar atlanır.

## Veri seti

[İBB Açık Veri Portalı – Hourly Public Transport Data Set](https://data.ibb.gov.tr/en/dataset/hourly-public-transport-data-set)
(İBB Açık Veri Lisansı)
