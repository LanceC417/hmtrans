# HM互传 HarmonyOS 权限与发布检查（v0.4.1 Build 29）

## 当前清单与用途

| 权限 | 用途 |
|---|---|
| INTERNET | 局域网设备发现、文件传输、投屏 |
| GET_NETWORK_INFO / GET_WIFI_INFO | 网络状态、连接地址与发现诊断 |
| KEEP_BACKGROUND_RUNNING | 仅传输活跃期间保持必要后台活动 |
| FILE_ACCESS_PERSIST | 用户通过系统选择器授权的接收目录持久访问；市场 Profile 必须覆盖此权限 |

**设备名称权限已调整**：华为的 [受限权限规则](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/restricted-permissions/) 将 READ_LOCAL_DEVICE_NAME 的申请场景限制为扫码跨设备登录。HM互传使用六位码局域网配对，不属于该场景。Build 28 删除该权限，同时删除仅用于旧设备名称读取的 DISTRIBUTED_DATASYNC，不再调用获取系统自定义显示名的设备管理器。默认读取公开产品型号（marketName / productModel），用户可从应用设置修改本机显示名称；留空恢复型号。名称单独保存，仅用于局域网展示，不参与安装 ID、指纹、配对密钥和历史记录的识别。改名后发现报文实时更新，不重建接收器、传输任务或保活会话。

早期 Build 25–27 声明 READ_LOCAL_DEVICE_NAME 并已申请 ACL；Build 27 的原因字符串只挂在 DISTRIBUTED_DATASYNC，备审表因此要求补充名称权限理由。Build 28 改为上述更符合实际业务的设计，不声明不存在的扫码登录能力，也无需为该权限提交使用场景视频。旧 Profile 可能保留 READ_LOCAL_DEVICE_NAME 和 READ_WRITE_DOWNLOAD_DIRECTORY；权限以包内声明为准，不必为本次更新更换线上证书。后续独立整理 Profile 时可清理多余授权。

## 发布检查

```sh
python3 apps/harmonyos/scripts/check-release-acl.py --artifact apps/harmonyos/build/outputs/default/harmonyos-default-signed.app
```

- 版本以 AppScope/app.json5 为准：com.HMTrans.app v0.4.1 Build 29（默认应用名称 HM互传，英文 HMTrans），手机、平板。
- 发布脚本禁止已废弃的 READ_WRITE_DOWNLOAD_DIRECTORY、READ_LOCAL_DEVICE_NAME 和 DISTRIBUTED_DATASYNC 出现在最终包中，并核对 FILE_ACCESS_PERSIST。
- 通过 DevEco「上传产品 → AppGallery Connect（测试并发布）」使用原云管理证书重签；实际重签证书链及 appIdentifier 必须与线上包核对。不要切换到不同的本地签名或撤销旧 ACL/证书。
- 先上传，选中新包，核验市场权限表、更新说明与审核备注；用户最终自行提交审核。

## 真机验收

1. 双端升级后完成安全 v2 配对；已有 v2 配对无需重复建立。
2. 默认显示产品型号，将名称改为自定义值；Mac 端发现列表应自动更新，仍识别同一个设备，原配对、历史和活动传输不变。
3. 重启、切换 Wi-Fi 保持自定义名称；重置恢复型号。输入过长、控制字符应拒绝。
4. 首次进入不再弹出多设备协同或名称相关授权；发现、连接和投屏仍可用。
5. 用户选定接收目录，重启后授权持久；不可用时使用应用私有目录，界面如实标明。

历史：Build 23 起已改用系统 DOWNLOAD Picker，移除 READ_WRITE_DOWNLOAD_DIRECTORY；Build 28 移除不符合受限授权场景的名称权限。
