# Reference

For installation and everyday use, see the [README](../README.md).

## Loading and dependencies

### Installing as a project dependency

```yaml
dependencies:
  meta:
    github: crystal-china/meta
```

Run `shards install`, then:

```crystal
require "meta"
```

The loaded shard version is available as `Meta::VERSION`, read from
`shard.yml` at compile time.

An explicit require enables meta's extensions to `Object` and `Class`, and loads
the `awesome_print` dependency so `ap!` is available.
Meta requires awesome_print 0.4.2 or later for its union collection and recursive
hash fixes, including when those containers hold reflected methods.
Meta is for development only: loading it with `--release` raises a compile-time
error, even when no reflection helper is called. This also applies to direct
file inclusion and builds that enable debug symbols alongside `--release`.

### Environment-controlled loading

The optional `meta/prelude` entry point loads Crystal's standard prelude, then
requires meta in development when the compiler's environment has
`CRYSTAL_META_ENABLED=true` or `CRYSTAL_META_ENABLED=1`. Unset, empty, or other
values leave meta's types and extensions unloaded. In release mode, this entry
point always skips meta, including when the environment variable enables it.

The `crmeta` function in the README sets this variable and appends
`--prelude meta/prelude` to `CRYSTAL_OPTS` for one command and its child processes.
It preserves existing compiler options and leaves the parent shell unchanged.
The entry point must be available on `CRYSTAL_PATH`. For a local copy, keep
`meta.cr` and the `meta/` directory together in the checkout's `src` directory.

```bash
crmeta crystal run app.cr             # meta enabled
crmeta crystal build app.cr --release # preloader skips meta
```

Release builds are allowed when app.cr and its dependencies do not explicitly
require meta. An explicit `require "meta"` still rejects release builds.

Crystal 1.22.3's `spec` command does not accept `--prelude`. Run `crystal spec`
without `crmeta` and explicitly require meta in tests that need it. If you already
set a prelude globally, omit that option from `CRYSTAL_OPTS` when running specs.

Crystal builds macro `run` programs in release mode with the same prelude as the
main program. Skipping meta in release mode allows those helpers to compile
while keeping meta enabled in the development program. Explicitly loading
`meta.cr` still checks the release flag, independently of `CRYSTAL_META_ENABLED`
and `LUCKY_ENV`, and raises an error if release mode is active.

The toggle is evaluated during compilation. Set it in the compiler's environment;
changing it in an already running application does not change the compiled
methods. `CRYSTAL_META_ENABLED` controls the optional preloader, so an explicit
`require "meta"` still loads meta regardless of that variable.

### Shared directories and linked checkouts

When using a shared directory on `CRYSTAL_PATH`, install the dependencies in
your meta checkout and link only that checkout into the shared directory.

For example, with `/path/to/shared-lib` already on `CRYSTAL_PATH`:

```bash
cd /path/to/meta
shards install
ln -s /path/to/meta /path/to/shared-lib/meta
```

Meta first checks the compiler's
[configured search paths](https://crystal-lang.org/reference/latest/syntax_and_semantics/requiring_files.html)
for awesome_print. If available, it uses the normal `require "awesome_print"`,
preserving the consumer's dependency choice. Otherwise, it falls back to
`lib/awesome_print/src/awesome_print.cr` relative to the meta checkout. No separate
awesome_print link or additional search path is needed.

If neither location has the dependency, compilation reports where to run
`shards install`. Errors in a dependency found on the normal search path are
reported directly; they do not trigger a fallback to another copy.

### Requiring a local entry file

To use a local checkout without adding meta to `shard.yml`, require its entry
file using a relative path. For example, with a sibling meta checkout:

```crystal
require "../meta/src/meta"
```

The path is relative to the file containing the require. Keep the checkout's
complete `src` directory and `shard.yml`: the entry file loads its internal
components using relative requires, and the version comes from the manifest.
Its `awesome_print` dependency must be available on
`CRYSTAL_PATH` or installed in the meta checkout's `lib` directory.

## Reflection and printing

These helpers collect metadata while Crystal compiles your program. You can call
them in ordinary runtime code to read that metadata as arrays, hashes, and value
objects. The results describe declarations available during compilation.

See [spec/meta_spec.cr](../spec/meta_spec.cr) for more examples.

Call `meta_help` to print all public reflection helpers, grouped by top-level,
`Object`, and `Class` entry points:

```crystal
meta_help
```

This private method in `Meta::Kernel` is included at the top level and
callable without a receiver, including inside instance methods. It uses `ap!` to
print signatures from meta's source metadata, so the list follows the loaded
version without including standard-library or application methods. The `ap!`
macro from awesome_print is also listed explicitly.

```crystal
class Foo
  def hello(name : String) : Nil
  end
end

ap! Foo.methods
# {"Foo" => [def hello(name : String) : Nil]}
```

### Method and argument metadata

Each method exposes `double_splat` and `block_arg` as optional `Meta::Arg`
values, `accepts_block?` as a boolean, `visibility` as a symbol, and `free_vars`
as an array of names from `forall`. Signatures include these details when printed.
`Method#abstract?` distinguishes abstract declarations from concrete methods;
abstract signatures retain the `abstract def` prefix, including private and
protected visibility. Manually constructed methods default to `abstract: false`.
With `yield` and no explicit block argument, or an untyped bare `&`,
`accepts_block?` is `true` and `block_arg` is `nil`; the printed signature shows `&`.
A typed unnamed block, such as `& : Int32 -> String`, retains a `block_arg`
whose `name` and `internal_name` are empty strings and whose `restriction`
contains the declared type expression. `accepts_block?` is also `true`.

`Arg#restriction` and `Method#return_type` contain the type expressions written
in the declaration, as strings. An omitted annotation produces `nil`, even when
the compiler can infer a concrete type. Generic parameters retain their declared
names: inspecting `TypedExample(Int32)` still reports `"T"` for annotations
written as `T`.

Method queries also support file-private classes, structs, and modules, including
generic types and private mixins. Type names are not looked up again as public
constants, so a public type with the same name does not replace the private type.
You can query the methods of a file-private subclass, but enumerating it through
its parent's `subclasses` or `all_subclasses` can still fail to compile.

```crystal
class TypedExample(T)
  def echo(value : T) : T
    value
  end

  def inferred(value)
    value
  end
end

TypedExample(Int32).new.echo(1) # => 1
declared = TypedExample(Int32).methods("echo").first
declared.args.first.restriction # => "T"
declared.return_type            # => "T"

TypedExample(Int32).new.inferred(1) # => 1
inferred = TypedExample(Int32).methods("inferred").first
inferred.args.first.restriction # => nil
inferred.return_type            # => nil
```

### Source locations

Methods also expose `filename : String?` and `line_number : Int32?` from the
compiler's source metadata. Line numbers start at 1. Either field can be `nil`
when its location is unknown; generated methods may refer to a macro expansion.
These fields are separate from the printed signature.

Use `method.with_source` to explicitly display the signature with its source
location:

```crystal
method = Foo.methods.first
ap! method.with_source
# def hello(name : String) : Nil # /path/to/example.cr:42

ap! Foo.all_methods.map &.with_source
```

`with_source` returns a `Meta::MethodWithSource` display value; its
`method` getter exposes the original metadata. Its `to_s` and `inspect` remain
plain text. Missing line numbers leave just the filename; missing or empty
filenames leave just the signature. Colors follow the current awesome_print
configuration, and `raw: true` expands the original method's fields.

### Declaring types and class methods

`Method#owner : String?` identifies the declaring class or module by name and
provides the class or module label used when printing. It preserves generic
arguments on concrete types, such as `"TypedExample(Int32)"`. An uninstantiated
generic declaration uses its bare name, such as `"TypedExample"`, for both the
group and owner. Declared method annotations still retain parameter names such
as `T`, and explicitly supplied ancestor arguments such as `Array(T)` remain
visible.
Class method groups use a `.class` suffix, such as `"Foo.class"`. Their method
records retain the containing type name `"Foo"` as the owner. Top-level methods
have no owner (`nil`). Manually constructed methods also default to `owner: nil`, and can supply an owner explicitly. The owner is
metadata and is not added to the printed signature.

`Method#class_method?` is `true` for records returned by `class_methods`, including
module class methods. It is `false` for instance method queries and top-level
declarations. `Foo.methods` and `Foo.all_methods` query instance methods, so their
records are also marked `false`. Manually constructed methods default to
`class_method: false`; pass `class_method: true` to mark one explicitly. This
flag does not change `to_s` or `inspect` signatures.

Arguments expose `name`, `internal_name`, `restriction`, and `default_value`.
External names retain their raw text in `name`; signatures add quotes and escapes
where Crystal requires them, such as `"odd key" value : Int32`.
Default values contain source text: a missing default is `nil`, while an explicit
`= nil` default is the string `"nil"` and `= false` is the string `"false"`.

### Printing and line wrapping

Method and argument printing uses structured metadata to color signature elements.
Type and default expression fragments use awesome_print's basic source coloring.
`to_s` and `inspect` remain plain text; disabling colors preserves the same
signature elements, while `raw: true` expands the metadata fields instead.

Awesome_print 0.4.1 or later wraps long method signatures at a default width of
80 columns. Meta supplies breakpoints between parameters, keeping each type
expression and default value intact. Indentation, array indices, mapping keys,
and visible text width are handled by awesome_print; ANSI color codes do not
count toward the width. A single parameter or source path can exceed the target
width. Source locations from `with_source` can move to a separate line.

```crystal
ap! Foo.methods(sort: true), width: 100
ap! Foo.methods(sort: true), width: nil      # Disable automatic wrapping.
ap! Foo.methods(sort: true), multiline: false
```

Wrapping changes only the whitespace at these boundaries. `to_s` and `inspect`
keep their canonical signatures regardless of the printer's width. Use
`width: nil` when comparing formatted output with those strings; with colors
enabled, also remove ANSI sequences before comparing.

### Type hierarchy and other helpers

```crystal
Foo.new.methods
Foo.new.instance_vars
Foo.new.superclass
Foo.new.superclasses
Foo.new.all_methods
```

`superclass` returns `nil` when there is no superclass, including for `Object`
and modules. `superclasses` lists the superclass names through `Object`, or
returns an empty `Array(String)` when there is no superclass.

```crystal
Foo.subclasses
Foo.all_subclasses
Foo.class_methods
Foo.constants
Foo.ancestors
Foo.includers
```

`constants`, `includers`, and `ancestors` return `Array(String)`, using an empty
array when no entries exist.

Subclass helpers preserve concrete generic arguments. For example,
`Parent(Int32).subclasses` can return `Child(Int32)`, and `all_subclasses`
only follows descendants of that specialization. Querying an uninstantiated
generic class such as `Parent` preserves subclass templates such as `Child(T)`.
Enumeration of file-private descendants remains unsupported: these queries must
construct native class values, and private type names may not be visible there.

`subclasses` and `all_subclasses` return `Meta::Type` wrappers. Wrappers
compare equal when they wrap the same class. Use `.type` to access the native
class for explicit comparisons; comparing a wrapper directly with a class returns
`false`.

```crystal
wrapped = Meta::Type.new(String)
wrapped.type == String # => true
```

### Arrays and grouped output

`methods`, `class_methods`, and `all_methods` return ordinary
`Array(Meta::AbstractMethod)` values. `methods` includes only the receiver's own
instance methods; `class_methods` includes only its own class methods.
`all_methods` also includes ancestor declarations, retaining overloads and
same-name definitions from different owners.

```crystal
method = Foo.methods.first
method.name
method.owner
ap! Foo.all_methods.map &.with_source
```

The printers build a display hash from the metadata without changing the return
value. Both awesome_print and the standard library's pretty printer show each
owner's methods together. Class methods use `"Foo.class"`; top-level methods use
`"Top-level"` while their records retain `owner: nil`. Source-decorated arrays
preserve these labels. `Array#inspect` and `to_s` keep their ordinary array form;
`pretty_print` provides the grouped view used by `pp!`.

Uninstantiated generic declarations use their bare names; concrete arguments
remain visible:

```crystal
TypedExample.methods.first.owner       # => "TypedExample"
TypedExample(Int32).methods.first.owner # => "TypedExample(Int32)"
```

Empty results are `[]`. Arrays cannot retain owners with no methods, so empty
owner groups are omitted from printed output and there is no `include_empty`
option. Sorting and filtering continue to use the original declaring type names.

```crystal
ap! Foo.methods
pp! Foo.class_methods
ap! Foo.all_methods
ap! methods
```

`Foo.all_methods` queries instance methods, like `Foo.new.all_methods`. Use
`Foo.class_methods` to query methods declared on the class object itself.

### Sorting

Pass `sort: true` to method queries to order the returned methods by name:

```crystal
ap! Foo.methods(sort: true)
ap! Foo.new.methods(sort: true)
ap! Foo.class_methods(sort: true)
ap! methods(sort: true)
ap! Foo.all_methods(sort: true)
ap! Foo.all_methods(sort: true, include_module: false) # Exclude modules, then sort each group.
ap! Foo.all_methods(sort: true).map &.with_source
```

Queries retain compiler order by default (`sort: false`). Sorting is stable:
same-name overloads keep their original relative order. Every query sorts
inside its owner groups; `all_methods` preserves the groups' inheritance order.
`meta_help` uses the same name-ordering option.

### Filtering

All method queries accept `name` as the optional first positional argument or as
a named argument. Every other parameter is keyword-only; `all_methods` places
`include_module : Bool = true` last.

```crystal
Foo.methods "hello"
Foo.class_methods /^build/, visibility: :public
Foo.all_methods /hello|goodbye/, include_module: true
Foo.all_methods(name: /hello|goodbye/, include_module: false)
```

All method queries accept the same filters:

```crystal
ap! Foo.methods(name: "hello")
ap! Foo.class_methods(name: /^build/, visibility: :public)
ap! Foo.methods(owner: Foo, name: "hello")
ap! Foo.all_methods(name: /^to_/, owner: /Enumerable/, sort: true)
ap! Foo.all_methods(name: /hello|goodbye/)
```

| Option | Meaning |
| --- | --- |
| `name: "text"` | Method name contains this literal substring, case-sensitive. |
| `name: /pattern/` | Method name matches the regex, preserving its options such as `/i`. |
| `owner: TypeName` | Exact declaring type for a class or module constant. |
| `owner: "TypeName"` | Exact declaring class or module name, including concrete generic arguments. |
| `owner: /pattern/` | Declaring class or module name matches the regex. |
| `visibility: :public` | Only methods with this visibility: `:public`, `:protected`, or `:private`. |

Omitting a filter or passing `nil` leaves that dimension unrestricted. Different
filters combine with AND. `class_methods` applies owner filters to the declaring
type name; the printer adds the display suffix: `Foo.class_methods(owner: Foo)` and
`Foo.class_methods(owner: "Foo")` select methods displayed under `"Foo.class"`.
Regex owner filters also match the name without `.class`. Name matching does not
search argument names, type expressions, defaults, or the rest of the signature. Use regex alternatives,
such as `/hello|goodbye/`, to match either name. Filter values can be runtime
variables.

Class and module constants, aliases, and variables holding these values are
accepted as owners. Generic declarations use their bare names, and concrete
types retain their arguments:

```crystal
TypedExample.methods(owner: TypedExample).first.owner
# => "TypedExample"
TypedExample(Int32).methods(owner: TypedExample(Int32)).first.owner
# => "TypedExample(Int32)"
TypedExample(Int32).methods(owner: TypedExample).empty? # => true
```

A bare generic constant selects the declaration group; it does not select all
specializations. Use an owner regex such as `/^TypedExample\(/` to select
specializations by name.

Filtering preserves owner order and retains all matching overloads. `sort: true`
sorts the remaining methods within each group. The same options work on instance
receivers and top-level `methods`; use `owner: "Top-level"` for the latter.
`include_module: false` still excludes mixins before filtering `all_methods`.

No matching methods or owners produce an empty array (`[]`).

### Complete example

For readable output, use `ap!` from the `awesome_print` dependency loaded by meta
or the standard library's `pp!`.
After `shards install`:

```crystal
require "meta"

class Foo
  def foo; end
end

module Baz
  def baz; end
end

class Bar < Foo
  include Baz
  def bar; end
end

ap! Bar.new.all_methods
ap! Bar.new.all_methods(owner: Baz) # Only the included module's methods.
```

![output.png](../output.png)
