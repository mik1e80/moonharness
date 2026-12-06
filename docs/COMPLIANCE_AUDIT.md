# MoonHarness 分发整改核查

## 历史发布

| 项目 | 已核查结果 |
| --- | --- |
| GitHub v0.1.0 Linux 包 | SHA-256 `3a297dbca279c7dc6637819e6274ef3ad7875f50f2bdf2c3cdef5f3678295dda`。实际清单缺少第三方许可文件，已撤下附件 `817306267`。 |
| GitHub v0.1.0 源码 ZIP | SHA-256 `00bee25254de80fbd543b259f3f65316cbcb77cdd4596947332a1d5351e1f4b5`。包内有项目 LICENSE，只包含源码及文档，已保留。 |
| 历史校验 | 原附件改名为 `SHA256SUMS-v0.1.0-historical.txt`。Release 页面已注明撤回及旧哈希，v0.1.0 Git 标签保留。 |
| Mooncakes v0.1.0 | 从注册表下载的 ZIP 为 53 项，SHA-256 `dae4fa506836e8ca59b25a3fc984eaefda1c298860323e79ed228aa6dc56c828`。包内有 LICENSE 和 THIRD_PARTY_NOTICES.md，未发现已编译二进制或库。现有源代码包保留。 |

已核对并撤下包含 Linux 可执行文件且缺少许可目录的 Actions 候选包。保留对应 CI 运行和测试报告。

| 已撤下的附件 ID | 下载包 SHA-256 |
| --- | --- |
| 15980636486 | `07fe95225b795b669c1dc7a0fe3270ae2bb1d5a7f7a3f06e745adaa56d91fb20` |
| 15980246625 | `547b4ad5d5e4192b6e587f7ac32e59d6a48fae1651e757e9fa8506fe065f81fb` |
| 15576977366 | `dacbe695e5acfc40b2a87f81f68d3f9f596be64b0ec7d77cf4e6014663ed77e5` |
| 15576914965 | `b028c71a05f9b6303b19db5486f782cfea8c0ca46bf01d40280e31e83c5f9ffd` |
| 15576278914 | `0060c3141f3c30310535dedc8788bd2f57b3a9ac76181b729eb0b62aeac4fa49` |
| 15487842069 | `a603ff9969cd50131a53537ff24b2112a3f410e6c333b01b142768ad095fa7c7` |
| 15487466314 | `cc85ced52ebe4cc121139cb1b67cce1de8e0dedffbe440cf40db529aec03d21d` |

[GitHub v0.1.0 Release](https://github.com/mik1e80/moonharness/releases/tag/v0.1.0) · [Mooncakes 0.1.0](https://mooncakes.io/docs/mik1e80/moonharness%400.1.0)

## 原文与二进制证据

- 评审引用的 Core NOTICE 提交为 `4edf8ae3d5e560ebe435b58ed9bf01db7328b219`。其 SHA-256 为 `a20a618afc132a32e340f567fc2fb4296cfbefda7284422b6085afcd394e478d`，与固定工具链提供的原文件一致。根 NOTICE 附带全文。
- Go 1.26.2 的完整 BSD-3-Clause 原文单独随附。Core NOTICE 也保留了 Go、V8、fdlibm、FreeBSD、Arm 和 Rich Felker 的声明。
- Native Runtime 采用官方镜像的固定许可证证据，实际构建使用的 runtime.c 哈希单独记录。组件来源和许可原文校验值见 [licenses/manifest.json](../licenses/manifest.json)。
- 发布门禁在 Linux 核查 ELF 架构、依赖共享库、搜索路径及符号线索，输出 BUILD_INFO.json 和 SPDX SBOM。随后解包检查实际分发内容及文件哈希。已验证缺少 LICENSE、Go 许可、Core NOTICE、第三方索引，修改原文和变更依赖均能触发门禁失败。
