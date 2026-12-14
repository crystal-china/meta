# meta

Explore Crystal methods and types while developing, with readable output from
[awesome_print](https://github.com/crystal-china/awesome_print). Requires Crystal ≥ 1.16.3.

## Setup

### 1. Add a shared directory to CRYSTAL_PATH

```bash
mkdir -p "$HOME/crystal/lib"
```

Add to `~/.bashrc`:

```bash
export CRYSTAL_PATH="$(crystal env CRYSTAL_PATH):$HOME/crystal/lib"
```

### 2. Clone meta

```bash
cd "$HOME/crystal/lib"
git clone https://github.com/crystal-china/meta.git
cd meta
```

### 3. Install dependencies

```bash
shards install
```

### 4. Add crmeta to ~/.bashrc

```bash
function crmeta () (
    export CRYSTAL_META_ENABLED=1
    export CRYSTAL_OPTS="${CRYSTAL_OPTS:+$CRYSTAL_OPTS }--prelude meta/prelude"
    "$@"
)
```

Open a new terminal to load both settings.

### 5. Use it

From your application's directory:

```bash
crmeta lucky dev
# Or:
crmeta crystal run app.cr
```

No `require "meta"` or application dependency entry is needed. `crmeta` only enables
meta for that command. Release builds ALWAYS SKIP preloading meta.

## Methods

Call `meta_help` to list the available helpers.

You can print results using `ap!` or the standard library's `pp!`.

```crystal
class Foo
  def foo; end
end

module Baz
  def baz; end
  def self.hello;  end
end

class Bar < Foo
  include Baz
  def bar; end
end

ap! Baz.class_methods
pp! Bar.methods
ap! Bar.all_methods /pretty/
```

```
1.cr:15  Baz.class_methods  (Hash(String, Array(Meta::AbstractMethod)))
{
    "Baz.class" => [
        [0] def hello()
    ]
}
Bar.methods # => {"Bar" => [def bar()]}
1.cr:17  Bar.all_methods(/pretty/)  (Hash(String, Array(Meta::AbstractMethod)))
{
                           "Bar" => [],
                           "Baz" => [],
                           "Foo" => [],
                     "Reference" => [
        [0] def pretty_print(pp) : Nil
    ],
                        "Object" => [
        [0] def pretty_print(pp : PrettyPrint) : Nil,
        [1] def pretty_inspect(width = 79, newline = "\n", indent = 0) : String
    ],
    "Colorize::ObjectExtensions" => []
}
```

| Call | Result |
| --- | --- |
| `Foo.methods` / `Foo.new.methods` | Instance methods declared by `Foo`. |
| `Foo.class_methods` | Class methods declared by `Foo`, grouped under `"Foo.class"`. |
| `Foo.all_methods` / `Foo.new.all_methods` | Instance methods from `Foo` and its ancestors, grouped by declaring class or module. |
| `methods` | Top-level methods, grouped under `"Top-level"`. |
| `Foo.new.instance_vars` | Instance variable names, such as `["@name"]`. |
| `Foo.new.superclass` | Native superclass, or `nil` at the root. |
| `Foo.new.superclasses` | Superclass names through `Object`. |
| `Foo.subclasses` | Direct subclasses, as `Meta::Type` values. |
| `Foo.all_subclasses` | All descendant types, as `Meta::Type` values. |
| `Foo.constants` | Constant names. |
| `Foo.ancestors` | Ancestor class and module names. |
| `SomeModule.includers` | Types including this module. |

Method queries return `Hash(String, Array(Meta::AbstractMethod))`. Other name lists
return `Array(String)`; empty lists are `[]`.

### Filtering and sorting

`methods`, `class_methods`, and `all_methods` share these parameters. `name` can
be positional or named; all other parameters must be named:

| Parameter | Default | Usage |
| --- | --- | --- |
| `name` | `nil` | String: case-sensitive substring of the method name. Regex: name pattern. |
| `owner` | `nil` | Class/module constant or string: exact declaring type. Regex: type name pattern. |
| `visibility` | `nil` | `:public`, `:protected`, or `:private`. |
| `sort` | `false` | `true` sorts names within each group, preserving overload and group order. |
| `include_empty` | `true` | `false` hides groups with no matching methods. |

Filters combine with AND; `nil` leaves a filter unrestricted. For a generic type
`Box(T)`, `owner: Box` selects its declaration and `owner: Box(Int32)` only that
specialization. For `class_methods`, owner filters still use the declaring type
(e.g. `owner: Foo` or `owner: "Foo"`), without the display suffix `.class`.

```crystal
ap! Foo.methods("hello", sort: true)
ap! Foo.class_methods(visibility: :public)
ap! Foo.all_methods(/hello|goodbye/, owner: Foo, include_empty: false)
ap! Foo.all_methods(owner: /Enumerable/)
ap! methods(name: /^build/)
```

`all_methods` also accepts the keyword parameter `include_module` (default `true`):

```crystal
ap! Foo.all_methods(/hello/, sort: true, include_module: false) # Exclude modules.
Foo.all_methods /hello/, include_module: true # Parentheses are optional.
```

Empty groups stay visible by default, such as `{"Foo" => []}`. An unmatched owner
returns `{}`; `include_empty: false` also returns `{}` when nothing matches.

### Source locations and printing

```crystal
method = Foo.methods["Foo"].first
ap! method.with_source # Signature followed by filename and line number.
ap! Foo.all_methods.transform_values { |entries| entries.map(&.with_source) }
ap! Foo.methods, width: 100
ap! Foo.methods, width: nil # Disable automatic wrapping (default width: 80).
ap! Foo.methods, multiline: false # Single-line output.
ap! method, colors_enabled: false # Disable colors.
ap! method, raw: true   # Expand metadata fields.
```

### Metadata

Method entries expose these getters:

| Getter | Meaning |
| --- | --- |
| `name` | Method name. |
| `owner` | Declaring type name, without `.class`; `nil` for top-level methods. |
| `class_method?` | Whether returned by `class_methods`. |
| `args` | Array of `Meta::Arg`. |
| `splat_index` | Zero-based position of `*` in `args`, or `nil`. |
| `double_splat` | `**` argument as `Meta::Arg`, or `nil`. |
| `block_arg` | Named `&block` argument as `Meta::Arg`, or `nil`. |
| `accepts_block?` | Also detects methods accepting blocks through `yield`. |
| `return_type` | Declared return type expression, or `nil` if unannotated. |
| `visibility` | `:public`, `:protected`, or `:private`. |
| `abstract?` | Whether the declaration is abstract. |
| `free_vars` | Type variable names from `forall`. |
| `filename`, `line_number` | Source location; either may be `nil`. Lines start at 1. |

Arguments expose `name` (external name), `internal_name`, `restriction` (declared
type expression or `nil`), and `default_value` (source expression or `nil`). An
explicit `= nil` or `= false` is preserved as `"nil"` or `"false"`.

Type expressions describe declarations, not inferred types; a generic annotation
`T` remains `"T"`. `to_s` and `inspect` produce plain text signatures.

`method.with_source` returns `Meta::MethodWithSource`; `.method` retrieves the
original entry. `Meta::Type` exposes `.type` (native class), `.name`, and
`.all_subclasses`; `==` compares wrappers by their native class. Use `.type` when
comparing with a native class. `Meta::VERSION` reports the loaded shard version.

## More

[Reference](docs/reference.md): loading rules, alternative installation, and known
limitations, including private descendant enumeration.

To contribute: fork, create a branch, run `shards install` and `crystal spec`, then
open a pull request.

## Contributors

Based on [Ary Borenszweig's idea](https://forum.crystal-lang.org/t/print-out-the-instance-methods-defined-class-or-the-path-where-the-current-class-is/4771/2).

- Ary Borenszweig
- Billy.Zheng <vil963@gmail.com>

MIT license.
