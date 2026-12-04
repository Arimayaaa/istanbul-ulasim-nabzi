# 🚇 İstanbul'un Nabzı – Raylı Sistem ve Trafik Analizi

İBB Açık Veri Portalı'ndaki **raylı sistem yolcu verisi** ile **saatlik trafik yoğunluğu verisini**
hava durumu ve resmi tatillerle birleştiren uçtan uca bir büyük veri ve analiz projesi.

**🌐 Canlı dashboard: [arimayaaa.github.io/istanbul-ulasim-nabzi](https://arimayaaa.github.io/istanbul-ulasim-nabzi/)**

## Cevaplanacak sorular

- Yağmurlu ve karlı günlerde insanlar metroya mı kayıyor, trafik ne kadar yavaşlıyor?
- Pandemi sonrası trafik ve raylı sistem kullanımı nasıl değişti?
- Hangi istasyonlar ve ilçeler büyüyor, hangileri küçülüyor?
- Hangi yaş grubu raylı sistemi ne kadar kullanıyor?
- Bayramlarda ve tatillerde şehir nasıl boşalıyor?
- Trafiğin en sıkışık olduğu saatler ve bölgeler hangileri?

## Öne çıkan bulgular

Ayrıntılar, yöntem ve kısıtlar: [docs/analiz_bulgulari.md](docs/analiz_bulgulari.md) · Sorgular: [sql/](sql/)

| | Bulgu |
|---|---|
| 🌧️ | Çok yağışlı günlerde zirve saat trafiği **%3,7 yavaşlıyor**; karlı günlerde raylı sistem kullanımı **%14 düşüyor**. İnsanlar yağmurda metroya kaymıyor, yolculuğu erteliyor. |
| 🦠 | Trafik pandemi şokundan **2-3 ayda** toparlandı, raylı sistem ise **~1,5 yılda**. |
| 🌙 | Ramazan'da iftar saatinde (20:00) trafikteki araç sayısı **%23 azalıyor**. |
| 🎉 | Dini bayramlarda trafik **%38 azalıyor**, ortalama hız %14 artıyor. |
| 🚇 | Aynı hatlar karşılaştırıldığında 2023 → 2025: Marmaray %+6, metro %+4, tramvay %-4. Bakırköy uzatmasıyla M3 **%+104**. |
| 🚗 | Haftanın en sıkışık saati **Çarşamba 18:00**; en yavaş bölgeler Bağcılar çevresinde (zirvede 15-16 km/sa). |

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
scripts/build_dashboard.py → site/ (ECharts + Leaflet) → GitHub Pages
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

## Veri modeli (dbt + DuckDB)

`dbt build` tüm modelleri kurar ve 44 veri testini çalıştırır (~30 saniye, ~104 milyon satır).

```
staging (view, ham Parquet üzerinde)        marts (tablo)
  stg_rayli      ─┐                          dim_tarih        takvim + tatil + Ramazan + pandemi dönemi + günlük hava
  stg_rayli_yas  ─┤                          dim_istasyon     istasyon, hat, sistem türü, ilçe, koordinat
  stg_trafik     ─┼──────────────────▶       dim_bolge        trafik bölgeleri (geohash)
  stg_hava       ─┤                          fct_rayli_gunluk        gün x istasyon
  stg_tatil      ─┘                          fct_rayli_yas_gunluk    gün x istasyon x yaş grubu
                                             fct_trafik_saatlik      şehir geneli, saat başına
                                             fct_trafik_gunluk_bolge gün x bölge, zirve saat hızı
                                             mart_sehir_gunluk       analizlerin ana tablosu: her gün tek satır
```

### Modellemede bulunan ve düzeltilen veri kalitesi sorunları

| Sorun | Nasıl fark edildi | Çözüm |
|---|---|---|
| **Mart-Kasım 2022'de yolculuklar iki kez sayılmış** | 2022'nin toplamı 2023'ten %50 fazla çıktı; tekil yolcu / yolculuk oranı ~0,94'ten ~0,46'ya düşüyor | Oranı 0,7'nin altındaki günler (28.03-07.11.2022, 225 gün) işaretlenir; yolculuk, tekil yolcu sayısından normal oranla tahmin edilir. Ham değer ayrı kolonda saklanır |
| **Koordinatlar Excel tarafından bozulmuş** (2023, 2025) | `289.343.888.888.889` ve `410.485` gibi değerler | `duzelt_koordinat` makrosu basamakları yeniden hizalar; testle tüm istasyonların İstanbul sınırında olduğu doğrulanır |
| **Ayrıntı seviyesi yıla göre değişiyor** | 2021 ve 2024 turnike bazında, diğer yıllar istasyon bazında | Olgu tablosu gün x istasyon düzeyine toplanır |
| **Hat ve istasyon adları tutarsız** | `M8 DUDULLU - BOSTANCI` / `M4-KADIKOY-TAVSANTEPE` | Hat kodu düzenli ifadeyle çıkarılır, istasyon için en güncel ad kullanılır |
| **T3 tramvayında istasyon bilgisi yok** | İstasyon kodu boş | Hat düzeyinde tek kayıt (`T3-HAT`), toplamlar kaybolmaz |
| **Yaş grubunda yazım hatası** | Hem `Unknown` hem `Unkown` | `Bilinmiyor` olarak birleştirilir |
| **Gerçek dışı trafik hızları** | En yüksek ortalama hız 243 km/sa | 1-200 km/sa dışındaki ölçümler özetlere alınmaz |
| **Trafikteki "araç sayısı" bir örneklem ve Şubat 2024'te genişlemiş** | Araç sayısı bir ayda %60 arttı; ölçülen bölge sayısı sabitken bölge başına araç ~70'ten ~120'ye çıktı | Yıllar arası karşılaştırmada hız kullanılır; araç sayısı yalnızca aynı ay içinde karşılaştırılır |
| **2022-2023 dosyalarında M8, M9, M11 ve F4 hatları yok** | M8 2023'te açıldığı halde veride 2024'te başlıyor | Büyüme analizleri yalnızca iki yılda da verisi olan hatlarla yapılır; aksi halde metro büyümesi %4 yerine %13 görünüyordu |
| **"TCDD" adı altında üç ayrı hat birleştirilmiş** | Haritada havalimanı istasyonları "Marmaray" olarak göründü | Hat adına göre B1 Marmaray, M11 Havalimanı metrosu ve Sirkeci-Kazlıçeşme olarak ayrıldı; Marmaray büyümesi %13 değil %6 çıktı |
| **Trafik verisinde 1.913 eksik saat** (%4) | Saat serisini tamamlayan test (uyarı) | Raporlanır; en çok Ocak ve Aralık 2024'te |

## Çalıştırma

```bash
python -m venv .venv
.venv\Scripts\pip install -r requirements.txt
.venv\Scripts\python scripts/ingest.py --list     # dosyaları listele
.venv\Scripts\python scripts/ingest.py --all      # hepsini indir (kaldığı yerden devam eder)
.venv\Scripts\python scripts/enrich.py            # hava durumu ve tatiller

copy .env.example .env                            # IUN_DATA_DIR'i kendi klasörüne göre düzenle
.venv\Scripts\dotenv run -- .venv\Scripts\dbt build   # modelleri kur ve testleri çalıştır
.venv\Scripts\python scripts/run_analyses.py     # analiz sorgularını çalıştır
.venv\Scripts\python scripts/build_dashboard.py   # dashboard verisini üret (site/data/dashboard.json)
```

## Geliştiren

Eylül Arı · [github.com/Arimayaaa](https://github.com/Arimayaaa)
