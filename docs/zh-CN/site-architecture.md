# 官网架构

EvaLauncher.com 采用静态生成架构维护。

## 源文件层

源文件层保持轻量：

- **Manifest：** `docs/_i18n/manifest.json` 是语言、canonical URL、文档路径和共享资源的事实来源。
- **模板：** `website/_templates/` 存放带 token 的 HTML 模板。
- **语言文案：** `website/_i18n/*.json` 将中英文文案从 HTML 中分离。
- **博客源：** `website/_blog/posts.json` 和 `website/_blog/content/` 定义可发布文章。
- **样式：** `website/styles.css` 是源样式文件，构建时复制到发布根目录。

## 生成产物

构建脚本会同时写入 `website/` 和仓库根目录：

- `/index.html`
- `/zh-CN/index.html`
- `/docs/index.html`
- `/zh-CN/docs/index.html`
- `/blog/`
- `/zh-CN/blog/`

这样既保留了源码化的网站结构，也兼容根目录静态托管。

## 校验

校验脚本会检查：

- 已启用语言是否有 locale JSON；
- manifest 注册的文档和资源是否存在；
- 生成页面是否仍有未替换 token；
- canonical 和 alternate 链接是否存在；
- 博客分类和文章是否生成静态页面。
