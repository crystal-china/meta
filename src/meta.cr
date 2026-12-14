{% if flag?(:release) %}
  {% raise "meta cannot be used with --release. Remove or conditionally skip require \"meta\" before building." %}
{% end %}

# Prefer the consumer's dependency. A locally linked checkout can instead use
# the dependency installed by `shards install` in its own lib directory.
{% begin %}
  {% available = false %}
  {% for path in Crystal::PATH.split(host_flag?(:win32) ? ";" : ":") %}
    {% unless path.empty? %}
      # These are the three layouts supported by a bare Crystal require.
      {% for entry in ["awesome_print.cr", "awesome_print/awesome_print.cr", "awesome_print/src/awesome_print.cr"] %}
        {% if file_exists?("#{path.id}/#{entry.id}") %}
          {% available = true %}
        {% end %}
      {% end %}
    {% end %}
  {% end %}

  {% if available %}
    require "awesome_print"
  {% elsif file_exists?("#{__DIR__}/../lib/awesome_print/src/awesome_print.cr") %}
    require "../lib/awesome_print/src/awesome_print"
  {% else %}
    {% raise "meta requires awesome_print. Run `shards install` in your application or in the linked meta checkout." %}
  {% end %}
{% end %}

require "./meta/value_objects"
require "./meta/method_query"
require "./meta/method_with_source"
require "./meta/signature_parts"
require "./meta/method_display"
require "./meta/awesome_print"
require "./meta/reflection"
require "./meta/version"
