{#
  Bozuk koordinatları düzeltir. 2023 ve 2025 dosyalarında Excel koordinatları bozmuş:
    28.9343888888889  ->  289.343.888.888.889   (binlik ayırıcı eklenmiş)
    41.0485           ->  410.485                (üstüne sondaki sıfırlar silinmiş)
  İstanbul'da enlem (40-41) ve boylam (27-29) her zaman iki basamaklı tam sayı
  kısmına sahiptir. Değer sayıya çevrilemiyorsa veya 100'den büyükse:
  noktaları sil, ilk iki basamaktan sonra nokta koy.
#}
{% macro duzelt_koordinat(kolon) %}
    case
        when {{ kolon }} is null or trim({{ kolon }}) = '' then null
        when try_cast({{ kolon }} as double) < 100 then try_cast({{ kolon }} as double)
        else try_cast(
            substr(replace({{ kolon }}, '.', ''), 1, 2) || '.' || substr(replace({{ kolon }}, '.', ''), 3)
            as double)
    end
{% endmacro %}
