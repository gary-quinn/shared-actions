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
| `current_tag` | Yes | — | Current release tag. |
| `github_token` | No | `${{ github.token }}` | Token for fetching PR metadata. |

### Outputs

| Output | Description |
|--------|-------------|
| `entries` | Changelog entries as markdown string. |
| `entries_file` | Path to file containing the entries. |
