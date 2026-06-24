# EvaLauncher 文档

这是 EvaLauncher 官网的中文文档入口。

官网采用与 Eva-CLI 官网相同的“源文件 + 生成产物”结构：

- `docs/_i18n/manifest.json` 管理语言、资源和文档路径。
- `website/_templates/` 存放页面模板。
- `website/_i18n/` 存放本地化文案。
- `website/_blog/` 存放博客元数据和文章内容片段。
- `scripts/build-site-i18n.ps1` 生成静态页面。
- `scripts/validate-i18n.ps1` 校验生成结构。

根目录下的 `index.html`、`docs/index.html`、`blog/`、`zh-CN/` 和 `styles.css` 是可直接发布的静态产物。
