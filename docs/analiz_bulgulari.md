# Analiz Bulguları

Tüm sayılar `sql/` klasöründeki sorgulardan gelir ve `python scripts/run_analyses.py` ile yeniden üretilebilir.
Veri: İBB raylı sistem (2021-2025), İBB saatlik trafik yoğunluğu (2020-01 – 2025-01), Open-Meteo hava durumu.

## Özet: 6 bulgu

1. **Çok yağışlı günlerde zirve saat trafiği %3,7 yavaşlıyor, karlı günlerde metro kullanımı %14 düşüyor.**
   İnsanlar yağmurda metroya kaymıyor: evde kalıyor ya da yolculuğu erteliyor.
2. **Pandemi:** Nisan 2020'de trafik %26 azaldı, zirve saat hızı 46'dan 60 km/sa'ye çıktı.
   Raylı sistem Mayıs 2021 tam kapanmasında 2024 seviyesinin %29'una kadar düştü ve ancak Ekim 2022'de %90'a ulaştı.
3. **İftar saatinde (20:00) trafikteki araç sayısı %23 azalıyor**, şehir neredeyse gece trafiği hızında akıyor.
4. **Dini bayramlarda trafik %38 azalıyor, hız %14 artıyor.** 2024'teki 9 günlük Kurban Bayramı tatilinde
   raylı sistem kullanımı günde 3,4 milyondan ~2,0 milyona düştü.
5. **Aynı hatlar karşılaştırıldığında 2023'ten 2025'e Marmaray %6, metro %4 büyüdü; tramvay %4 küçüldü.**
   En hızlı büyüyen hat, Bakırköy uzatmasıyla M3 (%104). Kaynakta 2022-2023 için M8, M9, M11 ve F4 hatlarının
   olmadığı, ayrıca "TCDD" adı altında üç farklı hattın birleştirildiği fark edildi; karşılaştırma ortak hatlarla yapıldı.
6. **Haftanın en sıkışık saati Çarşamba 18:00** (ortalama 43 km/sa). En yavaş bölgeler Bağcılar çevresinde
   (zirve saatte 15-16 km/sa).

---

## 1. Hava durumu etkisi (`sql/01_hava_etkisi.sql`)

**Yöntem:** Mevsim ve yıllık trend sonuca karışmasın diye her iş günü, **aynı ayın kuru iş günleri**
ortalamasıyla karşılaştırıldı. Böylece "kışın zaten trafik farklı" etkisi ayrıştırıldı.

| Hava tipi | İş günü | Raylı sistem | Trafikteki araç | Zirve saat hızı |
|---|---:|---:|---:|---:|
| Kuru | 1.085 | — | — | — |
| Yağışlı (1-10 mm) | 307 | %-2,0 | %+0,4 | %-1,2 |
| Çok yağışlı (10+ mm) | 89 | %-4,1 | %+1,4 | %-3,7 |
| Karlı | 26 | **%-13,7** | %-7,5 | %+1,5 |

**Doz-etki ilişkisi:** Yağış arttıkça zirve saat hızı düzenli olarak düşüyor:

| Günlük yağış | Ay ortalamasına göre hız |
|---|---:|
| 0-1 mm | %+0,4 |
| 1-5 mm | %-0,4 |
| 5-10 mm | %-1,1 |
| 10-20 mm | %-2,7 |
| 20+ mm | **%-4,0** |

**Yorum:**
- **Yağmur:** Raylı sistem kullanımı artmıyor, azalıyor. "Yağmurda herkes metroya biner" beklentisi veride görünmüyor.
  Yağmurda trafikteki araç sayısı biraz artarken hız düşüyor. Bunun olası açıklaması, toplu taşıma ve yürüme yerine
  araca geçilmesi.
- **Kar:** Hem metro hem trafik azalıyor, bu yüzden trafik hızı bir miktar artıyor. Kar, şehirde hareketliliği toptan azaltıyor.
- **Not:** En karlı iş günü olan 6 Şubat 2023, aynı zamanda Kahramanmaraş depremlerinin olduğu gün.
  O günün düşüşünde iki etki iç içe.

## 2. Pandemi ve toparlanma (`sql/02_pandemi.sql`)

**Trafik:**

| Dönem | Trafikteki araç (Ocak-Şubat 2020 = 100) | Zirve saat hızı |
|---|---:|---:|
| Ocak-Şubat 2020 | 100 | 45,6 km/sa |
| Nisan 2020 (ilk dalga) | **74** | **59,8 km/sa** |
| Haziran-Eylül 2020 | 98-102 | 49-51 km/sa |
| Mayıs 2021 (tam kapanma) | 87 | 52,1 km/sa |
| Eylül 2021 – Aralık 2023 | ~73-110 (dalgalı) | ~45-50 km/sa |

- Trafik ilk şoktan sonra **2-3 ayda** eski seviyesine döndü.
- Zirve saat hızı Eylül 2021'de pandemi öncesi seviyesine indi.

**Raylı sistem** (2024'ün aynı ayına göre):

| Dönem | Endeks |
|---|---:|
| Ocak 2021 | %41 |
| Mayıs 2021 (tam kapanma) | **%29** |
| Aralık 2021 | %70 |
| Haziran 2022 | %89 |
| Ekim-Aralık 2022 | %89-90 |

**Yorum:** Trafik birkaç ayda toparlanırken raylı sistemin toparlanması **yaklaşık 1,5 yıl** sürdü. Pandemi,
toplu taşımayı özel araca göre çok daha uzun süre etkiledi.

> ⚠️ Trafik verisindeki "araç sayısı" yoldaki tüm araçlar değil, örneklenen araçlardır. Şubat 2024'te bölge başına
> araç sayısı ~70'ten ~120'ye sıçrıyor; ölçülen bölge sayısı ise sabit. Bu, örneklemin genişlediğini gösteriyor.
> Bu yüzden yıllar arası karşılaştırmalarda **hız** kullanıldı; araç sayısı yalnızca aynı ay içindeki
> karşılaştırmalarda kullanıldı.

## 3. Bayramlar ve Ramazan (`sql/03_bayram_ramazan.sql`)

**Gün tipine göre** (2023-2024 ortalaması):

| Gün tipi | Raylı sistem (milyon/gün) | Trafik ortalama hızı |
|---|---:|---:|
| İş günü | 3,20 | 53,9 km/sa |
| Hafta sonu | 2,37 | 58,3 km/sa |
| Diğer resmi tatiller | 2,81 | 59,3 km/sa |
| Dini bayram | 2,55 | **61,7 km/sa** |

- Dini bayramlarda trafikteki araç sayısı iş gününe göre **%38 az**. Bu düşüş hafta sonlarından bile fazla.
- **Kurban Bayramı 2024:** Tatil 9 güne uzatıldı (15-23 Haziran). Bu süre boyunca raylı sistem günde 1,7-2,4 milyonda kaldı;
  tatil öncesi hafta içi bu sayı 3,3-3,5 milyondu. Tatil dönüşü pazartesi 2,95, salı 3,04 milyon oldu, yani şehir hemen
  normal seviyesine dönmedi.

**Ramazan ve iftar etkisi.** Mevsim etkisini ayırmak için Ramazan'daki iş günleri, Ramazan'dan önceki 30 gün
ve bayramdan sonraki 30 günle karşılaştırıldı (2021-2024):

| Saat | Ramazan hızı | Çevre günler | Araç sayısı farkı |
|---|---:|---:|---:|
| 07:00 | 54,1 | 49,9 | %-1 |
| 08:00 | 49,9 | 45,2 | %0 |
| 18:00 | 44,3 | 44,0 | %-10 |
| 19:00 | 52,2 | 47,9 | %-13 |
| **20:00** | **61,7** | **55,1** | **%-23** |
| 21:00 | 60,9 | 59,1 | %-8 |

**Yorum:**
- **İftar:** İftar vakti trafiği belirgin şekilde boşaltıyor. Herkes 18:00-19:00 arasında eve yetişmeye çalışıyor,
  20:00'de ise yollar boşalıyor.
- **Sabah:** Sabah zirvesinde araç sayısı aynı kalırken hız 4-5 km/sa yüksek. Bunun olası açıklaması, Ramazan'da
  işe gidiş saatlerinin daha geniş bir zamana yayılması.

## 4. Büyüyen ve küçülen hatlar (`sql/04_istasyon_buyume.sql`)

2023 ile 2025 karşılaştırıldı. 2022 bilinçli olarak alınmadı, çünkü 2022'de çift sayım sorunu var.

> ⚠️ **Kapsam sorunları:**
> - M8 (2023'te açıldı), M9 (2021'de açıldı), M11 (2023'te açıldı) ve F4 hatları **2022-2023 kaynak dosyalarında
>   hiç yok**, 2024'ten itibaren var.
> - Kaynak, TCDD'nin işlettiği üç ayrı hattı tek bir "TCDD" adıyla veriyor: Marmaray (B1), M11 Havalimanı metrosu ve
>   Sirkeci-Kazlıçeşme hattı. Hat adlarına göre ayrıldı.
>
> Bu düzeltmeler yapılmadan bakılırsa metro ve Marmaray "%13 büyümüş" görünüyor; oysa bu büyümenin çoğu yalnızca
> yeni hatların veriye girmesinden geliyor. Bu yüzden aşağıdaki tablo, **iki yılda da verisi olan hatlarla** hazırlandı.

| Sistem (ortak hatlar) | 2023 (milyon) | 2025 (milyon) | Değişim |
|---|---:|---:|---:|
| Metro | 593,4 | 619,0 | %+4,3 |
| Marmaray / Banliyö | 209,6 | 221,5 | %+5,7 |
| Tramvay | 214,7 | 206,6 | %-3,8 |

**Öne çıkan hatlar:**
- **Büyüyenler:**
  - **M3** +%104: 2024'te Bakırköy'e uzatıldı.
  - **T5** +%71.
  - **M5** +%21: Sultanbeyli yönüne uzatıldı.
- **2025 hacmi:** **M8** Dudullu-Bostancı ve **M9** Ataköy-İkitelli 2025'te yılda ~26'şar milyon, **M11** Havalimanı
  metrosu ~12 milyon yolculuk taşıyor. 2023 verileri olmadığı için büyümeleri hesaplanamıyor.
- **Küçülenler:** **M1** %-13 ve **T1** %-9. Yeni hatlar yolcuyu dağıtıyor olabilir; bu bir varsayım, veriyle kanıtlanmadı.

**En yoğun istasyonlar** (2025, günlük ortalama yolculuk):

| İstasyon | Hat | Yolculuk/gün |
|---|---|---:|
| Yenikapı | Marmaray | 51.813 |
| Şişli | M2 | 50.200 |
| Yenikapı | M1 | 49.613 |
| Mecidiyeköy | M7 | 39.879 |

**Bir istasyonun kaderi:** Çekmeköy (M5) %43 küçüldü. Muhtemel neden, hat uzayınca Çekmeköy'ün son durak olmaktan
çıkması ve yolcunun yeni istasyonlara dağılması. Benzer şekilde Ataköy (Marmaray) %139 büyüdü; M9 aktarması
bu artışta etkili olabilir.

## 5. Yaş grupları (`sql/05_yas_gruplari.sql`)

Yaş bilgisi yalnızca kişiselleştirilmiş İstanbulkart'larda var. "Bilinmiyor" grubu hesaba katılmadı.

| Yaş | İş günü payı | Hafta sonu payı |
|---|---:|---:|
| 0-19 | %10,7 | %10,4 |
| 20-30 | %31,2 | %31,0 |
| 30-60 | %42,1 | %40,9 |
| 60+ | %16,1 | %17,7 |

- **Okul etkisi:** 0-19 yaş grubunun payı Temmuz'da %8,3 iken Aralık'ta %13,5. Okulların açılmasıyla genç yolcular
  belirgin şekilde artıyor.
- **Sisteme göre yaş farkı:** Füniküler, teleferik ve tarihi Tünel'de 60 yaş üstünün payı **%43-46**, metroda ise %14.
  60+ payının en yüksek olduğu istasyonlar Kabataş, Taksim (F1), Sultanahmet ve Piyer Loti. Bunlar şehir merkezindeki
  tarihi ve turistik noktalar.

## 6. Trafiğin en sıkışık olduğu saatler ve yerler (`sql/06_trafik_saatleri.sql`)

- **En yavaş saatler:** Haftanın en yavaş 5 saatinin beşi de **hafta içi 18:00**. En yavaşı Çarşamba 18:00 (43,4 km/sa).
  Akşam zirvesi her gün sabah zirvesinden daha yoğun.
- **En yavaş bölgeler:** Zirve saatte en yavaş 10 bölgenin 7'si Bağcılar çevresinde (İlkyuva, Yıldıztepe, Bağcılar Meydan).
  Bu bölgelerde ortalama hız 15-16 km/sa. Diğerleri Bakırköy (Ataköy), Bayrampaşa ve Gaziosmanpaşa'da.
  İlçe bilgisi, bölgeye en yakın raylı sistem istasyonundan yaklaşık olarak atandı.
- **Yıllık trend:** İş günü zirve saat hızı 2021'de 46,8 km/sa, 2024'te 48,8 km/sa. Trafik kötüleşmiyor, hafifçe iyileşiyor.
  Yeni raylı sistem hatlarının açılması bununla aynı döneme denk geliyor; ancak aradaki nedensellik bu veriyle kanıtlanamaz.

---

## Kısıtlar

- **Raylı sistem 2022:** 28.03 – 07.11.2022 arasında yolculuk sayıları kaynakta iki kez sayılmış. Şehir toplamında
  tekil yolcu sayısından tahmin edilerek düzeltildi; istasyon düzeyindeki analizlerde 2022 kullanılmadı.
- **Raylı sistem kapsamı:** 2022-2023 kaynak dosyalarında M8, M9, M11 ve F4 hatları yok. Bu yüzden 2022-2023 şehir toplamları
  biraz düşük görünüyor; hat karşılaştırmaları ortak hatlarla yapıldı.
- **Trafik araç sayısı örneklemdir:** Örneklem Şubat 2024'te genişledi. Yıllar arası karşılaştırmada hız kullanıldı.
- **Trafik verisinde 1.913 saat (%4) eksik.** Etkilenen günler günlük ortalamalara katılmadı.
- **Hava durumu tek noktadan:** İstanbul merkezi (Fatih) için alındı. Şehrin farklı yerlerinde yağış farklı olabilir.
- **Ramazan tarihleri yaklaşık:** Ramazan Bayramı'ndan önceki 30 gün olarak alındı; ay 29 gün sürdüğünde 1 gün sapabilir.
