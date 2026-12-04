{#
  Hat adından hat kodunu çıkarır. Hat adları yıldan yıla farklı yazılmış:
    'M8 DUDULLU - BOSTANCI', 'M4-KADIKOY-TAVSANTEPE', 'TF2-TELEFERIK EYUP PIYERLOTI'
  Kod genelde başta: harfler + rakamlar (M8, M4, TF2, F1, T1 ...)

  İstisna: kaynak, TCDD'nin işlettiği üç ayrı hattı "TCDD ..." adıyla veriyor:
    'TCDD TASIMACILIK A.S.'                      -> B1  Marmaray (Halkalı-Gebze)
    'TCDD - GAYRETTEPE-ISTANBUL YENI HAVALIMANI' -> M11 Havalimanı metrosu
    'TCDD - HALKALI-BASAKSEHIR'                  -> M11 (Halkalı uzatması)
    'TCDD SIRKECI-KAZLICESME'                    -> SKZ Sirkeci-Kazlıçeşme banliyö hattı
#}
{% macro hat_kodu(kolon) %}
    case
        when upper(trim({{ kolon }})) like 'TCDD%HAVALIMANI%'
          or upper(trim({{ kolon }})) like 'TCDD%HALKALI-BASAKSEHIR%' then 'M11'
        when upper(trim({{ kolon }})) like 'TCDD%SIRKECI%'              then 'SKZ'
        when upper(trim({{ kolon }})) like 'TCDD%'                      then 'B1'
        else nullif(regexp_extract(upper(trim({{ kolon }})), '^([A-Z]+[0-9]*)', 1), '')
    end
{% endmacro %}
