# What is left before 1.0

The current release is [flang {{выпуск.версия}}](releases.html).
The criteria below describe the work required for 1.0.
They do not set a release date.

The [timeline](https://github.com/orgs/digitable-lol/projects/6/views/2) shows provisional dates. The
[proof checklist](https://github.com/orgs/digitable-lol/projects/6/views/3) tracks the comparison of the Joyal and Rezk
models. The [examples](categories.html) distinguish checks performed
by flang from proofs checked by Lean.

## Seven conditions

| Area | Acceptance criterion |
| --- | --- |
| Reproducible builds | Generating the compiler from the same sources twice must produce identical output. |
| Build time | A full compiler regeneration should take less than one hour. |
| Proof checking | Inference rules must be justified in the formal model. Independent replay must cover the required proof records. |
| Type checking | Close known type errors in accepted programs and add regression tests for them. |
| Compatibility | Document changes to stable diagnostic codes and proof record formats. Scripts must not depend on message wording. |
| Dependencies | A build must reproduce the selected module contents. The lock file records content but does not authenticate authors. |
| Generated C | Check that translated functions preserve the semantics of the flang source. Source proofs alone do not verify generated code. |

## Release plan

A release candidate requires a stable syntax, signed release archives and
the agreed coverage for proof checking and C translation. The final release
incorporates fixes from candidate testing.

See [Compatibility](stability.html) for versioning,
[Modules and packages](packages.html) for reproducible imports and
[Proof checking](trust.html) for independent verification.

## What we decided not to do

- **No closures.** Capturing the environment breaks the termination proof and
  the direct generation of C, Go and Rust code. Function values exist. A body
  written directly inside a built-in form (`отобразить … как х → …`) sees the
  parameters of its function; it cannot be passed as a value.
- **No two versions of one library in one program.**
- **No package registry and no install command.** A module is named by its
  address.
- **Code is kept in files.** From storing code in a database only content
  addressing is taken.

## Details

The commands, thresholds and state of each condition are collected on the page
[For language developers](contributing.html).
