{%
  set js_commons = [
    'src/utils.js'
  ]
%}
{% if theme.motion.enable %}
  {% set js_commons = ['src/utils.js', 'src/motion.js'] %}
{% endif %}

{% for common in js_commons %}
  <script defer type="text/javascript" src="{{ url_for(theme.js) }}/{{ common }}?v={{ version }}"></script>
{% endfor %}
