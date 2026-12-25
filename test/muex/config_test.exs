defmodule Muex.ConfigTest do
  use ExUnit.Case, async: true

  alias Muex.Config

  describe "from_args/1" do
    test "returns defaults when no args provided" do
      assert {:ok, config} = Config.from_args([])
      assert config.files == ["lib"]
      assert config.test_paths == ["test"]
      assert config.app == nil
      assert config.language == Muex.Language.Elixir
      assert config.filter == true
      assert config.verbose == false
      assert config.optimize == true
      assert config.optimize_level == "balanced"
      assert config.format == "terminal"
      assert config.fail_at == 80
      assert config.timeout_ms == 10_000
      assert config.max_mutations == 0
      assert config.min_score == 20
      assert config.min_complexity == nil
      assert config.max_per_function == nil
      assert config.tce == true
      assert config.since == nil
      assert config.coverage_guided == false
      assert config.mirror == []
      assert Muex.Mutator.Literal in config.mutators
      assert Muex.Mutator.StatementDeletion in config.mutators
      assert Muex.Mutator.ReturnValue in config.mutators
      # 8 original mutators + 10 ported Elixir-specific mutators
      assert length(config.mutators) == 18
    end

    test "parses --files flag" do
      assert {:ok, config} = Config.from_args(["--files", "lib/my_app"])
      assert config.files == ["lib/my_app"]
    end

    test "parses --path as synonym for --files" do
      assert {:ok, config} = Config.from_args(["--path", "lib/my_app"])
      assert config.files == ["lib/my_app"]
    end

    test "--files takes precedence over --path" do
      assert {:ok, config} = Config.from_args(["--path", "path_val", "--files", "files_val"])
      assert config.files == ["files_val"]
    end

    test "returns error for invalid options" do
      assert {:error, msg} = Config.from_args(["--bogus", "foo"])
      assert msg =~ "Invalid options"
    end

    test "parses --language erlang" do
      assert {:ok, config} = Config.from_args(["--language", "erlang"])
      assert config.language == Muex.Language.Erlang
    end

    test "returns error for unknown language" do
      assert {:error, msg} = Config.from_args(["--language", "python"])
      assert msg =~ "Unknown language"
    end

    test "parses --mutators" do
      assert {:ok, config} = Config.from_args(["--mutators", "arithmetic,boolean"])
      assert config.mutators == [Muex.Mutator.Arithmetic, Muex.Mutator.Boolean]
    end

    test "returns error for unknown mutator" do
      assert {:error, msg} = Config.from_args(["--mutators", "arithmetic,bogus"])
      assert msg =~ "Unknown mutator: bogus"
    end

    test "parses --no-filter" do
      assert {:ok, config} = Config.from_args(["--no-filter"])
      assert config.filter == false
    end

    test "parses --no-optimize" do
      assert {:ok, config} = Config.from_args(["--no-optimize"])
      assert config.optimize == false
    end

    test "parses --optimize explicitly" do
      assert {:ok, config} = Config.from_args(["--optimize"])
      assert config.optimize == true
    end

    test "returns error for invalid optimize level" do
      assert {:error, msg} = Config.from_args(["--optimize-level", "ludicrous"])
      assert msg =~ "Unknown optimization level"
    end

    test "parses numeric options" do
      assert {:ok, config} =
               Config.from_args([
                 "--concurrency",
                 "8",
                 "--timeout",
                 "10000",
                 "--fail-at",
                 "80",
                 "--min-score",
                 "30",
                 "--max-mutations",
                 "500",
                 "--min-complexity",
                 "5",
                 "--max-per-function",
                 "10"
               ])

      assert config.concurrency == 8
      assert config.timeout_ms == 10_000
      assert config.fail_at == 80
      assert config.min_score == 30
      assert config.max_mutations == 500
      assert config.min_complexity == 5
      assert config.max_per_function == 10
    end

    test "parses --format" do
      assert {:ok, config} = Config.from_args(["--format", "json"])
      assert config.format == "json"
    end

    test "output defaults to nil" do
      assert {:ok, config} = Config.from_args([])
      assert config.output == nil
    end

    test "parses --output with --format json" do
      assert {:ok, config} = Config.from_args(["--format", "json", "--output", "tmp/report.json"])
      assert config.output == "tmp/report.json"
    end

    test "parses --output with --format html" do
      assert {:ok, config} = Config.from_args(["--format", "html", "--output", "report.html"])
      assert config.output == "report.html"
    end

    test "rejects an unknown --format before the run" do
      assert {:error, message} = Config.from_args(["--format", "xml"])
      assert message == "Unknown format: xml. Use terminal, json, or html"
    end

    test "reports an unknown --format as such even with --output" do
      assert {:error, message} = Config.from_args(["--format", "xml", "--output", "a.xml"])
      assert message =~ "Unknown format: xml"
    end

    test "rejects --output with the terminal format" do
      assert {:error, message} = Config.from_args(["--output", "report.txt"])
      assert message =~ "--output needs --format json or --format html"
    end

    test "rejects an empty --output" do
      assert {:error, message} = Config.from_args(["--format", "json", "--output", ""])
      assert message =~ "--output needs a file path"
    end

    test "keep_metadata defaults to false" do
      assert {:ok, config} = Config.from_args([])
      refute config.keep_metadata
    end

    test "parses --keep-metadata-mutations" do
      assert {:ok, config} = Config.from_args(["--keep-metadata-mutations"])
      assert config.keep_metadata
    end

    test "parses --no-tce" do
      assert {:ok, config} = Config.from_args(["--no-tce"])
      assert config.tce == false
    end

    test "parses --tce explicitly" do
      assert {:ok, config} = Config.from_args(["--tce"])
      assert config.tce == true
    end

    test "parses --since" do
      assert {:ok, config} = Config.from_args(["--since", "main"])
      assert config.since == "main"
    end

    test "parses --coverage-guided" do
      assert {:ok, config} = Config.from_args(["--coverage-guided"])
      assert config.coverage_guided == true
    end
  end

  describe "--mirror" do
    test "parses comma-separated dirs" do
      assert {:ok, config} = Config.from_args(["--mirror", "connector,assets"])
      assert config.mirror == ["connector", "assets"]
    end

    test "trims whitespace and drops empty entries" do
      assert {:ok, config} = Config.from_args(["--mirror", " connector ,,assets "])
      assert config.mirror == ["connector", "assets"]
    end

    test "rejects dirs muex manages itself" do
      assert {:error, msg} = Config.from_args(["--mirror", "connector,lib"])
      assert msg =~ "lib"
    end

    test "rejects dirs mirrored by default" do
      assert {:error, msg} = Config.from_args(["--mirror", "config"])
      assert msg =~ "config"
    end
  end

  describe "--deadline-minutes" do
    test "defaults to no deadline" do
      assert {:ok, %Config{deadline_minutes: nil}} = Config.from_args([])
    end

    test "parses a fractional number of minutes" do
      assert {:ok, %Config{deadline_minutes: 7.5}} =
               Config.from_args(["--deadline-minutes", "7.5"])
    end

    test "turns a whole number of minutes into a float" do
      assert {:ok, %Config{deadline_minutes: 3.0}} = Config.from_args(["--deadline-minutes", "3"])
    end

    test "accepts an integer from from_opts/1" do
      assert {:ok, %Config{deadline_minutes: 3.0}} = Config.from_opts(deadline_minutes: 3)
    end

    test "deadline_ms/1 converts minutes to milliseconds" do
      assert {:ok, config} = Config.from_args(["--deadline-minutes", "7.5"])
      assert Config.deadline_ms(config) == 450_000

      assert {:ok, config} = Config.from_args([])
      assert Config.deadline_ms(config) == nil
    end

    test "rejects zero and negative values" do
      assert {:error, msg} = Config.from_args(["--deadline-minutes", "0"])
      assert msg =~ "Invalid --deadline-minutes"

      assert {:error, msg} = Config.from_args(["--deadline-minutes", "-2"])
      assert msg =~ "Invalid --deadline-minutes"
    end

    test "rejects a value that is not a number" do
      assert {:error, msg} = Config.from_args(["--deadline-minutes", "soon"])
      assert msg =~ "Invalid options"

      assert {:error, msg} = Config.from_opts(deadline_minutes: "soon")
      assert msg =~ "Invalid --deadline-minutes"
    end
  end

  describe "--preset" do
    test "defaults to none with no skip calls" do
      assert {:ok, config} = Config.from_args([])
      assert config.preset == "none"
      assert config.skip_calls == []
    end

    test "returns error for unknown preset" do
      assert {:error, msg} = Config.from_args(["--preset", "django"])
      assert msg =~ "Unknown preset"
    end

    test "phoenix preset populates skip_calls with component and router DSL" do
      assert {:ok, config} = Config.from_args(["--preset", "phoenix"])
      assert config.preset == "phoenix"
      assert :attr in config.skip_calls
      assert :slot in config.skip_calls
      assert :pipeline in config.skip_calls
      assert :sigil_H in config.skip_calls
    end

    test "ecto and ash presets populate skip_calls" do
      assert {:ok, ecto} = Config.from_args(["--preset", "ecto"])
      assert :field in ecto.skip_calls
      assert :belongs_to in ecto.skip_calls

      assert {:ok, ash} = Config.from_args(["--preset", "ash"])
      assert :attributes in ash.skip_calls
      assert :relationships in ash.skip_calls
    end

    test "a preset focuses the default mutator set when --mutators is omitted" do
      assert {:ok, config} = Config.from_args(["--preset", "phoenix"])
      refute Muex.Mutator.Literal in config.mutators
      refute Muex.Mutator.FunctionCall in config.mutators
      assert Muex.Mutator.Comparison in config.mutators
      assert Muex.Mutator.ReturnValue in config.mutators
    end

    test "explicit --mutators overrides the preset focus" do
      assert {:ok, config} =
               Config.from_args(["--preset", "phoenix", "--mutators", "literal"])

      assert config.mutators == [Muex.Mutator.Literal]
    end
  end

  describe "umbrella support via --app" do
    test "sets files to apps/<app>/lib" do
      assert {:ok, config} = Config.from_args(["--app", "my_app"])
      assert config.app == "my_app"
      assert config.files == ["apps/my_app/lib"]
    end

    test "sets test_paths to apps/<app>/test" do
      assert {:ok, config} = Config.from_args(["--app", "my_app"])
      assert config.test_paths == ["apps/my_app/test"]
    end

    test "explicit --files overrides --app for files" do
      assert {:ok, config} =
               Config.from_args(["--app", "my_app", "--files", "custom/lib"])

      assert config.app == "my_app"
      assert config.files == ["custom/lib"]
    end

    test "explicit --test-paths overrides --app for test_paths" do
      assert {:ok, config} =
               Config.from_args(["--app", "my_app", "--test-paths", "custom/test"])

      assert config.app == "my_app"
      assert config.test_paths == ["custom/test"]
    end

    test "both --files and --test-paths override --app" do
      assert {:ok, config} =
               Config.from_args([
                 "--app",
                 "my_app",
                 "--files",
                 "custom/lib",
                 "--test-paths",
                 "custom/test,shared/test"
               ])

      assert config.files == ["custom/lib"]
      assert config.test_paths == ["custom/test", "shared/test"]
    end

    @tag :tmp_dir
    test "resolves the umbrella root as the project root of an app", %{tmp_dir: tmp_dir} do
      File.mkdir_p!(Path.join(tmp_dir, "apps/my_app/lib"))
      File.write!(Path.join(tmp_dir, "mix.exs"), "# umbrella mix.exs")
      File.write!(Path.join(tmp_dir, "apps/my_app/mix.exs"), "# app mix.exs")

      assert {:ok, config} =
               Config.from_args([
                 "--app",
                 "my_app",
                 "--files",
                 Path.join(tmp_dir, "apps/my_app/lib")
               ])

      assert config.project_root == tmp_dir
    end

    @tag :tmp_dir
    test "keeps a plain project as its own root", %{tmp_dir: tmp_dir} do
      File.mkdir_p!(Path.join(tmp_dir, "lib"))
      File.write!(Path.join(tmp_dir, "mix.exs"), "# project mix.exs")

      assert {:ok, config} = Config.from_args(["--files", Path.join(tmp_dir, "lib")])
      assert config.project_root == tmp_dir
    end
  end

  describe "test-paths parsing" do
    test "single directory" do
      assert {:ok, config} = Config.from_args(["--test-paths", "test"])
      assert config.test_paths == ["test"]
    end

    test "multiple comma-separated directories" do
      assert {:ok, config} =
               Config.from_args(["--test-paths", "test/unit,test/integration"])

      assert config.test_paths == ["test/unit", "test/integration"]
    end

    test "glob patterns preserved" do
      assert {:ok, config} =
               Config.from_args(["--test-paths", "test/**/*_test.exs"])

      assert config.test_paths == ["test/**/*_test.exs"]
    end

    test "mixed directories and globs" do
      assert {:ok, config} =
               Config.from_args([
                 "--test-paths",
                 "test/unit,integration/**/*_test.exs,test/specific_test.exs"
               ])

      assert config.test_paths == [
               "test/unit",
               "integration/**/*_test.exs",
               "test/specific_test.exs"
             ]
    end

    test "trims whitespace around entries" do
      assert {:ok, config} =
               Config.from_args(["--test-paths", " test/unit , test/integration "])

      assert config.test_paths == ["test/unit", "test/integration"]
    end

    test "filters out empty entries" do
      assert {:ok, config} =
               Config.from_args(["--test-paths", "test,,test/unit,"])

      assert config.test_paths == ["test", "test/unit"]
    end
  end

  describe "from_opts/1" do
    test "builds config from keyword list" do
      assert {:ok, config} =
               Config.from_opts(
                 files: "lib/my_app",
                 test_paths: "spec,test",
                 language: "elixir",
                 verbose: true
               )

      assert config.files == ["lib/my_app"]
      assert config.test_paths == ["spec", "test"]
      assert config.verbose == true
    end

    test "app sets default paths" do
      assert {:ok, config} = Config.from_opts(app: "billing")
      assert config.files == ["apps/billing/lib"]
      assert config.test_paths == ["apps/billing/test"]
    end
  end

  describe "optimizer_opts/1" do
    test "conservative preset" do
      assert {:ok, config} = Config.from_args(["--optimize-level", "conservative"])
      opts = Config.optimizer_opts(config)
      assert opts[:enabled] == true
      assert opts[:min_complexity] == 1
      assert opts[:max_mutations_per_function] == 50
    end

    test "balanced preset (default)" do
      assert {:ok, config} = Config.from_args([])
      opts = Config.optimizer_opts(config)
      assert opts[:min_complexity] == 2
      assert opts[:max_mutations_per_function] == 20
    end

    test "aggressive preset" do
      assert {:ok, config} = Config.from_args(["--optimize-level", "aggressive"])
      opts = Config.optimizer_opts(config)
      assert opts[:min_complexity] == 3
      assert opts[:max_mutations_per_function] == 10
    end

    test "min_complexity override" do
      assert {:ok, config} = Config.from_args(["--min-complexity", "7"])
      opts = Config.optimizer_opts(config)
      assert opts[:min_complexity] == 7
    end

    test "max_per_function override" do
      assert {:ok, config} = Config.from_args(["--max-per-function", "42"])
      opts = Config.optimizer_opts(config)
      assert opts[:max_mutations_per_function] == 42
    end
  end

  describe "expand_test_paths/1" do
    test "expands directory to test files" do
      assert {:ok, config} = Config.from_args(["--test-paths", "test"])
      files = Config.expand_test_paths(config.test_paths)
      # Our project has test files in test/
      assert match?([_ | _], files)
      assert Enum.all?(files, &String.ends_with?(&1, "_test.exs"))
    end

    test "glob patterns are expanded" do
      assert {:ok, config} = Config.from_args(["--test-paths", "test/muex/*_test.exs"])
      files = Config.expand_test_paths(config.test_paths)
      assert match?([_ | _], files)
      assert Enum.all?(files, &String.starts_with?(&1, "test/muex/"))
    end

    test "nonexistent path returns empty" do
      assert {:ok, config} = Config.from_args(["--test-paths", "nonexistent_dir"])
      files = Config.expand_test_paths(config.test_paths)
      assert files == []
    end

    test "multiple test paths are all expanded and deduped" do
      assert {:ok, config} =
               Config.from_args(["--test-paths", "test/muex,test/muex"])

      files = Config.expand_test_paths(config.test_paths)
      # Should be deduped
      assert files == Enum.uniq(files)
    end
  end

  describe "--mutator-paths" do
    test "custom mutator from external path is discovered" do
      id = System.unique_integer([:positive])
      mod = Module.concat([Muex, Mutator, :"TestNoop#{id}"])
      dir = Path.join(System.tmp_dir!(), "muex_custom_mutators_#{id}")
      File.mkdir_p!(dir)

      File.write!(Path.join(dir, "noop_mutator.ex"), """
      defmodule #{inspect(mod)} do
        @behaviour Muex.Mutator

        @impl true
        def name, do: "TestNoop"

        @impl true
        def description, do: "No-op test mutator"

        @impl true
        def mutate(_ast, _context), do: []

        @impl true
        def supported_languages, do: [Muex.Language.Elixir, Muex.Language.Erlang]
      end
      """)

      try do
        assert {:ok, config} = Config.from_args(["--mutator-paths", dir])
        assert Enum.any?(config.mutators, &(&1 == mod))
      after
        :code.purge(mod)
        :code.delete(mod)
        File.rm_rf!(dir)
      end
    end

    test "non-mutator files in path are ignored" do
      id = System.unique_integer([:positive])
      mod = Module.concat([Muex, TestHelper, :"NotAMutator#{id}"])
      dir = Path.join(System.tmp_dir!(), "muex_custom_non_mutator_#{id}")
      File.mkdir_p!(dir)

      File.write!(Path.join(dir, "helper.ex"), """
      defmodule #{inspect(mod)} do
        def hello, do: :world
      end
      """)

      try do
        assert {:ok, config} = Config.from_args(["--mutator-paths", dir])
        refute Enum.any?(config.mutators, &(&1 == mod))
      after
        :code.purge(mod)
        :code.delete(mod)
        File.rm_rf!(dir)
      end
    end

    test "empty mutator-paths does not affect defaults" do
      assert {:ok, with_paths} = Config.from_args(["--mutator-paths", ""])
      assert {:ok, without} = Config.from_args([])
      assert with_paths.mutators == without.mutators
    end
  end
end

defmodule Muex.ConfigMirrorTest do
  use ExUnit.Case, async: false

  alias Muex.Config

  setup do
    on_exit(fn -> Application.delete_env(:muex, :mirror) end)
  end

  test "mirror dirs default to the :muex application config" do
    Application.put_env(:muex, :mirror, ["connector"])

    assert {:ok, config} = Config.from_args([])
    assert config.mirror == ["connector"]
  end

  test "--mirror overrides the application config" do
    Application.put_env(:muex, :mirror, ["connector"])

    assert {:ok, config} = Config.from_args(["--mirror", "assets"])
    assert config.mirror == ["assets"]
  end

  test "an invalid application config is an error" do
    Application.put_env(:muex, :mirror, ["lib"])

    assert {:error, msg} = Config.from_args([])
    assert msg =~ "lib"
  end
end

defmodule Muex.ConfigMutatorsEnvTest do
  use ExUnit.Case, async: false

  alias Muex.Config

  defmodule CustomMutator do
    @behaviour Muex.Mutator

    @impl true
    def name, do: "CustomMutator"

    @impl true
    def description, do: "Test custom mutator registered via app env"

    @impl true
    def mutate(_ast, _context), do: []

    @impl true
    def supported_languages, do: [Muex.Language.Elixir]
  end

  setup do
    on_exit(fn -> Application.delete_env(:muex, :mutators) end)
  end

  test "mutators configured via application env are included in defaults and selectable by CLI key" do
    Application.put_env(:muex, :mutators, %{"custom" => CustomMutator})

    assert {:ok, default_config} = Config.from_args([])
    assert CustomMutator in default_config.mutators

    assert {:ok, selected_config} = Config.from_args(["--mutators", "custom"])
    assert selected_config.mutators == [CustomMutator]
  end

  test "mutators configured via application env can override built-in keys" do
    Application.put_env(:muex, :mutators, %{"arithmetic" => CustomMutator})

    assert {:ok, default_config} = Config.from_args([])
    assert CustomMutator in default_config.mutators
    refute Muex.Mutator.Arithmetic in default_config.mutators

    assert {:ok, selected_config} = Config.from_args(["--mutators", "arithmetic"])
    assert selected_config.mutators == [CustomMutator]
  end
end

defmodule Muex.ConfigUnloadedAppTest do
  use ExUnit.Case, async: false

  alias Muex.Config

  # `mix archive.install hex muex` runs the task without loading the :muex
  # application, so its module list is not available.
  test "built-in mutators are found when the :muex application is not loaded" do
    :ok = Application.stop(:muex)
    :ok = Application.unload(:muex)
    on_exit(fn -> {:ok, _} = Application.ensure_all_started(:muex) end)

    assert Muex.Mutator.Arithmetic in Config.all_mutators()
  end
end
