# 模型服务商品牌图标

图标来源：[@lobehub/icons-static-svg](https://github.com/lobehub/lobe-icons) `1.107.0`，MIT License（许可证文本见 `THIRD_PARTY_LICENSE`）。

品牌图形版权归各品牌方所有，此处仅用于标识对应的模型服务商，不表示任何合作或背书。

## 文件说明

- 文件名按服务商或品牌命名，一个品牌只保留一个文件，多个服务商复用同一图形（例如 `gemini.svg` 同时用于 `google`、`google-ai-ultra`）。
- 单色图形使用 `currentColor`，随主题前景色渲染；彩色图形按原样渲染，界面需置于浅色底容器。
- 没有品牌图形或以文字商标为主的品牌不在此目录，界面使用名称首字标识，不臆造图形。
- 服务商 ID 到资产的映射与基础地址主机名匹配见 `apps/client/lib/features/settings/provider_brand.dart`。

## 新增或更新图标

1. 从上游包中取出对应 SVG，去掉 `<title>`、`height`、`width`、`style` 属性，保留 `viewBox`。
2. 单色图形补 `fill="currentColor"`，彩色图形保留原填充。
3. 在 `provider_brand.dart` 登记服务商 ID 与是否彩色。
4. 同步本目录 README 中的来源版本与许可说明。
