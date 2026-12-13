# frozen_string_literal: true

# Run separately from the portable fixtures. Every compile goes through the
# SDK bootstrap except for the isolated version macro and the missing-input test.
require "minitest/autorun"
require "open3"
require "tempfile"
require "yaml"
require "rubygems/requirement"
require_relative "../../scripts/toolchain_profile"

class RuntimeOverlayTest < Minitest::Test
  WORK = File.expand_path(ARGV.shift || abort("Supply the overlay scratch directory"))
  COMPILER = File.join(WORK, "bin/crystal-alpha")
  STDLIB_SHA256 = "056aa4bb4c7909037066917b9366146d6527c7b809c06e319f34aa3fbd8e372a"
  BUILD = %w[build --no-codegen --no-color --error-on-warnings -Dfiber_allocation_tally].freeze
  WASM = %w[--target wasm32-wasi -Dwithout_mt].freeze

  def profile(number)
    # The -11 compiler predefines Float32x4, which requires -11's Object#hash
    # implementations. Use the pinned -10 backend with pre-SIMD libraries.
    compiler = number == 11 ? COMPILER : File.join(WORK, "bootstrap/libexec/agent-crystal-bin")
    library = File.join(WORK, number == 11 ? "stdlib" : "#{number}/src")
    # The release's complete tree hash also matches the tap's sdk_source_lock.
    hash = number == 11 ? STDLIB_SHA256 : MemoryBudget::ToolchainProfile.stdlib_sha256(library)
    path = File.join(WORK, "profile-#{number}.json")
    File.write(path, JSON.generate(
      schema_version: 1, profile: "overlay-incremental-#{number}", counter_protocol: 1,
      compiler_sha256: Digest::SHA256.file(compiler).hexdigest, stdlib_sha256: hash,
      ruby_sha256: Digest::SHA256.file(RbConfig.ruby).hexdigest
    ))
    {"MEMORY_BUDGET_TOOLCHAIN_LOCK" => path,
     "MEMORY_BUDGET_TOOLCHAIN_PROFILE_SHA256" => Digest::SHA256.file(path).hexdigest,
     "MEMORY_BUDGET_COMPILER" => compiler, "MEMORY_BUDGET_STDLIB" => library,
     "CRYSTAL_CACHE_DIR" => File.join(WORK, "cache-#{number}"), "NO_COLOR" => "1"}
  end

  def budget(number, *arguments)
    puts "compiler -#{number == 11 ? 11 : 10}, stdlib -#{number}: scripts/budget.rb #{arguments.join(' ')}"
    Open3.capture3(profile(number), RbConfig.ruby, "scripts/budget.rb", *arguments)
  end

  def accepted(stdout, stderr, status)
    assert status.success?, stdout + stderr
    assert_empty stderr
    stdout
  end

  def refused(message, stdout, stderr, status)
    assert_equal 1, status.exitstatus, stdout + stderr
    assert_equal [message], stderr.lines.map(&:chomp).grep(/\AError:/), stdout + stderr
  end

  def with_all_specs
    Tempfile.create(["overlay-specs", ".cr"], Dir.pwd) do |entry|
      specs = Dir["spec/**/*_spec.cr"].sort
      refute_empty specs
      specs.each { |file| entry.puts %(require "./#{file}") }
      entry.flush
      yield entry.path
    end
  end

  def test_native_library_floor_and_release
    with_all_specs do |entry|
      [1, 9, 10, 11].each { |number| accepted(*budget(number, *BUILD, entry)) }
    end
  end

  def test_incremental_11_executes_the_instrumented_suite
    output = accepted(*budget(11, "spec", "-Dfiber_allocation_tally", "--error-on-warnings", "--no-color"))
    puts output
    assert_includes output.lines.map(&:chomp), "39 examples, 0 failures, 0 errors, 0 pending"
  end

  def test_wasm32_finalizers
    # The specs instantiate GC finalizers. On wasm32 the overlay needs
    # Asyncify.run_finalizer, which first appeared in incremental-9.
    with_all_specs do |entry|
      [9, 10, 11].each { |number| accepted(*budget(number, *BUILD, *WASM, entry)) }
      refused("Error: undefined method 'run_finalizer' for Crystal::Asyncify:Module",
              *budget(8, *BUILD, *WASM, entry))
    end
  end

  def test_compiler_floor
    # Crystal::VERSION is baked into the compiler. Compile the real guard
    # against each input without adding an override to the shipped overlay.
    guard = File.read("runtime_overlay/gc/boehm.cr").partition("{% end %}").take(2).join
    Tempfile.create(["version-guard", ".cr"], WORK) do |input|
      ["1.22.3", "1.22.2", ""].each do |version|
        File.write(input.path, guard.gsub("Crystal::VERSION", version.inspect))
        result = Open3.capture3(profile(11), COMPILER, *BUILD, "--prelude=empty", input.path)
        if version == "1.22.3"
          accepted(*result)
        elsif version.empty?
          refused('Error: Not a semantic version: ""', *result)
        else
          refused("Error: memory_budget runtime_overlay requires Crystal 1.22.3 or newer; " \
                  "this compiler is 1.22.2. Use memory_budget 58c20acfed71e27cbcf207014f29d7c7b53dab18 with Crystal 1.21.", *result)
        end
      end
    end
  end

  def test_shard_compiler_requirement
    requirement = Gem::Requirement.new(*YAML.load_file("shard.yml").fetch("crystal").split(","))
    refute requirement.satisfied_by?(Gem::Version.new("1.22.2"))
    assert requirement.satisfied_by?(Gem::Version.new("1.22.3"))
    # There is no last 1.x patch. Verify the exclusive major bound itself.
    assert_includes requirement.requirements, ["<", Gem::Version.new("2.0.0")]
    refute requirement.satisfied_by?(Gem::Version.new("2.0.0"))
  end

  def test_runner_requires_the_selected_library
    env = profile(11)
    env["MEMORY_BUDGET_COMPILER_ENTRYPOINT"] = COMPILER
    env["MEMORY_BUDGET_COMPILER_SHA256"] = Digest::SHA256.file(COMPILER).hexdigest
    env["MEMORY_BUDGET_STDLIB_SHA256"] = STDLIB_SHA256
    env["MEMORY_BUDGET_STDLIB"] = nil
    stdout, stderr, status = Open3.capture3(env, RbConfig.ruby, "scripts/run_specs.rb", *BUILD)
    assert_equal 1, status.exitstatus, stdout + stderr
    assert_equal 'key not found: "MEMORY_BUDGET_STDLIB" (KeyError)', stderr.lines.first.split(": ", 2).last.chomp
  end

  def test_missing_standard_library
    env = profile(11)
    env["MEMORY_BUDGET_STDLIB"] = File.join(WORK, "absent")
    stdout, stderr, status = Open3.capture3(env, RbConfig.ruby, "scripts/budget.rb", *BUILD)
    assert_equal 1, status.exitstatus, stdout + stderr
    assert_equal "Cannot locate approved Crystal standard library; supply its installed path with MEMORY_BUDGET_STDLIB\n", stderr
  end
end
