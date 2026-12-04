{#
  Hat adından hat kodunu çıkarır. Hat adları yıldan yıla farklı yazılmış:
    'M8 DUDULLU - BOSTANCI', 'M4-KADIKOY-TAVSANTEPE', 'TF2-TELEFERIK EYUP PIYERLOTI'
  Kod her zaman başta: harfler + rakamlar (M8, M4, TF2, F1, T1 ...)
#}
{% macro hat_kodu(kolon) %}
    nullif(regexp_extract(upper(trim({{ kolon }})), '^([A-Z]+[0-9]*)', 1), '')
{% endmacro %}
