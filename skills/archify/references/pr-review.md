# PR review authoring (offline build)

Use this reference when the user asks to explain or visualize a pull request, a
branch change or a `git diff`. Everything runs on the local checkout and local
git history. This offline build never calls `gh`, `glab`, GitHub or GitLab, and
it cannot attach diagrams to a remote pull request.

The code is the authority; the diagrams show what changed, where, and with what
neighbours. They never grade the change.

## 1. Read the real change

Run preflight against a checkout that already contains the refs you need.
Preflight resolves the merge-base and head, counts changed files and lines,
classifies paths, and returns `materiality` and `policy`.

```sh
node bin/archify.mjs pr preflight --repo-root <repo> --base <base-ref> --head <head-ref> --init <pack-dir> --json
```

Omit `--init` for a read-only check. With `--init`, fill in the generated
manifest's title and views before building. Inspect the changed hunks with:

```sh
git diff --find-renames <baseSha> <headSha>
```

Preflight and build read committed local objects only; they never fetch or
mutate the checkout.

## 2. Slice by dependency (change stacks)

Order the views the way the change propagates, and draw only the layers the PR
actually touches:

1. **Storage shape** — `erd` when migrations, tables, columns, keys or indexes
   change. Mark a retyped column with `change: "modified"` and `previousType`.
2. **Boundaries and state** — `lifecycle` for state machines and transitions,
   `architecture` for new or retired services, stores, queues and their
   relationships, `workflow` for a changed decision path.
3. **Interaction and payloads** — `sequence` for a changed call order or a new
   hop, `dataflow` for a changed transformation path. Put the request or event
   body on `messages[].payload` / `flows[].payload` (`summary`, `contentType`,
   `before`, `after` or `sample`); the Viewer diffs before/after in the Semantic
   Passport and the SVG never carries it.

A one-table migration is one `erd` view. A new service with a new call is an
`architecture` view plus a `sequence` view. Do not pad a pack with a view whose
only content is `unchanged`.

## 3. Merged superset with one hop of context

Each view is a single diagram that contains both sides of the change:

- Author the union of before and after. Keep every element at its authored
  position; the renderer draws `change: "removed"` elements as ghosts in place
  and never re-layouts around them.
- Mark each element once with `change`: `added`, `modified`, `removed`. Leave
  `unchanged` for the neighbours that make the change readable — the direct
  caller, the store it writes, the state it leaves — and stop there (one hop).
  Omit `change` entirely on an ordinary diagram; the legend only appears when at
  least one element carries a change state.
- Set `emphasis: true` on the one or two elements the reviewer must find first.
  It thickens stroke and label weight; it is not a severity. Do not stack it on
  changed elements: the change colour, border and badge already lead the eye,
  so emphasise an unchanged element only when the review hinges on it.
- Once any element carries a change state, colour means change. Unchanged
  nodes and edges turn neutral, changed nodes take the change colour as border
  and tint, node-type swatches leave the legend (the node icons still name the
  type) and line-type swatches keep only their dash and weight. A security
  node or edge therefore loses its rose colour cue in a change-marked diagram:
  name the trust boundary in a label or a `security-group` boundary when it
  matters to the review. `removed` draws as a fine rose dotted line, distinct
  from the security dash.
- Keep the overview small enough to read at a review column width. When one
  branch needs more than that, give it its own view with `"collapsed": true` so
  the Markdown folds it into `<details>`, and keep the overview's nodes to the
  change plus their one-hop neighbours. A diagram where every edge crosses
  another is not evidence; split it.
- `change` and `emphasis` are accepted on architecture components, boundaries
  and connections; workflow lanes, groups, nodes and edges; sequence
  participants, segments and messages; dataflow nodes and flows; lifecycle
  states and transitions; ERD entities, attributes and relationships; class
  types, attributes, methods and relationships; tree nodes; timeline lanes and
  events; and waterfall spans (`previousType` is also accepted on changed ERD
  and class attributes). Diagrams without these keys validate and render
  exactly as before.

## 4. Choose the route

| Situation | Route |
| --- | --- |
| Explain what a PR changes across one or several diagram types | Inline `change` marks on merged-superset candidates, then `archify pr build` for a multi-view pack with Markdown and dual-theme SVGs. |
| Audit two complete architecture snapshots (base and head), including a count of every moved, added or removed component | `archify compare architecture <base.json> <head.json> --json` for its Before / Delta / After report. Author the snapshots as full architecture diagrams without `change` keys. |
| Both | Run `compare` for the audit numbers, cite the counts in the manifest `stats`, and draw the inline-change views for the reader. |

`compare` needs two full snapshots and only covers `architecture`; inline
marks need one candidate per view and cover ten diagram types. Neither route
emits a risk opinion.

## 5. Command loop

```sh
# each view: validate, deliver, check and browser-check one change-marked candidate
node bin/archify.mjs finalize <type> <view.json> <view.html> --repo-root <repo> --quality showcase --json

# optional single-view export for a comment or another forge
node bin/archify.mjs export-svg <type> <view.json> <out/view> --theme both --json

# local pack: validate and build Markdown + SVGs
node bin/archify.mjs pr validate <pr-pack.json> --repo-root <repo> --json
node bin/archify.mjs pr build <pr-pack.json> --out-dir <out> --repo-root <repo> --json
```

`pr attach` is not available in the offline build. Hand the built Markdown and
SVG files to the user; they can upload or paste them with whatever tool they
already use.
