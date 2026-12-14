defmodule Muex.Mutator.FunctionCall do
  @moduledoc """
  Mutator for function calls.

  Applies mutations to function calls:
  - Remove function calls (replace with nil)
  - Swap function arguments (when there are 2+ args)
  """
  @behaviour Muex.Mutator

  @commutative_ops [:+, :*, :==, :!=, :===, :!==, :and, :or, :&&, :||]
  @impl true
  def name do
    "FunctionCall"
  end

  @impl true
  def description do
    "Mutates function calls (remove calls, swap arguments)"
  end

  @impl true
  def supported_languages, do: [Muex.Language.Elixir, Muex.Language.Erlang]

  @impl true
  def mutate(ast, context) do
    case ast do
      {func, meta, args} when is_atom(func) and is_list(args) and args != [] ->
        line = Keyword.get(meta, :line, 0)

        if special_form?(func) do
          []
        else
          mutations = []
          mutations = [build_mutation(nil, "remove #{func}() call", context, line) | mutations]

          mutations =
            if swappable?(args) do
              swapped_args = swap_first_two(args)

              [
                build_mutation(
                  {func, meta, swapped_args},
                  "swap arguments in #{func}()",
                  context,
                  line
                )
                | mutations
              ]
            else
              mutations
            end

          Enum.reverse(mutations)
        end

      {{:., dot_meta, [module, func]}, meta, args} when is_list(args) and args != [] ->
        line = Keyword.get(meta, :line, 0)
        mutations = []

        mutations = [
          build_mutation(nil, "remove #{inspect(module)}.#{func}() call", context, line)
          | mutations
        ]

        mutations =
          if swappable?(args) do
            swapped_args = swap_first_two(args)

            [
              build_mutation(
                {{:., dot_meta, [module, func]}, meta, swapped_args},
                "swap arguments in #{inspect(module)}.#{func}()",
                context,
                line
              )
              | mutations
            ]
          else
            mutations
          end

        Enum.reverse(mutations)

      _ ->
        []
    end
  end

  @impl true
  def equivalent?(%{description: description, ast: {func, _, _}}) when is_atom(func) do
    String.contains?(description, "swap arguments") and func in @commutative_ops
  end

  def equivalent?(%{description: description, ast: {{:., _, [_, func]}, _, _}}) do
    String.contains?(description, "swap arguments") and func in @commutative_ops
  end

  def equivalent?(_mutation), do: false

  defp special_form?(func) do
    func in [
      :def,
      :defp,
      :defmacro,
      :defmacrop,
      :defdelegate,
      :defguard,
      :defguardp,
      :defmodule,
      :defstruct,
      :import,
      :require,
      :alias,
      :use,
      :quote,
      :unquote,
      :if,
      :unless,
      :case,
      :cond,
      :for,
      :with,
      :receive,
      :try,
      :__block__,
      :=,
      :|>,
      :.,
      :&,
      :->,
      :<-,
      :when,
      :fn,
      :%{},
      :%
    ]
  end

  defp swappable?([first, second | _rest]), do: not same_ast?(first, second)
  defp swappable?(_args), do: false

  defp same_ast?(a, b), do: strip_meta(a) == strip_meta(b)

  defp strip_meta({form, meta, args}) when is_list(meta) and is_list(args) do
    if Keyword.keyword?(meta) do
      {strip_meta(form), Keyword.take(meta, [:counter]), Enum.map(args, &strip_meta/1)}
    else
      {strip_meta(form), strip_meta(meta), Enum.map(args, &strip_meta/1)}
    end
  end

  defp strip_meta({form, meta, context}) when is_list(meta) and is_atom(context) do
    if Keyword.keyword?(meta) do
      {strip_meta(form), Keyword.take(meta, [:counter]), context}
    else
      {strip_meta(form), strip_meta(meta), context}
    end
  end

  defp strip_meta({left, right}), do: {strip_meta(left), strip_meta(right)}
  defp strip_meta(list) when is_list(list), do: Enum.map(list, &strip_meta/1)
  defp strip_meta(other), do: other

  defp swap_first_two([first, second | rest]) do
    [second, first | rest]
  end

  defp swap_first_two(args) do
    args
  end

  defp build_mutation(mutated_ast, description, context, line) do
    %{
      ast: mutated_ast,
      mutator: __MODULE__,
      description: "#{name()}: #{description}",
      location: %{file: Map.get(context, :file, "unknown"), line: line}
    }
  end
end
