defmodule Muex.Config do
  @moduledoc """
  Central configuration for Muex mutation testing runs.

  Parses command-line arguments into a normalized struct consumed by the
  pipeline. Supports umbrella apps (`--app`), explicit test paths
  (`--test-paths`), and all existing flags.

  ## Application Configuration

  Custom language adapters, mutators, and mirrored directories can be
  configured in `config/config.exs` (or any imported config file):

    * `:languages` - A `%{String.t() => module()}` map of additional
      language adapters (read at compile time via `Application.compile_env/3`).
      Each key is the CLI name passed to `--language` and the value is a
      module implementing the `Muex.Language` behaviour.

          config :muex, languages: %{"lua" => MyApp.Language.Lua}

    * `:mutators` - A `%{String.t() => module()}` map of additional
      mutators (read at runtime via `Application.get_env/3`). Each key is
      the CLI name usable in `--mutators` and the value is a module
      implementing the `Muex.Mutator` behaviour.

          config :muex, mutators: %{"string" => MyApp.Mutator.String}

  Built-in language adapters (`"elixir"`, `"erlang"`) and all built-in
  mutators discovered from `:muex` are always available. Entries in the
  configured maps override built-in entries with the same key.

  ## CLI Options

    * `--files` / `--path` - Source directory, file, or glob pattern (default: `"lib"`)
    * `--test-paths` - Comma-separated list of test directories, files, or glob
      patterns (default: `"test"`). Each entry is resolved independently: a
      directory is expanded to `dir/**/*_test.exs`, a glob is used as-is, and a
      regular file is taken literally.
    * `--app` - Target a single OTP application inside an umbrella project.
      Sets `--files` to `apps/<app>/lib` and `--test-paths` to
      `apps/<app>/test` unless those flags are provided explicitly.
    * `--language` - Language adapter: `elixir` or `erlang` (default: `elixir`)
    * `--mutators` - Comma-separated list of mutator names (default: all)
    * `--mutator-paths` - Comma-separated directories containing custom mutator
      modules implementing `Muex.Mutator` behaviour. Files are compiled and
      loaded at runtime.
    * `--concurrency` - Number of parallel workers (default: number of schedulers)
    * `--timeout` - Test timeout in milliseconds (default: 10000)
    * `--deadline-minutes` - Stop starting new mutants this many minutes after the
      first one starts (positive number, default: none). Mutants already running
      finish, and the report covers the mutants that ran, marked partial. The
      clock starts after sandbox setup and the baseline run.
    * `--fail-at` - Minimum mutation score percentage to pass (default: 80)
    * `--format` - Output format: `terminal`, `json`, `html` (default: `terminal`)
    * `--output` - Write the `json` or `html` report to this file and print a
      one-line summary instead. Requires `--format json` or `--format html`.
      Without it, `json` prints to stdout and `html` writes `muex-report.html`.
    * `--min-score` - Minimum file complexity score for inclusion (default: 20)
    * `--max-mutations` - Cap total mutations tested; 0 = unlimited (default: 0)
    * `--no-filter` - Disable intelligent file filtering
    * `--verbose` - Show detailed progress information
    * `--optimize` / `--no-optimize` - Enable/disable mutation optimization (default: enabled)
    * `--tce` / `--no-tce` - Enable/disable Trivial Compiler Equivalence, which
      drops mutants that compile to identical BEAM code (default: enabled)
    * `--since` - Only test mutations on lines changed since the given git ref
      (e.g. `--since main`), using `git diff <ref>...HEAD` (PR semantics)
    * `--coverage-guided` - Run only the tests that cover each mutated line, and
      skip mutations on lines no test exercises (default: disabled)
    * `--mirror` - Comma-separated extra top-level directories to symlink into
      the mutation sandboxes besides the defaults (`config`, `priv`), for
      projects that read other top-level paths at compile time. Can also be
      set with `config :muex, mirror: ["connector"]`.
    * `--optimize-level` - Preset: `conservative`, `balanced`, `aggressive` (default: `balanced`)
    * `--min-complexity` - Override minimum complexity for optimizer
    * `--max-per-function` - Override maximum mutations per function for optimizer
    * `--keep-metadata-mutations` - Keep mutations that have no usable source
      location (reported at `line: 0`). These are typically compile-time
      metadata; they are dropped by default to keep reports actionable.
    * `--preset` - Framework preset that prunes noisy DSL calls: `phoenix`,
      `ecto`, `ash`, or `none` (default: `none`).

  ## Presets

  Presets reduce invalid/noisy mutations in framework-heavy modules by
  pruning known DSL macros during traversal (in addition to the always-on
  pruning of aliases, directives, docs, and keyword keys):

    * `phoenix` - component and router DSL (`attr`, `slot`, `~H`, `scope`,
      `pipeline`, `plug`, `live`, `get`/`post`/..., and similar)
    * `ecto` - schema DSL (`schema`, `field`, `belongs_to`, `has_many`, ...)
    * `ash` - resource DSL (`attributes`, `relationships`, `actions`, ...)

  When `--mutators` is not given and a preset other than `none` is selected,
  Muex focuses on function-body operators (`arithmetic`, `boolean`,
  `comparison`, `conditional`, `return_value`, `statement_deletion`) and
  omits the noisier `literal` and `function_call` mutators. Passing
  `--mutators` explicitly always overrides this default.
  """

  @type t :: %__MODULE__{
          files: [String.t()],
          test_paths: [String.t()],
          app: String.t() | nil,
          project_root: Path.t(),
          language: module(),
          mutators: [module()],
          concurrency: pos_integer(),
          timeout_ms: pos_integer(),
          deadline_minutes: float() | nil,
          fail_at: number(),
          format: String.t(),
          output: Path.t() | nil,
          min_score: non_neg_integer(),
          max_mutations: non_neg_integer(),
          filter: boolean(),
          verbose: boolean(),
          optimize: boolean(),
          tce: boolean(),
          since: String.t() | nil,
          coverage_guided: boolean(),
          optimize_level: String.t(),
          min_complexity: non_neg_integer() | nil,
          max_per_function: pos_integer() | nil,
          keep_metadata: boolean(),
          preset: String.t(),
          skip_calls: [atom()],
          mirror: [String.t()]
        }
  @enforce_keys [:files, :test_paths, :project_root, :language, :mutators]
  defstruct [
    :files,
    :test_paths,
    :app,
    :project_root,
    :language,
    :mutators,
    concurrency: 4,
    timeout_ms: 10_000,
    deadline_minutes: nil,
    fail_at: 80,
    format: "terminal",
    output: nil,
    min_score: 20,
    max_mutations: 0,
    filter: true,
    verbose: false,
    optimize: true,
    tce: true,
    since: nil,
    coverage_guided: false,
    optimize_level: "balanced",
    min_complexity: nil,
    max_per_function: nil,
    keep_metadata: false,
    preset: "none",
    skip_calls: [],
    mirror: []
  ]

  @option_spec files: :string,
               path: :string,
               test_paths: :string,
               app: :string,
               project_root: :string,
               language: :string,
               mutators: :string,
               mutator_paths: :string,
               concurrency: :integer,
               timeout: :integer,
               deadline_minutes: :float,
               fail_at: :integer,
               format: :string,
               output: :string,
               min_score: :integer,
               max_mutations: :integer,
               no_filter: :boolean,
               verbose: :boolean,
               optimize: :boolean,
               no_optimize: :boolean,
               tce: :boolean,
               no_tce: :boolean,
               since: :string,
               coverage_guided: :boolean,
               optimize_level: :string,
               min_complexity: :integer,
               max_per_function: :integer,
               keep_metadata_mutations: :boolean,
               preset: :string,
               mirror: :string
  @doc "Parses a list of CLI argument strings into a `%Config{}`.\n\nReturns `{:ok, config}` or `{:error, reason}`.\n"
  @spec from_args([String.t()]) :: {:ok, t()} | {:error, String.t()}
  def from_args(args) do
    case OptionParser.parse(args, strict: @option_spec) do
      {_opts, _rest, [_ | _] = invalid} ->
        {:error, "Invalid options: #{inspect(invalid)}"}

      {opts, _rest, _} ->
        from_opts(opts)
    end
  end

  @doc "Builds a `%Config{}` from a keyword list (already parsed by OptionParser or\nassembled programmatically).\n\nReturns `{:ok, config}` or `{:error, reason}`.\n"
  @spec from_opts(keyword()) :: {:ok, t()} | {:error, String.t()}
  def from_opts(opts) do
    app = Keyword.get(opts, :app)
    extra_paths = parse_mutator_paths(Keyword.get(opts, :mutator_paths))

    files = resolve_files(opts, app)
    project_root = resolve_project_root(Keyword.get(opts, :project_root), files)
    format = Keyword.get(opts, :format, "terminal")

    with {:ok, language} <- resolve_language(Keyword.get(opts, :language, "elixir")),
         {:ok, preset} <- validate_preset(Keyword.get(opts, :preset, "none")),
         {:ok, mutators} <-
           resolve_mutators(Keyword.get(opts, :mutators), extra_paths, language, preset),
         {:ok, optimize_level} <-
           validate_optimize_level(Keyword.get(opts, :optimize_level, "balanced")),
         {:ok, format} <- validate_format(format),
         {:ok, output} <- validate_output(Keyword.get(opts, :output), format),
         {:ok, mirror} <- validate_mirror(Keyword.get(opts, :mirror)),
         {:ok, deadline_minutes} <- validate_deadline(Keyword.get(opts, :deadline_minutes)) do
      config = %__MODULE__{
        files: files,
        test_paths: resolve_test_paths(opts, app),
        app: app,
        project_root: project_root,
        language: language,
        mutators: mutators,
        concurrency: Keyword.get(opts, :concurrency, System.schedulers_online()),
        timeout_ms: Keyword.get(opts, :timeout, 10_000),
        deadline_minutes: deadline_minutes,
        fail_at: Keyword.get(opts, :fail_at, 80),
        format: format,
        output: output,
        min_score: Keyword.get(opts, :min_score, 20),
        max_mutations: Keyword.get(opts, :max_mutations, 0),
        filter: not Keyword.get(opts, :no_filter, false),
        verbose: Keyword.get(opts, :verbose, false),
        optimize: resolve_optimize(opts),
        tce: resolve_tce(opts),
        since: Keyword.get(opts, :since),
        coverage_guided: Keyword.get(opts, :coverage_guided, false),
        optimize_level: optimize_level,
        min_complexity: Keyword.get(opts, :min_complexity),
        max_per_function: Keyword.get(opts, :max_per_function),
        keep_metadata: Keyword.get(opts, :keep_metadata_mutations, false),
        preset: preset,
        skip_calls: preset_skip_calls(preset),
        mirror: mirror
      }

      {:ok, config}
    end
  end

  @doc """
  The deadline in milliseconds, or `nil` when there is none.
  """
  @spec deadline_ms(t()) :: non_neg_integer() | nil
  def deadline_ms(%__MODULE__{deadline_minutes: nil}), do: nil
  def deadline_ms(%__MODULE__{deadline_minutes: minutes}), do: round(minutes * 60_000)

  @doc "Returns optimizer options derived from the config's optimization settings.\n"
  @spec optimizer_opts(t()) :: keyword()
  def optimizer_opts(%__MODULE__{} = config) do
    base =
      case config.optimize_level do
        "conservative" ->
          [
            enabled: true,
            min_complexity: 1,
            max_mutations_per_function: 50,
            cluster_similarity_threshold: 0.8,
            keep_boundary_mutations: true
          ]

        "balanced" ->
          [
            enabled: true,
            min_complexity: 2,
            max_mutations_per_function: 20,
            cluster_similarity_threshold: 0.8,
            keep_boundary_mutations: true
          ]

        "aggressive" ->
          [
            enabled: true,
            min_complexity: 3,
            max_mutations_per_function: 10,
            cluster_similarity_threshold: 0.8,
            keep_boundary_mutations: true
          ]
      end

    base =
      if config.min_complexity do
        Keyword.put(base, :min_complexity, config.min_complexity)
      else
        base
      end

    if config.max_per_function do
      Keyword.put(base, :max_mutations_per_function, config.max_per_function)
    else
      base
    end
  end

  @doc """
  Expands a list of test path entries into actual file paths on disk.

  Each entry is treated as follows:
    - Directory -> expands to `dir/**/*_test.exs`
    - Glob pattern (contains `*` or `?`) -> expanded via `Path.wildcard/1`
    - Regular file -> taken literally
    - Other -> attempted as a wildcard pattern
  """
  @spec expand_test_paths([String.t()]) :: [Path.t()]
  def expand_test_paths(paths) when is_list(paths) do
    paths |> Enum.flat_map(&expand_test_path/1) |> Enum.uniq()
  end

  @doc "Expands a single test path entry into matching file paths.\n\nHandles directories, glob patterns, regular files, and fallback wildcard.\n"
  @spec expand_test_path(String.t()) :: [Path.t()]
  def expand_test_path(path) do
    cond do
      String.contains?(path, ["*", "?"]) -> Path.wildcard(path)
      File.dir?(path) -> Path.wildcard(Path.join([path, "**", "*_test.exs"]))
      File.regular?(path) -> [path]
      true -> Path.wildcard(path)
    end
  end

  defp resolve_files(opts, app) do
    explicit = Keyword.get(opts, :files) || Keyword.get(opts, :path)

    cond do
      explicit ->
        explicit
        |> String.split(",")
        |> Enum.map(&String.trim/1)
        |> Enum.reject(&(&1 == ""))

      app ->
        [Path.join(["apps", app, "lib"])]

      true ->
        ["lib"]
    end
  end

  defp resolve_test_paths(opts, app) do
    case Keyword.get(opts, :test_paths) do
      nil ->
        if app do
          [Path.join(["apps", app, "test"])]
        else
          ["test"]
        end

      raw ->
        raw |> String.split(",") |> Enum.map(&String.trim/1) |> Enum.reject(&(&1 == ""))
    end
  end

  defp resolve_optimize(opts) do
    cond do
      Keyword.get(opts, :no_optimize, false) -> false
      Keyword.has_key?(opts, :optimize) -> Keyword.get(opts, :optimize)
      true -> true
    end
  end

  defp resolve_tce(opts) do
    cond do
      Keyword.get(opts, :no_tce, false) -> false
      Keyword.has_key?(opts, :tce) -> Keyword.get(opts, :tce)
      true -> true
    end
  end

  defp parse_mutator_paths(nil), do: []

  defp parse_mutator_paths(raw) do
    raw
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  @language_map %{
                  "elixir" => Muex.Language.Elixir,
                  "erlang" => Muex.Language.Erlang
                }
                |> Map.merge(Application.compile_env(:muex, :languages, %{}))
  defp resolve_language(name) do
    with module <-
           Map.get_lazy(@language_map, name, fn ->
             Module.concat([Muex.Language, Macro.camelize(name)])
           end),
         {:module, ^module} <- Code.ensure_loaded(module),
         do: {:ok, module},
         else: (_ -> {:error, "Unknown language: #{name}"})
  end

  @doc false
  def all_mutators(extra_paths \\ [], language \\ Muex.Language.Elixir) do
    configured = configured_mutators(language)

    discovered_mutators(extra_paths, language)
    |> Enum.reject(fn mod -> Map.has_key?(configured, mutator_key(mod)) end)
    |> Kernel.++(Map.values(configured))
    |> Enum.uniq()
    |> Enum.sort_by(&Module.split/1)
  end

  defp discovered_mutators(extra_paths, language) do
    builtin = discover_mutators(:muex)
    external = load_external_mutators(extra_paths)

    (builtin ++ external)
    |> Enum.uniq()
    |> Enum.filter(fn mod -> language in mod.supported_languages() end)
  end

  defp configured_mutators(language) do
    :muex
    |> Application.get_env(:mutators, %{})
    |> Enum.filter(fn {_name, mod} ->
      Code.ensure_loaded?(mod) and mutator?(mod) and language in mod.supported_languages()
    end)
    |> Map.new()
  end

  defp mutator_key(mod) do
    mod |> Module.split() |> List.last() |> Macro.underscore()
  end

  defp discover_mutators(app) do
    # Installed as a Mix archive, muex runs without its application being
    # loaded, and get_key/2 returns :undefined.
    _ = Application.load(app)

    case :application.get_key(app, :modules) do
      {:ok, modules} -> Enum.filter(modules, &mutator?/1)
      :undefined -> []
    end
  end

  defp load_external_mutators(paths) when paths in [[], nil] do
    []
  end

  defp load_external_mutators(paths) do
    paths
    |> Enum.flat_map(fn path -> path |> Path.join("**/*.ex") |> Path.wildcard() end)
    |> Enum.flat_map(fn file ->
      file
      |> Code.compile_file()
      |> Enum.map(fn {mod, _bytecode} -> mod end)
      |> Enum.filter(&mutator?/1)
    end)
  end

  defp mutator?(mod) do
    behaviours = mod.module_info(:attributes) |> Keyword.get_values(:behaviour) |> List.flatten()
    Muex.Mutator in behaviours
  rescue
    _ -> false
  end

  defp mutator_map(extra_paths, language) do
    base =
      Map.new(discovered_mutators(extra_paths, language), fn mod ->
        {mutator_key(mod), mod}
      end)

    Map.merge(base, configured_mutators(language))
  end

  defp resolve_mutators(nil, extra_paths, language, preset) do
    case preset_focus_mutators(preset, extra_paths, language) do
      nil -> {:ok, all_mutators(extra_paths, language)}
      mutators -> {:ok, mutators}
    end
  end

  defp resolve_mutators(raw, extra_paths, language, _preset) do
    names = raw |> String.split(",") |> Enum.map(&String.trim/1)

    Enum.reduce_while(names, {:ok, []}, fn name, {:ok, acc} ->
      case Map.fetch(mutator_map(extra_paths, language), name) do
        {:ok, mod} -> {:cont, {:ok, acc ++ [mod]}}
        :error -> {:halt, {:error, "Unknown mutator: #{name}"}}
      end
    end)
  end

  # nil = no deadline. Otherwise a positive number of minutes; an integer from
  # a keyword list is accepted (OptionParser gives floats) and normalized.
  defp validate_deadline(nil), do: {:ok, nil}

  defp validate_deadline(minutes) when is_number(minutes) and minutes > 0,
    do: {:ok, minutes / 1}

  defp validate_deadline(other) do
    {:error, "Invalid --deadline-minutes: #{inspect(other)}. Use a positive number of minutes"}
  end

  defp validate_optimize_level(level) when level in ~w(conservative balanced aggressive) do
    {:ok, level}
  end

  defp validate_optimize_level(other) do
    {:error, "Unknown optimization level: #{other}. Use conservative, balanced, or aggressive"}
  end

  defp validate_format(format) when format in ~w(terminal json html), do: {:ok, format}

  defp validate_format(other) do
    {:error, "Unknown format: #{other}. Use terminal, json, or html"}
  end

  defp validate_output(nil, _format), do: {:ok, nil}
  defp validate_output("", _format), do: {:error, "--output needs a file path"}

  defp validate_output(path, format) when format in ~w(json html), do: {:ok, path}

  defp validate_output(_path, format) do
    {:error, "--output needs --format json or --format html, not #{format}"}
  end

  @unmirrorable_dirs ~w(lib test deps _build apps config .git)

  defp validate_mirror(nil), do: validate_mirror(Application.get_env(:muex, :mirror, []))

  defp validate_mirror(raw) when is_binary(raw) do
    raw
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> validate_mirror()
  end

  defp validate_mirror(dirs) when is_list(dirs) do
    if Enum.all?(dirs, &is_binary/1) do
      case Enum.find(dirs, &(&1 in @unmirrorable_dirs)) do
        nil -> {:ok, dirs}
        dir -> {:error, "Cannot mirror #{dir}: muex manages it already"}
      end
    else
      {:error, "Invalid mirror dirs: #{inspect(dirs)}"}
    end
  end

  defp validate_mirror(other), do: {:error, "Invalid mirror dirs: #{inspect(other)}"}

  # DSL call names pruned during traversal for each framework preset. These
  # are macros whose "literals" are compile-time metadata (option keys,
  # route paths, field names) rather than runtime values.
  @preset_skip_calls %{
    "none" => [],
    "phoenix" => [
      :attr,
      :slot,
      :embed_templates,
      :sigil_H,
      :scope,
      :pipeline,
      :pipe_through,
      :plug,
      :live,
      :live_session,
      :forward,
      :resources,
      :get,
      :post,
      :put,
      :patch,
      :delete,
      :options,
      :head,
      :on_mount
    ],
    "ecto" => [
      :schema,
      :embedded_schema,
      :field,
      :belongs_to,
      :has_many,
      :has_one,
      :many_to_many,
      :embeds_one,
      :embeds_many,
      :timestamps
    ],
    "ash" => [
      :attributes,
      :attribute,
      :relationships,
      :relationship,
      :actions,
      :action,
      :resource,
      :code_interface,
      :policies,
      :policy
    ]
  }

  # Focused mutator set used when a preset is active and --mutators is omitted.
  @preset_focus_mutators ~w(arithmetic boolean comparison conditional return_value statement_deletion)

  defp validate_preset(preset) when preset in ~w(none phoenix ecto ash) do
    {:ok, preset}
  end

  defp validate_preset(other) do
    {:error, "Unknown preset: #{other}. Use phoenix, ecto, ash, or none"}
  end

  defp preset_skip_calls(preset), do: Map.fetch!(@preset_skip_calls, preset)

  defp preset_focus_mutators("none", _extra_paths, _language), do: nil

  defp preset_focus_mutators(_preset, extra_paths, language) do
    map = mutator_map(extra_paths, language)

    @preset_focus_mutators
    |> Enum.map(&Map.get(map, &1))
    |> Enum.reject(&is_nil/1)
  end

  # Detect the project root from an explicit option or by walking up from
  # the first --files path to find the nearest mix.exs.
  defp resolve_project_root(nil, files) do
    first_path = List.first(files) || "lib"
    first_path |> Path.expand() |> find_mix_project_root() |> umbrella_root()
  end

  defp resolve_project_root(explicit, _files), do: Path.expand(explicit)

  # The nearest mix.exs above a file in an umbrella child is the child's own,
  # so `--app my_app` would make apps/my_app the project root. Its sandbox
  # would then hold that one app, and the app's
  # `config_path: "../../config/config.exs"` would point outside it. When the
  # project found sits at <root>/apps/<app> and <root> has a mix.exs, the
  # umbrella root is the project.
  defp umbrella_root(dir) do
    apps_dir = Path.dirname(dir)
    root = Path.dirname(apps_dir)

    if Path.basename(apps_dir) == "apps" and File.regular?(Path.join(root, "mix.exs")) do
      root
    else
      dir
    end
  end

  defp find_mix_project_root(path) do
    # If `path` is a file, start from its parent directory
    dir = if File.dir?(path), do: path, else: Path.dirname(path)

    if File.regular?(Path.join(dir, "mix.exs")) do
      dir
    else
      parent = Path.dirname(dir)

      if parent == dir do
        # Reached filesystem root — fall back to CWD
        File.cwd!()
      else
        find_mix_project_root(parent)
      end
    end
  end
end
