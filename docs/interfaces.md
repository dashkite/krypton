# Krypton Interfaces

This document defines the architectural boundaries for `@dashkite/krypton`.
For function signatures and usage examples, consult [Reference](reference.md) and the package [README](../README.md).

## Public Interface

The public interface exposes browser-targeted page and view lifecycle stages through the root `@dashkite/krypton` entry point (`src/index.coffee`) and wildcard subpath exports (`@dashkite/krypton/*`).
Callers at this boundary are untrusted.
Public entry points MUST validate preconditions on navigation contexts, event names, and callback handlers, failing fast on contract violations.
View rendering callbacks supplied to `Krypton.page` act as external extension functions whose returned markup or DOM structures constitute untrusted external outputs that MUST be validated at the rendering boundary.

- **Core Package Entry Point (`@dashkite/krypton`, `src/index.coffee`)**: Exports `Krypton` as both the default export and a named export, alongside named `Page` and `View` helper objects:
  - [`Krypton.page`](reference.md#kryptonpage): Wraps a caller-provided `render` function and returns a navigation pipeline stage that resolves `page` and `view` records from `{ data, url, bindings }` and enriches the pipeline context.
  - [`Krypton.show`](reference.md#kryptonshow): Reconciles the rendered output into `document.body`, snapshots the active view HTML via `View.selector`, and marks `view.initialized` as `true`.
  - [`Krypton.event`](reference.md#kryptonevent): Registers a one-time delegated document event listener scoped within the active view selector prior to view initialization, capturing events across Light DOM and Shadow DOM boundaries.
  - [`Krypton.success`](reference.md#kryptonsuccess--kryptonfailure): Specializes `Krypton.event` for `"success"` events emitted within the active view container.
  - [`Krypton.failure`](reference.md#kryptonsuccess--kryptonfailure): Specializes `Krypton.event` for `"failure"` events emitted within the active view container.
  - [`Krypton.dispose`](reference.md#kryptondispose): Hides an uninitialized view container element and removes the disposed view record from its parent page state.
  - `Page`: Re-exports the page registry helper module (`@dashkite/krypton/helpers/page`).
  - `View`: Re-exports the view state and selector helper module (`@dashkite/krypton/helpers/view`).
- **Page Helper Subpath (`@dashkite/krypton/helpers/page`, `src/helpers/page.coffee`)**: Default-exports `Page` for managing registered single-page application pages:
  - `Page.list`: Live array of managed page state objects.
  - `Page.create`: Instantiates and registers a `{ name, active: false, views: [] }` page record.
  - `Page.find`: Looks up an existing page record in `Page.list` by `name`.
  - `Page.get`: Retrieves an existing page record by `name` or creates one when absent.
  - `Page.remove`: Removes a `view` entry from `page.views` and returns `page`.
- **View Helper Subpath (`@dashkite/krypton/helpers/view`, `src/helpers/view.coffee`)**: Default-exports `View` for managing per-target view records within a page:
  - `View.create`: Appends a `{ active: false, initialized: false, target }` view record to `page.views`.
  - `View.find`: Finds an existing view record inside `page.views` matching `target`.
  - `View.get`: Retrieves an existing view record for `(page, target)` or creates one when absent.
  - `View.selector`: Formats an escaped `[data-target='...']` CSS attribute selector for a view record, escaping single quotes and backslashes.

## Internal Interfaces

Internal interfaces govern cross-module collaboration between the `Krypton` pipeline coordinator and its helper modules when invoked from within the package.
Callers across these internal boundaries are trusted.
Internal calls operate on contract trust once boundary preconditions have been satisfied and MUST NOT duplicate defensive runtime guards.

- **Pipeline-to-Helper Delegation (`src/index.coffee` to `src/helpers/page.coffee` and `src/helpers/view.coffee`)**:
  - `Page` (`src/helpers/page.coffee`): Consumed directly by `Krypton.page` (`Page.get`, `Page.list`) and `Krypton.dispose` (`Page.remove`) assuming pre-validated page names and page-view associations.
  - `View` (`src/helpers/view.coffee`): Consumed directly by `Krypton.page` (`View.get`), `Krypton.show` (`View.selector`), `Krypton.event` (`View.selector`), and `Krypton.dispose` (`View.selector`) assuming canonical page records and target strings.

## Boundary Evolution

Boundaries remain fluid during active development.
Developers and agents MAY promote or demote boundaries provided they update the Contract Triad in lockstep:
1. Update Code: Add precondition validation when promoting an internal helper to a public boundary, or remove redundant defensive guards when demoting a public export to an internal module.
2. Update Tests: Add or revise boundary precondition rejection tests and postcondition assertions in the corresponding test suite while keeping `test/index.coffee` focused on suite coordination.
3. Update Documentation: Synchronize both `docs/interfaces.md` and `docs/reference.md` with the updated boundary surface.
