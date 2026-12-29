# Releasing DigitPad

Update the dependency version in the README, review the changes, and push them to `main`. Wait for both jobs in the Tests workflow to pass. The Intel job checks concurrency and builds for iOS. The Xcode 27 job builds the example, tests in Swift 6 mode on the iOS simulator, and builds all supported platforms.

If a runner times out before starting, re-run the failed jobs in the original push run. The check below only considers push runs.

Run the following from the repository root with the intended release commit checked out. Set `version` to the new Swift package version. The tag points to the tested commit even if `main` advances.

```sh
(
  set -eu
  version=0.2.2
  sha=$(git rev-parse HEAD)
  result=$(gh run list --workflow test.yml --branch main --event push --commit "$sha" \
    --limit 1 --json conclusion --jq '.[0].conclusion')
  if [ "$result" != success ]; then
    echo "Tests have not passed for $sha" >&2
    exit 1
  fi
  git tag "$version" "$sha"
  git push origin "refs/tags/$version"
)
```

Resolve the published tag in a fresh Swift package and build the README examples. Confirm that `Package.resolved` records the tested revision. Publish the GitHub release from the existing tag with the user-facing changes and verification results.
