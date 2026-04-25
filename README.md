# shared-actions

Reusable GitHub Actions for gary-quinn repos.

## changelog

Generates [Keep a Changelog](https://keepachangelog.com/) entries from merged PRs between two git tags.

### Features

- Extracts PR numbers from both merge commits and squash commits
- Categorizes by conventional commit prefix (`feat:`, `fix:`, `refactor:`, etc.) and PR labels
- Supports scoped commits (`feat(shared):`, `fix(ios):`)
- Handles first release (no previous tag) gracefully
- Falls back to raw commit subjects when no PRs are found
- Filters out automated docs PRs

### Usage

```yaml
- uses: gary-quinn/shared-actions/changelog@v1
  with:
    prev_tag: ${{ steps.meta.outputs.prev_tag }}
    current_tag: ${{ needs.publish.outputs.tag }}

# Then use the output
- name: Update CHANGELOG.md
  run: |
    ENTRIES=$(cat ${{ steps.changelog.outputs.entries_file }})
    # ... insert into CHANGELOG.md
```

### Inputs

| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `prev_tag` | No | `""` | Previous release tag. Empty = first release (uses repo root). |
| `current_tag` | Yes | - | Current release tag. |
| `github_token` | No | `${{ github.token }}` | Token for fetching PR metadata. |

### Outputs

| Output | Description |
|--------|-------------|
| `entries` | Changelog entries as markdown string. |
| `entries_file` | Path to file containing the entries. |

## typography-check

Fails CI if forbidden Unicode typography characters appear in tracked files.
Safety net for the local pre-commit hook in `.githooks/pre-commit`.

### Forbidden characters

em-dash (U+2014), en-dash (U+2013), single curly quotes (U+2018, U+2019),
double curly quotes (U+201C, U+201D), ellipsis (U+2026), NBSP (U+00A0).

### Usage

```yaml
jobs:
  typography:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v6
      - uses: gary-quinn/shared-actions/typography-check@v1
```

With extra excludes:

```yaml
      - uses: gary-quinn/shared-actions/typography-check@v1
        with:
          extra_excludes: |
            :(glob,exclude)docs/quotes/**
            :(glob,exclude)**/*.golden
```

### Bypass

- **Per-line:** append `typo-ok` anywhere on the offending line. The pragma is
  matched against content only (`file:line:` prefix is stripped first), so a
  filename cannot smuggle a bypass.
- **Path-level:** `**/testdata/**` and `**/*.fixture.*` are excluded by default.
  Extend via `extra_excludes`.

### Inputs

| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `extra_excludes` | No | `""` | Additional git pathspecs to exclude, one per line. |
