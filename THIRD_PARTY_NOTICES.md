# Third-party notices

MoonHarness source is licensed under [Apache-2.0](LICENSE). The Linux executable incorporates code from the MoonBit toolchain and its dependencies. The complete notices and license texts ship with the executable.

| Component | Evidence and original text |
| --- | --- |
| MoonBit Core | [Apache-2.0](licenses/moonbit-core/LICENSE) and [complete Core NOTICE](licenses/moonbit-core/NOTICE) from the audited toolchain |
| MoonBit Async 0.22.1 | [Apache-2.0](licenses/moonbit-async/LICENSE) from the resolved package |
| MoonBit Native Runtime | [Apache-2.0](licenses/moonbit-native-runtime/LICENSE) and [musl copyright terms](licenses/musl/COPYRIGHT) |
| Go | [Complete BSD-3-Clause license from Go 1.26.2](licenses/go/LICENSE) |
| V8, fdlibm, FreeBSD, Arm and Rich Felker | Full component-specific notices in [Core NOTICE](licenses/moonbit-core/NOTICE) |
| simdutf | MIT terms in the official [toolchain credits](licenses/moonbit-toolchain/CREDITS.md) |
| GCC runtime support | [GPLv3](licenses/gcc-runtime/COPYING3) with the [GCC Runtime Library Exception](licenses/gcc-runtime/COPYING.RUNTIME) |

The Linux target uses the host's shared libraries and util-linux `setsid`. The release archive includes neither those libraries nor `setsid`. The [component manifest](licenses/manifest.json) records the release scope, evidence, obligations and hashes of the license texts.

The checked-in proposal PDF embeds Noto Sans CJK SC 2.004 subsets under [SIL OFL 1.1](licenses/noto-cjk/OFL.txt). See [proposal build provenance](docs/PROPOSAL_PROVENANCE.md). The font is a document asset only, not code linked into the CLI.
