# License materials

MoonHarness original code uses Apache-2.0. Native binaries can contain compiled MoonBit Core, MoonBit Async, Native Runtime and code adapted from third-party projects. The complete license texts and notices accompany the executable. [Third-party index](../THIRD_PARTY_NOTICES.md) · [Audited inventory](../licenses/manifest.json)

The release workflow compares the installed Core license and NOTICE, the official toolchain credits and the resolved Async license against the bundled originals. The Core NOTICE includes the applicable Go, V8, fdlibm, FreeBSD, Arm and Rich Felker attributions. The Native Runtime mirror is used for license evidence. Its commit is independent of the compiler snapshot, whose installed runtime source hash is recorded in BUILD_INFO.json.

The release gate checks the exact file `lib/runtime/runtime.c` from the MoonBit toolchain containing `moonc v1.0.0-rc1+3c0520448` before packaging. Its SHA-256 is `be462b73946e28981ce792a0b214fef7cdd74847f89f0f86d990f677038ec693`. This matches `runtime_source_sha256` in BUILD_INFO.json from the [v0.1.4 Linux archive](https://github.com/mik1e80/moonharness/releases/download/v0.1.4/moonharness-v0.1.4-linux-x86_64.tar.gz). The file digest identifies the installed source bytes. The compiler's internal source checkout is unverified. Review the source and license evidence before changing this pin.

The pinned Linux build uses the host GCC driver. The distribution includes the GCC runtime terms, MoonBit toolchain credits and musl attribution. Dynamic libraries recorded by ELF inspection and the util-linux setsid executable are host requirements. The workflow does not package system libraries or compiler executables.

Symbol names recorded by the build corroborate provenance when available. The toolchain, source notices and link inspection also matter because optimized binaries can omit names. Update the inventory and its evidence whenever the toolchain, module dependencies, C stubs or target platform change.

The release verifier pins the reviewed inventory, root NOTICE and attribution index, including both supported Git line endings for the index. Review changes against upstream originals before updating these pins in scripts/release.mbtx. The module must declare Apache-2.0 for MoonHarness source. Third-party works retain their own terms. The SPDX file entry includes SHA1 for interoperability and SHA256 for verification. Public archive checks continue to use SHA256.
