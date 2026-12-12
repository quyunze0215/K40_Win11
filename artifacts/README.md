# 产物说明

本目录只放**清单**，二进制镜像不进 git（单仓 100 MB 上限 + 频繁重建）。三种获取方式：

1. **Release `uefi-images`**：CI 自动打包的 `alioth-uefi-images.zip`，含全部 alioth 镜像与 `SHA256SUMS.txt`
2. **上游 raw**：
   ```
   bash scripts/fetch-artifacts.sh
   ```
3. **自己构建**：上游 `Alioth-Engineering/` + `tools/build-acpi-hid-*.sh`（需要 Mu-Silicium 源码与 clang/lld）

校验：

```
sha256sum -c SHA256SUMS.txt
```
