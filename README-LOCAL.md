# Jasna-LTX 本地部署说明（I 盘版）

本目录是把 GitHub 仓库 `DowenAI/jasna-ltx-site` 完整搬到本机 `I:\jasna-ltx-site` 后的本地可运行版本。
原项目是 Cloudflare Pages 站点（纯静态前端 + Pages Functions + KV 存储），本地用项目自带的 `wrangler` 模拟运行，效果与线上一致。

## 一、怎么用

| 操作 | 方法 |
| --- | --- |
| 启动网站 | 双击 `启动网站.bat`（或 `Jasna-LTX.lnk`），会自动在后台最小化启动服务并打开浏览器 `http://127.0.0.1:8788/` |
| 再次打开 | 服务已在运行时再双击 `启动网站.bat`，只会直接打开浏览器，不会重复启动 |
| 停止网站 | 双击 `停止网站.bat`，或直接关掉任务栏里最小化的 `Jasna-LTX Local Server` 窗口 |
| 更新本地数据 | 双击 `更新数据.bat`，从 GitHub 上你的 Fork 仓库拉取最新 `data/` 覆盖本地；有变化时自动重启服务 |
| 访问地址 | 仅本机可访问：`http://127.0.0.1:8788/`（未对局域网开放） |

## 二、目录里多了什么

原仓库文件（`index.html`、`css/`、`js/`、`data/`、`dl/`、`tv/`、`xdown/`、`functions/`、`scripts/`、`wrangler.toml` 等）保持原样，额外增加：

| 路径 | 说明 |
| --- | --- |
| `.runtime\node\` | 便携版 Node.js v22.24.0 LTS（不依赖系统安装 Node） |
| `.runtime\npm-cache\` | 安装依赖时的本地 npm 缓存，可删 |
| `node_modules\` | 安装的依赖（wrangler 4.177.0 及其组件） |
| `package-lock.json` | 依赖锁定文件 |
| `.wrangler\state\` | 本地 KV 数据（评论、投稿、反馈都存这里，重启不丢） |
| `启动网站.bat` / `停止网站.bat` / `Jasna-LTX.lnk` | 本地启动、停止脚本与快捷方式 |
| `更新数据.bat` / `update-data.ps1` | 本地数据更新入口与脚本（详见第七节） |
| `.runtime\local\last-sync.json` | 最近一次更新检查的时间、远端提交号、更新/失败的文件列表 |
| `.runtime\local\backup\<时间>\` | 被替换文件的旧版本备份，可随时删除 |
| `.dev.vars` | 本地密钥文件（`GITHUB_TOKEN`，已被 `.gitignore` 忽略） |
| `README-LOCAL.md` | 本说明 |

**本地对原仓库文件的改动**（`更新数据.bat` 只同步 `data/`，不会覆盖）：

- `index.html`：`<style id="xd-cover-css">` 里 `.card img` 的 `object-position` 由 `50% 22%` 改为 `100% 50%`（等价 `right center`），并把 `xd_plus.css?v=1` 升为 `v=2` 防缓存。
- `xd_plus.css`：XD 面板卡片 `.xdp-card .cv img` 的 `object-position` 由 `50% 22%` 改为 `100% 50%`。
- 原因：页面内编译的原始组件样式是 `.cover img{object-position:right center}`（与 ltxlib.dpdns.org 一致），但上面这段注入样式用 `!important` 把它强行改成了居中偏上（`50% 22%`），导致本地封面裁切和原站不一致。改回 `100% 50%` 后与原站相同。
- 改前的原文件备份在 `.runtime\local\backup\index-html-<时间>\index.html` 和 `.runtime\local\backup\cover-crop-<时间>\xd_plus.css`。

## 三、已验证的功能

- 首页 `GET /` → 200（约 396 KB），浏览器标题正常显示「Jasna-LTX 资源库」
- 数据文件 `GET /data/movies.json` → 200（约 6.9 MB）
- Pages Functions 接口 → 200，且本地 KV 可读写：
  - `GET /api/status`（站点状态）
  - `GET /api/v2/app/version`
  - `POST /api/comments`、`GET /api/comments?code=...`、`POST /api/comments/delete`（评论读写删）
- 启动脚本、停止脚本、重复启停均已实测通过
- 更新脚本：已是最新时跳过；本地文件被改动时能检测差异、下载、按 Git blob SHA-1 校验、备份旧文件、替换并自动重启服务

## 四、已知限制（本地模式与 Cloudflare 线上的差别）

1. **数据不会自动变新**：GitHub Actions（`.github/workflows/sync.yml`）只会在云端更新仓库里的 `data/`；本地 `data/` 是拉取时的快照，需要双击 `更新数据.bat` 手动拉取最新数据（见第七节）。
2. **`POST /api/sync`**（页面上的「触发更新」）需要环境变量 `GITHUB_TOKEN`，未配置时返回「服务器未配置 GITHUB_TOKEN」；配置方法见第六节。
3. **`/api/xsearch`** 依赖外网搜索源（DuckDuckGo/Bing 等），本地可调用，但能否出结果取决于当前网络。
4. 本地 KV 只存在这台电脑上，与线上站点数据互不相通。
5. 该目录包含 `.runtime`（便携 Node + npm 缓存）和 `node_modules`（wrangler / workerd 等），整个文件夹约 530 MB；对外发布到 Cloudflare Pages 时不需要这些本地文件。

## 五、手动命令（排障用）

在 `I:\jasna-ltx-site` 目录下：

```bat
.runtime\node\node.exe node_modules\wrangler\bin\wrangler.js pages dev . --port 8788 --ip 127.0.0.1 --kv LTX_KV
```

需要重新安装依赖时：

```bat
set PATH=I:\jasna-ltx-site\.runtime\node;%PATH%
set npm_config_registry=https://registry.npmmirror.com
.runtime\node\npm.cmd install --no-fund --no-audit
```

## 六、配置 GITHUB_TOKEN（让页面上的「触发更新」可用）

`POST /api/sync` 的实现会读取环境变量 `GITHUB_TOKEN`，再调用 GitHub API 触发 `DowenAI/jasna-ltx-site` 仓库的 `sync.yml` 工作流。

**前提**：你的 GitHub 账号必须对 `DowenAI/jasna-ltx-site` 有写权限（仓库所有者或协作者）。如果该仓库不是你的，请先 Fork 到自己账号，再把 `functions/api/sync.js` 顶部的 `REPO` 改成 `你的用户名/仓库名`，然后给 Fork 出来的仓库配令牌。

### 第 1 步：在 GitHub 生成令牌

1. 打开 <https://github.com/settings/personal-access-tokens/new>（Settings → Developer settings → Personal access tokens → Fine-grained tokens → Generate new token）。
2. **Token name**：如 `jasna-ltx-local-sync`；**Expiration**：按需选（如 90 天，到期需重新生成）。
3. **Resource owner**：选择拥有该仓库的账号（`DowenAI`，或你自己的 Fork 所在账号）。
4. **Repository access**：选 `Only select repositories` → 勾选 `jasna-ltx-site`（Fork 则选你的 Fork）。
5. **Permissions → Repository permissions**：只加一项 `Actions` → `Read and write`（`Metadata` 会自动变为 `Read-only`）。
6. 点 `Generate token`，立刻复制 `github_pat_` 开头的字符串（页面关闭后不再显示）。

### 第 2 步：本地写入 `.dev.vars`

1. 用记事本打开 `I:\jasna-ltx-site\.dev.vars`，把 `GITHUB_TOKEN=` 后面填上令牌，保存：

   ```
   GITHUB_TOKEN=github_pat_xxxxxxxxxxxxxxxx
   ```

   该文件已在 `.gitignore` 里，不会被提交；不要把令牌写进批处理、README 或任何会分享的文件。
2. `停止网站.bat` → `启动网站.bat`（wrangler 只在启动时读取 `.dev.vars`，改完必须重启）。
3. 验证：`POST http://127.0.0.1:8788/api/sync` 返回 `{"ok":true,"msg":"更新已触发"}` 即成功；令牌错误会返回 `GitHub 401: Bad credentials`，权限不足会返回 `GitHub 403/404`。

### 如果站点要发布到 Cloudflare Pages 线上

线上与本地互不相通，需要在 Cloudflare 侧单独配置同名的 Secret（类型选 Secret/加密）：

- 控制台：Workers & Pages → 项目 → Settings → Variables and Secrets → Add → 类型 `Secret`，名称 `GITHUB_TOKEN`，值填令牌 → Save 后重新部署；
- 或用命令：`.runtime\node\node.exe node_modules\wrangler\bin\wrangler.js pages secret put GITHUB_TOKEN --project-name=jasna-ltx`（需先 `wrangler login`）。

## 七、更新本地数据（更新数据.bat）

推荐流程：在页面点「触发更新」（或等新 Fork 仓库的定时任务跑完）→ 云端有新提交后，双击 `更新数据.bat`。

**它做什么**

1. 从 `functions/api/sync.js` 的 `REPO` 常量读取数据来源仓库（当前是 `zdna00/jasna-ltx-site`，跟随你改过的 Fork 配置）。
2. 调 GitHub API 取 `main` 分支最新提交和 `data/` 文件树（带 `.dev.vars` 里的令牌时限额 5000 次/小时，不带也能用但只有 60 次/小时）。
3. 对 `data/` 下每个文件计算本地 Git blob SHA-1 并与远端对比：一样的跳过，不一样才下载。
4. 下载地址按提交号固定（`cdn.jsdelivr.net/gh/<仓库>@<提交号>/...`），依次尝试 fastly / gcore 镜像和 raw.githubusercontent；下完校验大小与 SHA-1，全部匹配才替换，旧文件先备份到 `.runtime\local\backup\<时间>\`。
5. 有文件被替换且网站正在运行 → 自动重启后台服务；最后把结果写入 `.runtime\local\last-sync.json`。

**注意**

- 只同步仓库的 `data/` 目录（`movies.json`、`subtitles.json`、`subtitle-checked.json`、`sync-health.json`），不会动 `index.html`、`js/`、`functions/` 等代码文件，也不会碰你改过的 `sync.js`。
- 更新后浏览器里按 `Ctrl+F5` 强制刷新（`_headers` 给 `/data/*` 设了 1 天缓存）。
- 如果远端最新提交就是本地记录的提交，会直接提示「本地数据已经是最新」并退出，不重启服务。
- 没网、API 限额用尽或所有镜像都失败时会提示错误并返回非 0 退出码，重跑即可。
- 执行日志示例：`更新数据.bat` 窗口里会列出每个被更新的文件（`[已更新] data/movies.json (...)`）以及未变化/更新/失败的数量。

