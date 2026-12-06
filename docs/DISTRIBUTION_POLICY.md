# Distribution policy

- Publish Linux x86-64 binaries only as the complete audited tarball produced by the release workflow. The archive includes the executable, LICENSE, NOTICE, THIRD_PARTY_NOTICES.md, the license directory, build evidence and SPDX SBOM.
- Distribute the source ZIP only after verifying the license files inside that ZIP. Distribute SHA256SUMS alongside both archives and check it again after downloading public assets.
- Stop packaging when a dependency, toolkit file, dynamic library or archive component fails the inventory check. Record the upstream source and ship the complete original text before resuming distribution.
- Keep existing version tags and preserve superseded digests as audit evidence. Publish remediation under a fresh version, with a notice on the older release page.
- Mooncakes publishes the source module. Validate and publish from the exact reviewed commit under an account authorized for the namespace.
