# Release history and checklist

## v0.1.0 published

- [GitHub Release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.0) includes the Linux x86-64 binary, module source archive and SHA-256 checksums.
- [Mooncakes package](https://mooncakes.io/docs/mik1e80/moonharness%400.1.0) is public. A separate MoonBit project downloaded version 0.1.0, imported it and ran a configuration and dependency planning smoke check.
- Both publications use tag v0.1.0 (fd48a3b). [Linux CI](https://github.com/mik1e80/moonharness/actions/runs/46644603790) passed for that commit.

## v0.2.0 candidate

The module manifest and Linux candidate carry version `0.2.0`. GitHub Actions builds an optimized binary, runs the dynamic-port three-service scenario, checks the extracted Mooncakes module and archives the binary, source zip and SHA-256 checksums. The candidate lives on `codex/moonharness-v0.2-reliability`.

To publish to Mooncakes, check out the verified candidate commit and run `moon whoami` to confirm `mik1e80`. Use `moon publish --dry-run` to validate with the registry and `moon publish` when ready. After publication, verify the exact version with `moon add mik1e80/moonharness@0.2.0` in a separate project and import `mik1e80/moonharness`.

## Checklist for future releases

Use the tagged commit as the source of truth when publishing. The verification workflow is deliberately scoped to configuration, scheduling, runtime and I/O checks.

1. Verify the Linux workflow passes for the candidate commit.
2. Build the optimized CLI with moon build --target native --release cmd/moonharness.
3. Run moon package and check that the archive contains the README, license, public interfaces and Linux native stub. Run moon publish --dry-run to check Mooncakes packaging.
4. Use CHANGELOG.md for release notes. Include the Linux setsid prerequisite and the process-group boundary.
5. Publish from an account authorized for the mik1e80 namespace. Record the GitHub release URL and Mooncakes package URL once those services confirm publication.

Successful main-branch CI packages the optimized Linux executable and the Mooncakes source archive in the moonharness-linux-x86_64-candidate artifact. GitHub Release and Mooncakes each have a separate publication step.
