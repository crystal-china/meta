require "prelude"

# The compiler builds macro `run` programs in release mode using the
# same prelude as the main program. Skip loading meta in release mode
# to avoid triggering the release-mode guard in meta.cr.
{% if !flag?(:release) && ["true", "1"].includes?(env("CRYSTAL_META_ENABLED")) %}
  require "../meta"
{% end %}
