# file_picker_ohos（vendor）

- 来源：https://gitcode.com/openharmony-sig/fluttertpc_file_picker
- 分支 / 提交：`br_v10.3.8_ohos` / `98af21560ef18e2bc428389e07c12ab7c17b98fb`
- 包版本：10.3.8
- 许可：Apache-2.0，见随包的 `LICENSE`

## 本地改动

`ohos/src/main/ets/components/plugin/FileUtils.ets` 的 `openFileStream`：

- 缓存文件不再使用 URI 里的百分号编码文件名，改为「时间戳_随机数.扩展名」。
- 原因：中文文件名在 URI 里一个汉字占 9 字节，约 28 个汉字就会超过单级文件名
  255 字节上限，选文件时复制缓存失败，导入拿到的是空 path。

## 同步方式

从上游同一个 ref 重新导出源码（排除 `.git`、`example`、`test`、`oh_modules`、`build`），
再重新套用上面的改动。
