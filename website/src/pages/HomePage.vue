<template>
<a class="skip-link" href="#main-content">跳到主要内容</a>
    <header class="site-header">
      <a class="brand" href="/" aria-label="HM互传首页">
        <img src="/site-assets/favicon.png?v=20261209-1" alt="" width="36" height="36" fetchpriority="high">
        <span>HM互传</span>
      </a>
      <nav class="site-nav" aria-label="主导航">
        <a href="#download">下载</a>
        <a href="#features">特点</a>
        <a href="#screenshots">界面</a>
        <a href="#platforms">平台</a>
        <a href="/connection-help.html">连接帮助</a>
        <a href="/privacy.html">隐私</a>
        <a href="https://github.com/LanceC417/HMTrans">GitHub</a>
      </nav>
    </header>

    <aside class="site-notice" aria-label="发布状态">
      <div>
        <strong>v0.4.1 更新</strong>
        <span>新版采用安全配对协议 v2，修复互传、断点续传与投屏问题。两端须同步升级并重新配对一次；鸿蒙应用市场尚未上线新版时，请保留 Mac v0.4.0。</span>
      </div>
      <a href="/connection-help.html">连不上时先看这里</a>
    </aside>

    <main id="main-content">
      <section class="hero">
        <div class="hero-copy">
          <p class="eyebrow">Mac 和鸿蒙手机之间，直接传文件</p>
          <h1>HM互传</h1>
          <p class="lead">把手机拍的视频发到 Mac 剪辑，或把电脑上的整个文件夹发给鸿蒙手机、平板。两端连到同一局域网就能互传原文件，不用登录，也不用上传网盘。演示时，还能把鸿蒙画面投到 Mac。</p>
          <div class="hero-actions">
            <a class="button primary" href="https://github.com/LanceC417/HMTrans/releases/download/v0.4.1/HMTrans.dmg">下载 Mac 版</a>
            <a class="button secondary" href="https://github.com/LanceC417/HMTrans/releases/download/v0.4.0/HMTrans.dmg">旧版 Mac v0.4.0（适配旧版鸿蒙）</a>
            <a class="button secondary" href="https://github.com/LanceC417/HMTrans">查看源码</a>
          </div>
        </div>

        <div class="hero-visual" aria-hidden="true">
          <div class="device device-mac">
            <img src="/site-assets/device-macbook.png" alt="" width="96" height="96" fetchpriority="high">
            <span>Mac</span>
          </div>
          <div class="transfer-line">
            <span></span>
            <strong>LAN</strong>
            <span></span>
          </div>
          <div class="device device-pad">
            <img src="/site-assets/device-matepad.png" alt="" width="96" height="96" fetchpriority="high">
            <span>HarmonyOS 设备</span>
          </div>
          <div class="app-badge">
            <img src="/site-assets/favicon.png?v=20261209-1" alt="" width="192" height="192" fetchpriority="high">
          </div>
        </div>
      </section>

      <section class="status-band" aria-label="版本状态">
        <div>
          <strong>当前状态</strong>
          <span>Mac v0.4.1 · HarmonyOS 版以华为应用市场显示为准（两端安全版本需一致）</span>
        </div>
        <div>
          <strong>连接方式</strong>
          <span>同一局域网直连；文件不经过云端，投屏画面加密传输</span>
        </div>
        <div>
          <strong>收到了才算完成</strong>
          <span>接收端核对文件完整后，才显示传输成功</span>
        </div>
      </section>

      <section id="features" class="section">
        <div class="section-heading">
          <p class="eyebrow">主要功能</p>
          <h2>从传照片、传文件夹，到把手机投到 Mac</h2>
        </div>
        <div class="feature-grid">
          <article class="feature-card">
            <div class="feature-icon">01</div>
            <h3>不需要网盘中转</h3>
            <p>两端打开 HM互传，在同一局域网内查找对方。第一次用六位码配对，之后可以重连已配对设备。</p>
          </article>
          <article class="feature-card">
            <div class="feature-icon">02</div>
            <h3>视频不压缩，文件夹不打包</h3>
            <p>照片、视频、文档和工程文件照原样发送。两端版本都支持文件夹互传时，子目录会一起保留，不用先压成 ZIP。</p>
          </article>
          <article class="feature-card">
            <div class="feature-icon">03</div>
            <h3>用熟悉的方式发送</h3>
            <p>Mac 上可以把文件拖进去，鸿蒙上通过系统文件选择器选文件。</p>
          </article>
          <article class="feature-card">
            <div class="feature-icon">04</div>
            <h3>进度和失败原因看得见</h3>
            <p>在「历史」里看这次发送到哪了，传完后也能回查。失败时可以查看原因，再决定是否重试。</p>
          </article>
          <article class="feature-card">
            <div class="feature-icon">05</div>
            <h3>传到一半，可以继续</h3>
            <p>需要时暂停或取消。发生短暂断线时，重新连接后可继续支持断点恢复的任务，也可以分别向多台已连接设备发送。</p>
          </article>
          <article class="feature-card">
            <div class="feature-icon">06</div>
            <h3>选了什么，就发什么</h3>
            <p>不需要账号。确认隐私说明后才启动局域网服务，发送的文件由你亲自选。</p>
          </article>
          <article class="feature-card">
            <div class="feature-icon">07</div>
            <h3>把鸿蒙画面投到 Mac</h3>
            <p>在鸿蒙设备发起投屏并同意系统录屏提示，就能在 Mac 上看实时画面。画面在局域网内加密传输，不保存录像。</p>
          </article>
        </div>
      </section>

      <section id="screenshots" class="section preview-section" aria-labelledby="preview-title">
        <div class="section-heading">
          <p class="eyebrow">界面预览</p>
          <h2 id="preview-title">真机界面</h2>
          <p>截图来自真机。设备名称、配对信息及传输记录等已脱敏，仅作演示。</p>
        </div>
        <div class="preview-grid">
          <figure class="preview-card">
            <a href="/site-assets/preview-connection.png" aria-label="查看连接页完整截图">
              <img src="/site-assets/preview-connection.png" width="1257" height="2048" alt="连接页展示配对和附近设备，并可选择文件发送" loading="lazy" decoding="async">
            </a>
            <figcaption>连接</figcaption>
          </figure>
          <figure class="preview-card">
            <a href="/site-assets/preview-casting.png" aria-label="查看投屏界面完整截图">
              <img src="/site-assets/preview-casting.png" width="1257" height="2048" alt="手机向 Mac 投屏时的界面" loading="lazy" decoding="async">
            </a>
            <figcaption>投屏</figcaption>
          </figure>
          <figure class="preview-card">
            <a href="/site-assets/preview-history.png" aria-label="查看传输历史完整截图">
              <img src="/site-assets/preview-history.png" width="1257" height="2048" alt="历史页按状态查看传输记录" loading="lazy" decoding="async">
            </a>
            <figcaption>历史</figcaption>
          </figure>
          <figure class="preview-card">
            <a href="/site-assets/preview-settings.png" aria-label="查看设置页完整截图">
              <img src="/site-assets/preview-settings.png" width="1257" height="2048" alt="设置页显示接收、发现和网络诊断等选项" loading="lazy" decoding="async">
            </a>
            <figcaption>设置</figcaption>
          </figure>
        </div>
      </section>

      <section id="platforms" class="section split-section">
        <div class="platform-copy">
          <p class="eyebrow">支持平台</p>
          <h2>支持 Mac、HarmonyOS 手机和平板</h2>
          <p>Mac 和鸿蒙可以互相发文件；投屏是单向的，只能从鸿蒙设备投到 Mac。</p>
        </div>
        <div class="platform-list" aria-label="平台能力">
          <div class="platform-row">
            <img src="/site-assets/device-macbook.png" alt="" width="96" height="96" loading="lazy" decoding="async">
            <div>
              <h3>macOS</h3>
              <p>macOS 26 及以上。菜单栏打开传输中心，支持 Dock 拖拽发送。独立投屏窗口通过原生标题栏置顶或停止投屏，使用系统窗口控件全屏。</p>
            </div>
          </div>
          <div class="platform-row">
            <img src="/site-assets/device-matepad.png" alt="" width="96" height="96" loading="lazy" decoding="async">
            <div>
              <h3>HarmonyOS</h3>
              <p>项目支持 HarmonyOS 6.1 及以上的手机和平板；应用市场可用设备以市场显示为准。通过系统文件选择器选取文件，投屏须经系统录屏授权。</p>
            </div>
          </div>
        </div>
      </section>

      <section id="download" class="section">
        <div class="section-heading">
          <p class="eyebrow">下载</p>
          <h2>在两台设备上装好 HM互传</h2>
        </div>
        <div class="download-grid">
          <article class="download-card">
            <div class="download-head">
              <img src="/site-assets/device-macbook.png" alt="" width="96" height="96" loading="lazy" decoding="async">
              <div>
                <h3>macOS</h3>
                <p>v0.4.1，适用于 macOS 26 及以上。安装包使用本地签名，未经 Apple 公证。首次打开若被系统拦住，请查看「系统设置 → 隐私与安全性」。</p>
              </div>
            </div>
            <div class="download-actions">
              <a class="button primary" href="https://github.com/LanceC417/HMTrans/releases/download/v0.4.1/HMTrans.dmg">直接下载 DMG</a>
              <a class="button secondary" href="https://github.com/LanceC417/HMTrans/releases/download/v0.4.0/HMTrans.dmg">旧版 Mac v0.4.0</a>
              <a class="button secondary" href="https://github.com/LanceC417/HMTrans/releases">查看 Mac 版发布记录</a>
            </div>
            <div class="download-note">
              <span>必须在“隐私与安全性 → 本地网络”中允许 HMTrans，否则设备会一直显示未连接。</span>
              <a href="/connection-help.html">本地网络权限说明</a>
            </div>
          </article>
          <article class="download-card">
            <div class="download-head">
              <img src="/site-assets/device-matepad.png" alt="" width="96" height="96" loading="lazy" decoding="async">
              <div>
                <h3>HarmonyOS</h3>
                <p>请在华为应用市场搜索“HM互传”。可下载的版本、设备范围和上架状态以应用市场显示为准。</p>
              </div>
            </div>
            <div class="download-note">
              <span>Mac 的 DMG 不包含 HarmonyOS 安装包。请确保两端安全协议版本一致。</span>
              <a href="/connection-help.html">连接问题说明</a>
            </div>
          </article>
        </div>
      </section>

      <section class="section roadmap">
        <div class="section-heading">
          <p class="eyebrow">版本状态</p>
          <h2>历次更新做了什么</h2>
        </div>
        <div class="roadmap-grid">
          <article class="roadmap-item active">
            <span>v0.4.1</span>
            <h3>安全配对与稳定性升级</h3>
            <p>SPAKE2 安全配对、双向身份确认、目录恢复及投屏加固。双端更新后重新配对，保留历史；鸿蒙新版上线前仍可下载旧版 Mac。</p>
          </article>
          <article class="roadmap-item active">
            <span>v0.1</span>
            <h3>一对一可用</h3>
            <p>自动发现、TCP 传输、文件和文件夹发送、接收确认、历史记录、SHA-256 校验。</p>
          </article>
          <article class="roadmap-item active">
            <span>v0.2</span>
            <h3>断线可续传，也能暂停和取消</h3>
            <p>支持六位码配对、向多设备分别发送文件，并可以暂停、继续或取消任务。</p>
          </article>
          <article class="roadmap-item active">
            <span>v0.3</span>
            <h3>HarmonyOS 设备单向投屏到 Mac</h3>
            <p>新增系统授权录屏、H.264 硬件编码、加密媒体链路、Mac 硬件解码、双路接收和投屏网络测试；Mac 在 Wi-Fi 切换后会自动重建局域网服务。</p>
          </article>
          <article class="roadmap-item active">
            <span>v0.3.3</span>
            <h3>断网不会清除配对</h3>
            <p>切换 Wi-Fi 或短暂断网不再清除已保存的配对关系；网络恢复后按已知地址主动找回已配对设备并自动重连，不需要重新输入六位配对码。</p>
          </article>
          <article class="roadmap-item active">
            <span>v0.3.5 · 传输</span>
            <h3>文件夹直传与连接状态</h3>
            <p>兼容版本之间按目录清单逐项发送，无需压成 ZIP。新版从 TCP 关闭或心跳超时判断离线；离线保留配对，回到同一局域网后可自动重连。</p>
          </article>
          <article class="roadmap-item active">
            <span>v0.3.5 · 投屏</span>
            <h3>HarmonyOS 设备单向投屏到 Mac</h3>
            <p>Mac 原生标题栏保留置顶和停止，系统窗口控件负责全屏。</p>
          </article>
          <article class="roadmap-item active">
            <span>v0.3.8</span>
            <h3>鸿蒙界面细节</h3>
            <p>列表滑到底时，底部导航不会挡住最后一项；同时调整了提示与确认弹窗的显示效果。</p>
          </article>
          <article class="roadmap-item active">
            <span>v0.3.7</span>
            <h3>修复文件夹接收校验</h3>
            <p>修复 HarmonyOS 接收文件夹时偶发的条目校验失败。继续按文件进行 SHA-256 校验，Mac 端同步版本。</p>
          </article>
          <article class="roadmap-item active">
            <span>v0.3.6</span>
            <h3>投屏收尾与重连</h3>
            <p>修复 Mac 或 HarmonyOS 手机、平板正常停止后残留的采集或观看窗口，加快已配对设备的自动连接，并提升三个设置弹窗的深色对比。仍不支持 Mac 反向投屏、远控或鸿蒙顶部实况胶囊。</p>
          </article>
        </div>
      </section>
    </main>

    <footer class="site-footer">
      <div>
        <strong>HM互传</strong>
        <span>Mac 与 HarmonyOS 局域网原文件互传与本地投屏。</span>
      </div>
      <nav aria-label="页脚导航">
        <a href="https://github.com/LanceC417/HMTrans/releases">下载页</a>
        <a href="/connection-help.html">连接帮助</a>
        <a href="/privacy.html">隐私政策</a>
        <a href="https://github.com/LanceC417/HMTrans">GitHub</a>
      </nav>
    </footer>
</template>
