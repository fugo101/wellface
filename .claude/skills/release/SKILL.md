---
name: release
description: Use only when the maintainer asks to release or cut a release. Never start a release on your own initiative.
---

# Release Wellface

1. **Preconditions.** Confirm the maintainer asked for this release in the current conversation. Check that `CIQ_DEV_KEY` is set and non-empty without displaying its value. Use `gh repo view fugo101/wellface --json viewerPermission --jq .viewerPermission` to check for `WRITE`, `MAINTAIN` or `ADMIN`. Set `GH_REPO=fugo101/wellface` in the environment for the `gh` commands below.

   **Done when** the request, the developer key in `CIQ_DEV_KEY` and the account's write access are confirmed.
2. **Find the release PR.** Run `gh pr list --label "autorelease: pending" --state open`. Stop if there is no match or more than one. Read the title to get the version, review the `CHANGELOG.md` diff and run `gh pr checks <n> --required`. Every changelog entry must be a change that ships in the PRG. For an entry that does not (a script, tool, workflow or doc change with a `feat`, `fix`, `perf` or `deps` type), add a section to the body of the merged PR it links to:

   ```
   BEGIN_COMMIT_OVERRIDE
   build(<scope>): <summary> (#<pr>)
   END_COMMIT_OVERRIDE
   ```

   release-please takes everything after the first `BEGIN_COMMIT_OVERRIDE` in a merged PR's body as that commit's message, with or without an end marker, and silently skips a commit whose message does not parse. So never write the marker in any PR body except as a complete block like the one above; in prose, say "a commit override".

   Then re-run the latest `Release Please` run on `main` (`gh run rerun <id>`) and read the release PR again. If no entry is left, release-please skips the release but leaves the PR open: close it and tell the maintainer there is nothing to release.

   **Done when** exactly one release PR is open, every changelog entry ships in the PRG, you know its version, and `Conventional PR title` and `Lint` pass.
3. **Merge and confirm the draft.** Run `gh pr merge <n> --squash`. Read its merge SHA with `gh pr view <n> --json mergeCommit --jq .mergeCommit.oid`. Run `gh run list --workflow release-please.yml --commit <sha>` until the run on that commit appears, then `gh run watch <id> --exit-status`. Check `gh release view v<version> --json isDraft,tagName,url`. Run `git fetch --tags` and compare `git rev-parse 'refs/tags/v<version>^{commit}'` with the merge SHA.

   **Done when** the workflow succeeded, the release is a draft, and the tag points at the squash merge commit.
4. **Build at the tag.** Create a fresh temporary directory and run `git worktree add --detach <tmp dir> v<version>`. From that worktree run `scripts/release.sh`. The main checkout's `bin/` can hold stale builds.

   **Done when** the clean detached worktree holds a signed PRG for every device in `manifest.xml`, `SHA256SUMS` and the license files under `bin/release/v<version>/`.
5. **Upload.** Run `gh release upload v<version> <worktree>/bin/release/v<version>/* --clobber`.

   **Done when** the upload succeeds and the draft lists every file from that folder.
6. **Write the notes.** Use [notes-template.md](notes-template.md). Rewrite the version's `CHANGELOG.md` section in plain words about what the wearer gets. Include screenshots when the face changed visibly. Use the devices in `manifest.xml` and the statuses in [CONTRIBUTING.md › Device support](../../../CONTRIBUTING.md#device-support) for the table. Link to repository files at `blob/v<version>/...`. Run `gh release edit v<version> --notes-file <file>`.

   **Done when** the draft has the wearer's changes, any needed screenshots, the device table, and the install, upgrade, uninstall and good-to-know sections.
7. **Verify the download.** In an empty temporary folder run `gh release download v<version>`. Run `shasum -a 256 -c SHA256SUMS` there and compare the downloaded `SHA256SUMS` with the local file using `cmp`.

   **Done when** every checksum passes and both checksum files match byte for byte.
8. **Publish.** Run `gh release edit v<version> --draft=false --latest`. Remove the temporary worktree with `git worktree remove <worktree>` and report the release URL.

   **Done when** the release is public and marked latest, the worktree is removed, and the maintainer has the URL.

If a step fails after the merge, keep the release as a draft. Never move or reuse a tag. If the fix needs a code change, delete the draft and its tag with `gh release delete v<version> --cleanup-tag` and ship the fix as the next version through a new release PR.

The Connect IQ Store is outside this workflow. Build Store betas manually with `scripts/package-store.sh` only when the maintainer asks. The public Store listing comes later.
