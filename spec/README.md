Install dependencies with `shards install`, then run the full suite with
`crystal spec`, or an individual file with
`crystal spec spec/subclasses_spec.cr`.

CI runs the suite on the minimum supported Crystal version, `1.16.3`, and the
latest stable release. Formatting is checked only on the latest release to avoid
requiring identical formatter output across compiler versions. The suite also
uses meta's `awesome_print` dependency, installed before testing in CI.

The regression tests for the six fixes are:

| Behavior | Spec |
| --- | --- |
| `false` and `nil` defaults at all three method entry points | [default_values_spec.cr](default_values_spec.cr) |
| Generic subclass identities and branch isolation | [subclasses_spec.cr](subclasses_spec.cr) |
| Method arguments, blocks, visibility, free variables, and overloads | [method_signatures_spec.cr](method_signatures_spec.cr) |
| Empty metadata and method arrays | [empty_collections_spec.cr](empty_collections_spec.cr) |
| Root termination and concrete generic superclass chains | [superclasses_spec.cr](superclasses_spec.cr) |
| Symmetric equality and consistent Set/Hash keys | [type_equality_spec.cr](type_equality_spec.cr) |

`method_signatures_spec.cr` checks yield, untyped `&`, named
blocks, and typed unnamed blocks, including their metadata and printed signatures.
`method_groups_spec.cr` checks ordinary Array return values for instance, class,
module, struct, generic, and top-level queries, plus grouped printing through
`format` and `ap!`, including raw output. Empty arrays are checked in
`empty_collections_spec.cr` and `method_ordering_spec.cr`.
`method_array_printing_spec.cr` checks same-name declarations from different
owners, standard-library pretty printing, source-decorated and mixed method
arrays, colors, raw fields, nested containers, streamed output, and unchanged
ordinary/union array rendering. The source-map shorthand is exercised directly.
It also checks the awesome_print 0.4.2 fixes with real method/source arrays in
union hashes, recursive hash aliases, and hash keys that temporarily disable
multiline mode. Assertions avoid full layout and source-path snapshots.
Generic declaration names omit their placeholder parameters, while concrete,
numeric and variadic arguments remain visible. Group names and method owners
are checked together, including private generic declarations and symbolic
ancestor arguments. Class method groups add `.class` while metadata and owner
filters retain the declaring type name; merged instance and class groups remain
distinct. Method annotations continue to retain declared parameters.
`method_filters_spec.cr` checks the shared name, owner, and visibility
options through every entry point. It checks positional and named `name` values,
parenthesis-free regex calls, and keyword-only options with `include_module` last.
It covers literal substrings, regex options,
combined conditions, generic and top-level groups, module exclusion, retained
overloads, stable ordering, independent query results, and filtered source/raw
printing through `format` and `ap!`. Private-type filters are covered in
`private_types_spec.cr`.
`owner_constants_spec.cr` checks class, module, struct, alias, and variable
owner filters, bare generic declaration names, concrete and numeric generic
arguments, exact matching, and empty results. Private owner values returned
from another file are checked in `private_types_spec.cr`.
`all_methods_spec.cr` covers owner grouping for class objects and instances,
including namespaced generic types, overrides, mixins, and module exclusion.
Comparable regressions cover the historical Number, String, Array, Tuple, and
Enum fallback cases, other standard-library comparable types, and a custom
generic comparable. They verify actual owner metadata and plain, colored, raw,
and streamed output without pinning complete standard-library method lists.
`instance_vars_spec.cr` covers inherited fields, structs, and empty
objects. `value_objects_spec.cr` checks formatting and constructor defaults.
`signature_parts_spec.cr` checks that shared signature assembly distinguishes
metadata roles while preserving type and default source fragments verbatim.
`quoted_argument_names_spec.cr` covers external names containing spaces, quotes,
backslashes, and line breaks, preserving raw names while rendering valid signatures
through plain, colored, grouped, source-decorated, and streamed output.
`awesome_print_spec.cr` uses reflected methods, arguments, and types to check
signature preservation with colors enabled or disabled, visibility and abstract
prefix colors, argument aliases, splats, blocks, and `forall`. Type and default
fragments are checked against awesome_print's public highlighter, including
symbol and escaped string defaults. Type colors match native classes, and raw
mode expands metadata fields.
Printing integration tests capture `ap!` output with `io: buffer`, without changing
the global output. The `meta_help` tests still capture the global output because
that helper does not accept an IO argument.
Canonical signature comparisons use `width: nil` to keep them independent of
automatic wrapping. `signature_layout_spec.cr` uses real reflected methods to
check the default width, exact fit boundaries, colors, intact type and default
fragments, splats, blocks, `forall`, nested prefixes, source-location groups,
disabled wrapping, raw output, and consistency with streamed `ap!` output.
`all_methods` owner groups, mixed arrays, and nested hashes exercise abstract
metadata collections and consistency between `AwesomePrint.format` and `ap!`
without snapshotting layouts or source paths.
Real metadata also exercises collection limits, nested indentation, raw field
limits, and recursive containers through both output paths. Inspector state is
checked after rendering so repeated calls remain independent.
`abstract_methods_spec.cr` checks abstract declarations, visibility, concrete
overrides, and abstract methods from modules and superclass owner groups.
`source_locations_spec.cr` checks that reported file and line locations point
to the fixture declarations, without hardcoding absolute paths or line numbers.
`source_display_spec.cr` checks opt-in source display, missing locations, overrides,
mixins, pure text and colors, raw unwrapping, and grouped `format`/`ap!` output.
`method_owners_spec.cr` checks owner names for class and instance queries, class
methods, modules, overrides, generic ancestors and mixins, templates, and
ownerless top-level declarations. Private-type owner names are checked in
`private_types_spec.cr` alongside the existing scope regressions.
`class_method_flags_spec.cr` distinguishes instance, class, module, generic, and
top-level method records, including same-name declarations and private methods.
The existing private-type tests also check class methods across file boundaries.
`method_ordering_spec.cr` checks opt-in name sorting, default compiler order,
stable overload ordering, owner group order and module filtering, empty results,
and source-decorated streamed output. Private-type sorting is checked in
`private_types_spec.cr`.
`private_types_spec.cr` queries file-private types declared in a separate fixture,
including a private class sharing its name with a public class, private generic
arguments, private structs, and private mixins of both public and private receivers.
It checks method metadata and ancestor grouping with modules included or excluded;
native class values returned by subclass queries are not covered by this fix.
`help_spec.cr` checks the private help entry point, receiver groups, supported
signatures, and exclusion of unrelated methods. It captures awesome_print output
and ignores ANSI colors without snapshotting formatting or source locations.
`loading_spec.cr` launches isolated compiler processes to check disabled and
enabled preloading, release skipping, and rejection of explicit release requires.
Relative entry file requires are checked with a local checkout outside the
compiler's search path, and are still rejected in release mode.
It also runs a real macro `run` program to verify that development preloading
does not break the compiler's release-mode macro helpers. Dependency fixtures
cover normal shard installation and a shared search path containing only a meta
symlink, with awesome_print installed inside the linked checkout. They check
consumer precedence in all three bare-require layouts, default compiler paths,
missing dependencies, and propagation of errors from the consumer's copy. The
shared directory includes spaces to exercise path handling. It uses
`CRYSTAL_SPEC_COMPILER_BIN` supplied by the spec runner, with `crystal` on `PATH`
as a fallback. Child processes clear inherited preload options and toggles so
the loading tests are independent of personal shell configuration.

Use types defined in the specs for precise assertions. Check only their relevant
members when the compiler can add generated methods. Standard-library smoke
tests should check required capabilities without listing complete method sets
or extensions injected by Spec and Colorize.

Sort sibling subclasses, constants, and includers when their enumeration order
is not part of the contract. Keep ordering checks for superclass chains and
ancestor precedence. Reserve exact signature strings for small, explicit fixture
methods and value objects. Each spec file should run independently.
