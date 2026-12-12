require "prelude"

{% if env("CRYSTAL_META_ENABLED") == "true" %}
  require "../meta"
{% end %}
