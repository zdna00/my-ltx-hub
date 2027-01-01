# Jasna-LTX 本地数据更新脚本（由 更新数据.bat 调用）
# 作用：从 GitHub 仓库（functions/api/sync.js 里的 REPO，当前为 zdna00/jasna-ltx-site）拉取最新的 data/ 目录文件覆盖本地
# 完整性：按 Git blob SHA-1 校验，只替换有变化的文件；替换前把旧文件备份到 .runtime\local\backup\
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location -LiteralPath $root
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}

function Say([string]$msg, [string]$color = 'Gray') { Write-Host $msg -ForegroundColor $color }

# ---------- 1. 读取数据来源仓库（跟随 sync.js 里的 REPO） ----------
$repo = ''
$syncJs = Join-Path $root 'functions\api\sync.js'
if (Test-Path -LiteralPath $syncJs) {
  $txt = [System.IO.File]::ReadAllText($syncJs, [System.Text.Encoding]::UTF8)
  $m = [regex]::Match($txt, "const\s+REPO\s*=\s*['""]([^'""]+)['""]")
  if ($m.Success) { $repo = $m.Groups[1].Value }
}
if (-not $repo) { $repo = 'DowenAI/jasna-ltx-site' }
Say "数据来源仓库：$repo" 'White'

# ---------- 2. 读取令牌（可选，只用来提高 GitHub API 限额） ----------
$token = ''
$devVars = Join-Path $root '.dev.vars'
if (Test-Path -LiteralPath $devVars) {
  foreach ($l in (Get-Content -LiteralPath $devVars -Encoding UTF8)) {
    $mm = [regex]::Match($l, '^\s*GITHUB_TOKEN\s*=\s*(.*)$')
    if ($mm.Success) { $token = $mm.Groups[1].Value.Trim(); break }
  }
}

function Invoke-GhApi([string]$url) {
  $headers = @{ 'User-Agent' = 'jasna-local-updater'; 'Accept' = 'application/vnd.github+json'; 'X-GitHub-Api-Version' = '2022-11-28' }
  if ($token) { $headers['Authorization'] = "Bearer $token" }
  return Invoke-RestMethod -Uri $url -Headers $headers -TimeoutSec 30 -UseBasicParsing
}

function Get-GitBlobSha1([byte[]]$bytes) {
  $header = [System.Text.Encoding]::ASCII.GetBytes("blob $($bytes.Length)`0")
  $all = New-Object byte[] ($header.Length + $bytes.Length)
  [Array]::Copy($header, 0, $all, 0, $header.Length)
  [Array]::Copy($bytes, 0, $all, $header.Length, $bytes.Length)
  $sha = [System.Security.Cryptography.SHA1]::Create()
  try { return ([BitConverter]::ToString($sha.ComputeHash($all)) -replace '-', '').ToLowerInvariant() } finally { $sha.Dispose() }
}

# ---------- 3. 获取远端最新提交与 data/ 文件清单 ----------
try {
  $ref = Invoke-GhApi "https://api.github.com/repos/$repo/git/ref/heads/main"
  $commit = $ref.object.sha
  $tree = Invoke-GhApi "https://api.github.com/repos/$repo/git/trees/$commit`?recursive=1"
} catch {
  Say "无法访问 GitHub API：$($_.Exception.Message)" 'Red'
  Say "请检查网络；如果提示限额，请确认 .dev.vars 里的 GITHUB_TOKEN 有效。" 'Yellow'
  exit 1
}
$files = @($tree.tree | Where-Object { $_.type -eq 'blob' -and $_.path -like 'data/*' })
if ($files.Count -eq 0) { Say "仓库的 $commit 里没有 data/ 文件，退出。" 'Red'; exit 1 }
Say ("远端最新提交：{0}（{1}），data/ 下共 {2} 个文件" -f $commit.Substring(0, 10), $ref.object.type, $files.Count) 'DarkGray'

# ---------- 4. 准备镜像与备份目录 ----------
$encRepo = ($repo -split '/' | ForEach-Object { [Uri]::EscapeDataString($_) }) -join '/'
$mirrors = @(
  "https://cdn.jsdelivr.net/gh/$encRepo@$commit/{0}",
  "https://fastly.jsdelivr.net/gh/$encRepo@$commit/{0}",
  "https://gcore.jsdelivr.net/gh/$encRepo@$commit/{0}",
  "https://raw.githubusercontent.com/$repo/$commit/{0}"
)
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$stateDir = Join-Path $root '.runtime\local'
$backupRoot = Join-Path $stateDir "backup\$stamp"
if (-not (Test-Path -LiteralPath $stateDir)) { New-Item -ItemType Directory -Path $stateDir -Force | Out-Null }

# ---------- 5. 逐文件比对、下载、校验、替换 ----------
$changed = @(); $failed = @(); $same = 0
foreach ($f in $files) {
  $rel = $f.path
  $dest = Join-Path $root ($rel -replace '/', '\')
  $dir = Split-Path -Parent $dest
  if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }

  if (Test-Path -LiteralPath $dest) {
    $localBytes = [System.IO.File]::ReadAllBytes($dest)
    if ((Get-GitBlobSha1 $localBytes) -eq $f.sha) { $same++; continue }
  }

  $encPath = ($rel -split '/' | ForEach-Object { [Uri]::EscapeDataString($_) }) -join '/'
  $tmpFile = "$dest.download"
  $ok = $false
  foreach ($mir in $mirrors) {
    $url = $mir -f $encPath
    if (Test-Path -LiteralPath $tmpFile) { Remove-Item -LiteralPath $tmpFile -Force -ErrorAction SilentlyContinue }
    & curl.exe -sS -L --fail --connect-timeout 15 --max-time 240 -o $tmpFile $url 2>$null
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $tmpFile)) { continue }
    $bytes = [System.IO.File]::ReadAllBytes($tmpFile)
    if ($bytes.Length -eq $f.size -and (Get-GitBlobSha1 $bytes) -eq $f.sha) {
      if (Test-Path -LiteralPath $dest) {
        $bak = Join-Path $backupRoot ($rel -replace '/', '\')
        $bakDir = Split-Path -Parent $bak
        if (-not (Test-Path -LiteralPath $bakDir)) { New-Item -ItemType Directory -Path $bakDir -Force | Out-Null }
        Copy-Item -LiteralPath $dest -Destination $bak -Force
      }
      Move-Item -LiteralPath $tmpFile -Destination $dest -Force
      $ok = $true
      break
    }
  }
  if (Test-Path -LiteralPath $tmpFile) { Remove-Item -LiteralPath $tmpFile -Force -ErrorAction SilentlyContinue }
  if ($ok) {
    $changed += $rel
    Say ("  [已更新] {0}  ({1:N1} KB)" -f $rel, ($f.size / 1KB)) 'Green'
  } else {
    $failed += $rel
    Say ("  [下载失败] {0}" -f $rel) 'Yellow'
  }
}

Say ("比对完成：未变化 {0} 个，已更新 {1} 个，失败 {2} 个" -f $same, $changed.Count, $failed.Count) 'White'

# ---------- 6. 记录同步状态 ----------
$state = [ordered]@{
  repo = $repo
  commit = $commit
  checked_at = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
  changed = $changed
  failed = $failed
  backup = $(if ($changed.Count -gt 0) { $backupRoot } else { '' })
}
try {
  $json = $state | ConvertTo-Json -Depth 4
  [System.IO.File]::WriteAllText((Join-Path $stateDir 'last-sync.json'), $json, (New-Object System.Text.UTF8Encoding($false)))
} catch {}

if ($changed.Count -eq 0 -and $failed.Count -eq 0) {
  Say "本地数据已经是最新，无需重启服务。" 'Green'
  exit 0
}

# ---------- 7. 如果网站正在运行，自动重启让它加载新数据 ----------
function Test-Port {
  try { return [bool](Get-NetTCPConnection -LocalPort 8788 -State Listen -ErrorAction Stop) } catch { return $false }
}

if (Test-Port) {
  Say "正在重启本地服务 ..." 'White'
  $prefix = $root.TrimEnd('\') + '\'
  Get-CimInstance Win32_Process | Where-Object {
    $_.ExecutablePath -and $_.ExecutablePath.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -and ($_.Name -eq 'node.exe' -or $_.Name -eq 'workerd.exe')
  } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
  $freed = $false
  for ($i = 0; $i -lt 20; $i++) { if (-not (Test-Port)) { $freed = $true; break }; Start-Sleep -Milliseconds 500 }
  if (-not $freed) { Say "旧进程未能完全退出，请手动运行 停止网站.bat 后再运行 启动网站.bat。" 'Yellow' }
  else {
    $nodeExe = Join-Path $root '.runtime\node\node.exe'
    $wrangler = Join-Path $root 'node_modules\wrangler\bin\wrangler.js'
    Start-Process -FilePath $nodeExe -ArgumentList @($wrangler, 'pages', 'dev', '.', '--port', '8788', '--ip', '127.0.0.1', '--kv', 'LTX_KV') -WorkingDirectory $root -WindowStyle Minimized | Out-Null
    $ready = $false
    for ($i = 0; $i -lt 60; $i++) { if (Test-Port) { $ready = $true; break }; Start-Sleep -Milliseconds 500 }
    if ($ready) { Say "服务已重启：http://127.0.0.1:8788/" 'Green' }
    else { Say "服务未在 30 秒内就绪，请双击 启动网站.bat 手动启动。" 'Yellow' }
  }
} else {
  Say "网站当前没有运行；下次双击 启动网站.bat 即可加载新数据。" 'DarkGray'
}

Say "提示：浏览器里请按 Ctrl+F5 强制刷新（数据文件默认缓存 1 天）。" 'DarkGray'
if ($failed.Count -gt 0) {
  Say "有 $($failed.Count) 个文件下载失败，可稍后重新运行 更新数据.bat 再试。" 'Yellow'
  exit 1
}
exit 0
