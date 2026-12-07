# License materials

MoonHarness original code uses Apache-2.0. Native binaries can contain compiled MoonBit Core, MoonBit Async, Native Runtime and code adapted from third-party projects. The complete license texts and notices accompany the executable. [Third-party index](../THIRD_PARTY_NOTICES.md) · [Audited inventory](../licenses/manifest.json)

The release workflow compares the installed Core license and NOTICE, the official toolchain credits and the resolved Async license against the bundled originals. The Core NOTICE includes the applicable Go, V8, fdlibm, FreeBSD, Arm and Rich Felker attributions. The Native Runtime mirror is used for license evidence. Its commit is independent of the compiler snapshot, whose installed runtime source hash is recorded in BUILD_INFO.json.

The pinned Linux build uses the host GCC driver. The distribution includes the GCC runtime terms, MoonBit toolchain credits and musl attribution. Dynamic libraries recorded by ELF inspection and the util-linux setsid executable are host requirements. The workflow does not package system libraries or compiler executables.

Symbol names recorded by the build corroborate provenance when available. The toolchain, source notices and link inspection also matter because optimized binaries can omit names. Update the inventory and its evidence whenever the toolchain, module dependencies, C stubs or target platform change.
