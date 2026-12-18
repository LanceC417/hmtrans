# HMTrans 官网

主仓库 `website/` 下的 Vue 3 + Vite 官网，包含首页、连接问题说明与隐私政策三个页面：<https://hmt.tppc.top>。

## 本地开发

```bash
npm install
npm run dev
```

开发服务器默认地址为 `http://127.0.0.1:5173/`，可访问 `/`、`/connection-help.html` 与 `/privacy.html`。

## 构建

```bash
npm run build
npm run preview
```

构建产物输出到 `dist/`。

## 部署

Cloudflare Pages 直接连接主仓库：

- Root directory：`website`
- Build command：`npm ci && npm run build`
- Build output directory：`dist`

站点使用根路径资源；`public/site-assets/` 下的图片随构建复制到 `dist/site-assets/`。

旧 GitHub Pages（从 main/docs 发布到 github.io）已于 2026-12-18 停用，官网只由 Cloudflare Pages Git 集成构建发布；不依赖 GitHub Actions。
