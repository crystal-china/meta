require "spec"
require "file_utils"

describe "Meta loading boundaries" do
  it "leaves Object, Class, and the Meta namespace untouched when the preloader is disabled" do
    success, output = meta_spec_compile_loading(meta_spec_disabled_source)

    success.should be_true, output
  end

  it "treats false, empty, and unrecognized environment values as disabled" do
    ["false", "", "0", "TRUE"].each do |value|
      success, output = meta_spec_compile_loading(meta_spec_disabled_source, enabled: value)

      success.should be_true, output
    end
  end

  it "loads meta for ordinary Crystal development when explicitly enabled" do
    ["true", "1"].each do |value|
      success, output = meta_spec_compile_loading(meta_spec_enabled_source, enabled: value)

      success.should be_true, output
    end
  end

  it "allows release compilation when the preloader does not load meta" do
    [nil, "false"].each do |value|
      success, output = meta_spec_compile_loading(meta_spec_disabled_source, enabled: value, release: true)

      success.should be_true, output
    end
  end

  it "skips enabled preloading in release mode regardless of the Lucky environment" do
    ["development", "production"].each do |lucky_env|
      ["true", "1"].each do |value|
        success, output = meta_spec_compile_loading(meta_spec_disabled_source, enabled: value, release: true, lucky_env: lucky_env)

        success.should be_true, output
      end
    end
  end

  it "skips enabled preloading in release mode even when debug symbols are enabled" do
    success, output = meta_spec_compile_loading(meta_spec_disabled_source, enabled: "true", release: true, debug: true)

    success.should be_true, output
  end

  it "rejects an explicit require in release mode even when the preloader is disabled" do
    success, output = meta_spec_compile_loading("require \"meta\"", enabled: "false", release: true, preloader: false)

    success.should be_false
    output.should contain("meta cannot be used with --release")
  end

  it "still rejects an explicit require after release preloading skips meta" do
    success, output = meta_spec_compile_loading("require \"meta\"", enabled: "true", release: true)

    success.should be_false
    output.should contain("meta cannot be used with --release")
  end

  it "keeps explicit development requires independent of the preloader toggle" do
    success, output = meta_spec_compile_loading("require \"meta\"\n" + meta_spec_enabled_source, preloader: false)

    success.should be_true, output
  end

  it "loads the checkout's dependency with only meta symlinked on the search path" do
    [false, true].each do |preloader|
      source = preloader ? meta_spec_enabled_source : "require \"meta\"\n" + meta_spec_enabled_source
      success, output = meta_spec_compile_loading(source, enabled: "true", preloader: preloader, dependency_layout: :checkout, shared_link: true)

      success.should be_true, output
    end
  end

  it "prefers the consumer's dependency over the checkout's copy in every require layout" do
    [:shard, :flat, :nested].each do |layout|
      source = "require \"meta\"\nrequire \"awesome_print\"\n" + meta_spec_enabled_source
      success, output = meta_spec_compile_loading(source, preloader: false, dependency_layout: :both, shared_link: true, require_layout: layout)

      success.should be_true, output
    end
  end

  it "uses the compiler's default search paths when CRYSTAL_PATH is unset" do
    source = "require \"./lib/meta/src/meta\"\n" + meta_spec_enabled_source
    success, output = meta_spec_compile_loading(source, preloader: false, default_search_path: true)

    success.should be_true, output
  end

  it "reports errors in the consumer's dependency instead of falling back to a different copy" do
    success, output = meta_spec_compile_loading("require \"meta\"", preloader: false, dependency_layout: :broken_consumer, shared_link: true)

    success.should be_false
    output.should contain("consumer awesome_print is broken")
  end

  it "explains how to install awesome_print when neither location has it" do
    success, output = meta_spec_compile_loading("require \"meta\"", preloader: false, dependency_layout: :missing, shared_link: true)

    success.should be_false
    output.should contain("meta requires awesome_print")
    output.should contain("shards install")
  end

  it "does not require awesome_print when preloading is disabled or skipped in release mode" do
    [{nil, false}, {"true", true}].each do |enabled, release|
      success, output = meta_spec_compile_loading(meta_spec_disabled_source, enabled: enabled, release: release, dependency_layout: :missing, shared_link: true)

      success.should be_true, output
    end
  end

  it "loads a local checkout through a relative entry file require outside the search path" do
    source = <<-CRYSTAL
      require "./checkout/src/meta"
      #{meta_spec_enabled_source}
      ap! Crystal::Meta::Type.new(String), raw: true
      CRYSTAL
    success, output = meta_spec_compile_loading(source, preloader: false, shared_link: true, default_search_path: true)

    success.should be_true, output
  end

  it "rejects relative entry file requires in release mode" do
    success, output = meta_spec_compile_loading("require \"./checkout/src/meta\"", release: true, preloader: false, shared_link: true, default_search_path: true)

    success.should be_false
    output.should contain("meta cannot be used with --release")
  end

  it "honors the same toggle and release skip with compiler-wide preload options" do
    success, output = meta_spec_compile_loading(meta_spec_enabled_source, enabled: "true", prelude_via_env: true)
    success.should be_true, output

    success, output = meta_spec_compile_loading(meta_spec_disabled_source, enabled: "true", release: true, prelude_via_env: true)
    success.should be_true, output

    success, output = meta_spec_compile_loading(meta_spec_disabled_source, release: true, prelude_via_env: true)
    success.should be_true, output
  end

  it "keeps meta enabled in development while skipping it in macro run programs" do
    generator = <<-CRYSTAL
      {% unless flag?(:release) %}
        {% raise "macro run was expected to use release mode" %}
      {% end %}
      #{meta_spec_disabled_source}
      puts "META_MACRO_RUN_VALUE = 7"
      CRYSTAL
    source = <<-CRYSTAL
      {{ run("./generator.cr") }}
      {% unless META_MACRO_RUN_VALUE == 7 %}
        {% raise "macro run output was not included" %}
      {% end %}
      #{meta_spec_enabled_source}
      CRYSTAL

    success, output = meta_spec_compile_loading(source, enabled: "true", prelude_via_env: true, macro_program: generator)

    success.should be_true, output
  end
end

private def meta_spec_disabled_source
  <<-CRYSTAL
  {% if Object.has_method?(:methods) || String.class.has_method?(:constants) || Crystal.has_constant?("Meta") || @top_level.has_constant?("AwesomePrint") %}
    {% raise "meta leaked into a disabled compilation" %}
  {% end %}
  CRYSTAL
end

private def meta_spec_enabled_source
  <<-CRYSTAL
  {% unless Object.has_method?(:methods) && String.class.has_method?(:constants) && Crystal.has_constant?("Meta") %}
    {% raise "meta was not loaded" %}
  {% end %}
  {% unless Crystal::Meta.has_constant?("VERSION") %}
    {% raise "meta version was not loaded" %}
  {% end %}
  class MetaLoadingExample
    def example
    end
  end
  ap! MetaLoadingExample.methods
  CRYSTAL
end

private def meta_spec_compile_loading(source : String, *, enabled : String? = nil, release : Bool = false, debug : Bool = false, preloader : Bool = true, prelude_via_env : Bool = false, lucky_env : String? = nil, macro_program : String? = nil, dependency_layout : Symbol = :consumer, shared_link : Bool = false, require_layout : Symbol = :shard, default_search_path : Bool = false)
  directory = File.tempname("meta-loading", nil)
  Dir.mkdir(directory, 0o700)

  begin
    consumer = shared_link ? File.join(directory, "consumer") : directory
    FileUtils.mkdir_p(consumer)
    search_path = shared_link ? File.join(directory, "shared libraries") : "lib"
    shard = shared_link ? File.join(directory, "checkout") : File.join(directory, "lib", "meta")
    FileUtils.mkdir_p(shard)
    FileUtils.cp_r(File.expand_path("../src", __DIR__), File.join(shard, "src"))
    FileUtils.cp(File.expand_path("../shard.yml", __DIR__), File.join(shard, "shard.yml"))
    if shared_link
      Dir.mkdir(search_path)
      File.symlink(shard, File.join(search_path, "meta"))
    end

    normal_path = File.join(consumer, "lib")
    if dependency_layout.in?(:consumer, :both, :broken_consumer)
      destination = case require_layout
                    when :flat   then normal_path
                    when :nested then File.join(normal_path, "awesome_print")
                    else              File.join(normal_path, "awesome_print", "src")
                    end
      FileUtils.mkdir_p(destination)
      FileUtils.cp_r(File.expand_path("../lib/awesome_print/src", __DIR__) + "/.", destination)
      if dependency_layout == :broken_consumer
        File.write(File.join(destination, "awesome_print.cr"), %({% raise "consumer awesome_print is broken" %}))
      end
    end
    if dependency_layout.in?(:checkout, :both, :broken_consumer)
      destination = File.join(shard, "lib", "awesome_print", "src")
      FileUtils.mkdir_p(destination)
      if dependency_layout == :both
        File.write(File.join(destination, "awesome_print.cr"), %({% raise "meta's local awesome_print must not be loaded" %}))
      else
        FileUtils.cp_r(File.expand_path("../lib/awesome_print/src", __DIR__) + "/.", destination)
      end
    end
    compiler = ENV["CRYSTAL_SPEC_COMPILER_BIN"]? || "crystal"
    env = ENV.to_h
    env["CRYSTAL_OPTS"] = ""
    env.delete("CRYSTAL_PATH")
    env.delete("CRYSTAL_META_ENABLED")
    env.delete("LUCKY_ENV")
    env["CRYSTAL_META_ENABLED"] = enabled if enabled
    env["LUCKY_ENV"] = lucky_env if lucky_env
    env["CRYSTAL_CACHE_DIR"] = File.join(directory, "cache")

    paths = IO::Memory.new
    status = Process.run(compiler, ["env", "CRYSTAL_PATH"], env: env, clear_env: true, output: paths)
    raise "Cannot determine compiler search paths" unless status.success?
    unless default_search_path
      env["CRYSTAL_PATH"] = [search_path, normal_path, paths.to_s.strip].join(Process::PATH_DELIMITER)
    end

    path = File.join(directory, "probe.cr")
    File.write(path, source)
    File.write(File.join(directory, "generator.cr"), macro_program) if macro_program
    args = ["build", path, "--no-codegen", "--no-color", "-o", File.join(directory, "probe")]
    if preloader
      if prelude_via_env
        env["CRYSTAL_OPTS"] = "--prelude meta/prelude"
      else
        args.concat(["--prelude", "meta/prelude"])
      end
    end
    args << "--release" if release
    args << "--debug" if debug
    output = IO::Memory.new
    status = Process.run(compiler, args, env: env, clear_env: true, chdir: consumer, output: output, error: output)
    {status.success?, output.to_s}
  ensure
    FileUtils.rm_rf(directory)
  end
end
