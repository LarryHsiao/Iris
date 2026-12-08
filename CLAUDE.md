# Iris

## Feature buckets

Feature ideas and buckets are tracked on GitHub Issues:
https://github.com/LarryHsiao/Iris/issues (label: `enhancement`).

Use `gh issue list --label enhancement` (or `rtk gh issue list`) to see
current items, and `gh issue create --label enhancement ...` to add new
ones.

## Publishing

**The Flutter app is released by pushing a `vX.Y.Z` tag.** The TeamCity jobs
are live: a tag that matches `pubspec.yaml` publishes for real, with no dry run
in between. Follow `docs/releasing.md`. Do not run `gh release create`, upload
artifacts or edit `appcast.xml` by hand: the release scripts check what they
publish, and every installed app trusts the result.

Push a tag, or run a release script without `--dry-run`, only when the user asks
for a release.

**Do not use `/publish-macos` for new releases.** It builds the Swift app under
`Iris/`, which the Flutter app replaces, and the `v` tag it makes would start the
Flutter jobs.
