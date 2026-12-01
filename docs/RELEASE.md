# v0.1.0 release preparation

Use the tagged commit as the source of truth when publishing. The verification workflow is deliberately scoped to configuration, scheduling, runtime and I/O checks.

1. Verify the Linux workflow passes for the candidate commit.
2. Build the optimized CLI with moon build --target native --release cmd/moonharness.
3. Run moon package and check that the archive contains the README, license, public interfaces and Linux native stub. Run moon publish --dry-run to check Mooncakes packaging.
4. Use CHANGELOG.md for release notes. Include the Linux setsid prerequisite and the process-group boundary.
5. Publish from an account authorized for the mik1e80 namespace. Record the GitHub release URL and Mooncakes package URL once those services confirm publication.

Successful main-branch CI packages the optimized Linux executable and the Mooncakes source archive in the moonharness-linux-x86_64-candidate artifact. GitHub Release and Mooncakes each have a separate publication step.
