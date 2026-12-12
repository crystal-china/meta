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

  it "rejects direct file inclusion in release mode" do
    path = File.expand_path("../src/meta.cr", __DIR__)
    source = "{{ read_file(#{path.inspect}).id }}"
    success, output = meta_spec_compile_loading(source, release: true, preloader: false)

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
  class MetaLoadingExample
    def example
    end
  end
  ap! MetaLoadingExample.methods
  CRYSTAL
end

private def meta_spec_compile_loading(source : String, *, enabled : String? = nil, release : Bool = false, debug : Bool = false, preloader : Bool = true, prelude_via_env : Bool = false, lucky_env : String? = nil, macro_program : String? = nil)
  directory = File.tempname("meta-loading", nil)
  Dir.mkdir(directory, 0o700)

  begin
    # Exercise the same require layout as an installed shard.
    shard = File.join(directory, "lib", "meta")
    FileUtils.mkdir_p(shard)
    FileUtils.cp_r(File.expand_path("../src", __DIR__), File.join(shard, "src"))
    dependency = File.join(directory, "lib", "awesome_print")
    FileUtils.mkdir_p(dependency)
    FileUtils.cp_r(File.expand_path("../lib/awesome_print/src", __DIR__), File.join(dependency, "src"))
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
    env["CRYSTAL_PATH"] = ["lib", paths.to_s.strip].join(Process::PATH_DELIMITER)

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
    status = Process.run(compiler, args, env: env, clear_env: true, chdir: directory, output: output, error: output)
    {status.success?, output.to_s}
  ensure
    FileUtils.rm_rf(directory)
  end
end
