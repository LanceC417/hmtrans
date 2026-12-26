import { AppearanceCard } from './AppearanceCard';
/** 设置页只负责展示，每个开关和操作都委托给真实服务。 */
@ComponentV2
export struct PadSettingsPage {
  @Param receiverEnabled: boolean = true
  @Param deviceDisplayName: string = 'HarmonyOS'
  @Param onEditDeviceName: () => void = () => {}
  @Param discoveryEnabled: boolean = true
  @Param backgroundProtectionEnabled: boolean = true
  @Param autoReceiveTrustedEnabled: boolean = true
  @Param udpPort: number = 51889
  @Param tcpPort: number = 51888
  @Param networkServiceReady: boolean = false
  @Param castPort: number = 51890
  @Param castResolution: string = '1080p'
  @Param castFrameRate: number = 60
  @Param downloadDirectoryReady: boolean = false
  /** 手机没有公共下载目录能力，落在应用目录时必须如实说明，不能谎称保存到 Download。 */
  @Param downloadDirectoryPublic: boolean = false
  @Param onReceiverChanged: (enabled: boolean) => void = (_enabled: boolean) => {}
  @Param onDiscoveryChanged: (enabled: boolean) => void = (_enabled: boolean) => {}
  @Param onBackgroundChanged: (enabled: boolean) => void = (_enabled: boolean) => {}
  @Param onAutoReceiveChanged: (enabled: boolean) => void = (_enabled: boolean) => {}
  @Param onClearStaging: () => void = () => {}
  @Param onCheckDownload: () => void = () => {}
  @Param onEditPorts: () => void = () => {}
  @Param onEditCast: () => void = () => {}
  @Param onOpenCastNetworkTest: () => void = () => {}
  @Param onOpenPrivacy: () => void = () => {}
  @Param onCopyDiagnostics: () => void = () => {}
  @Param onOpenNetworkDiagnosis: () => void = () => {}

  private localized(value: ResourceStr): string {
    if (typeof value === 'string') return value;
    try { return this.getUIContext().getHostContext()!.resourceManager.getStringSync(value.id); }
    catch (_) { return ''; }
  }

  @Builder
  private SectionTitle(title: Resource) {
    Text(title).fontSize(13).fontColor($r('sys.color.font_secondary')).width('100%').margin({ bottom: 8 })
  }

  build() {
    Column({ space: 14 }) {
      AppearanceCard()
      Column() {
        this.SectionTitle($r('app.string.ui_settings_transfers'))
        Column() {
          this.NavigationRow($r('app.string.ui_local_device_alias'), this.deviceDisplayName, this.onEditDeviceName)
          Divider().color($r('sys.color.comp_divider'))
          this.ToggleRow($r('app.string.ui_receive_service'), $r('app.string.ui_allow_paired_devices_to_send_files_to_this_device'), this.receiverEnabled, this.onReceiverChanged)
          Divider().color($r('sys.color.comp_divider'))
          this.ToggleRow($r('app.string.ui_device_discovery'), $r('app.string.ui_fast_discovery_in_foreground_reduced_scanning_while_idle'), this.discoveryEnabled, this.onDiscoveryChanged)
          Divider().color($r('sys.color.comp_divider'))
          this.ToggleRow($r('app.string.ui_auto_accept_from_paired_devices'), $r('app.string.ui_unknown_devices_still_require_a_six_digit_pairing_code'),
            this.autoReceiveTrustedEnabled, this.onAutoReceiveChanged)
          Divider().color($r('sys.color.comp_divider'))
          this.ToggleRow($r('app.string.ui_background_transfer_protection'), $r('app.string.ui_run_background_tasks_only_during_active_transfers'),
            this.backgroundProtectionEnabled, this.onBackgroundChanged)
          Divider().color($r('sys.color.comp_divider'))
          this.ActionRow($r('app.string.ui_receive_folder'), this.receiveDirectoryLabel(), $r('app.string.ui_check'), this.onCheckDownload)
          Divider().color($r('sys.color.comp_divider'))
          this.ActionRow($r('app.string.ui_transfer_staging'), $r('app.string.ui_app_private_unfinished_tasks_can_be_resumed'), $r('app.string.ui_clear'), this.onClearStaging, true)
        }.width('100%').padding({ left: 16, right: 16 })
          .backgroundColor($r('sys.color.comp_background_primary')).borderRadius(18)
      }.width('100%').alignItems(HorizontalAlign.Start)
      Column() {
        this.SectionTitle($r('app.string.ui_settings_network_cast'))
        Column() {
          this.NavigationRow($r('app.string.ui_lan_diagnostics'), $r('app.string.ui_check_wi_fi_band_signal_and_discovery_messages'), this.onOpenNetworkDiagnosis)
          Divider().color($r('sys.color.comp_divider'))
          this.NavigationRow($r('app.string.ui_network_services'),
            $r('app.string.ui_network_summary', this.udpPort, this.tcpPort, this.castPort,
              this.localized(this.networkServiceReady ? $r('app.string.ui_service_running') : $r('app.string.ui_service_stopped'))),
            this.onEditPorts)
          Divider().color($r('sys.color.comp_divider'))
          this.NavigationRow($r('app.string.ui_screen_casting'),
            $r('app.string.ui_cast_summary', this.resolutionLabel(), this.castFrameRate),
            this.onEditCast)
          Divider().color($r('sys.color.comp_divider'))
          this.NavigationRow($r('app.string.ui_casting_network_test'), $r('app.string.ui_test_latency_jitter_and_upload_throughput_to_your_mac'),
            this.onOpenCastNetworkTest)
        }.width('100%').padding({ left: 16, right: 16 })
          .backgroundColor($r('sys.color.comp_background_primary')).borderRadius(18)
      }.width('100%').alignItems(HorizontalAlign.Start)
      Column() {
        this.SectionTitle($r('app.string.ui_privacy_local_data'))
        Column() {
          this.ActionRow($r('app.string.ui_diagnostics'), $r('app.string.ui_excludes_file_contents_full_paths_and_lan_addresses'), $r('app.string.ui_copy'), this.onCopyDiagnostics)
          Divider().color($r('sys.color.comp_divider'))
          this.ActionRow($r('app.string.ui_privacy_policy'), $r('app.string.ui_no_account_no_cloud_pairings_stay_on_this_device'), $r('app.string.ui_settings_open'), this.onOpenPrivacy)
        }.width('100%').padding({ left: 16, right: 16 })
          .backgroundColor($r('sys.color.comp_background_primary')).borderRadius(18)
      }.width('100%').alignItems(HorizontalAlign.Start)
    }.width('100%')
  }

  private resolutionLabel(): string {
    if (this.castResolution === '720p') return '720P'
    if (this.castResolution === '2k') return '2K'
    return '1080P'
  }

  @Builder
  private ToggleRow(title: ResourceStr, subtitle: ResourceStr, enabled: boolean, onChange: (value: boolean) => void) {
    Row() {
      Column({ space: 4 }) {
        Text(title).fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_primary'))
        Text(subtitle).fontSize(11).fontColor($r('sys.color.font_secondary'))
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Blank()
      Toggle({ type: ToggleType.Switch, isOn: enabled }).width(46).height(24)
        .selectedColor($r('app.color.accent')).onChange(onChange)
        .accessibilityText(this.localized(title))
        .accessibilityDescription(this.localized(subtitle))
    }.width('100%').height(72)
  }

  @Builder
  private ActionRow(title: ResourceStr, subtitle: ResourceStr, action: ResourceStr, onClick: () => void, destructive: boolean = false) {
    Row() {
      Column({ space: 4 }) {
        Text(title).fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_primary'))
        Text(subtitle).fontSize(11).fontColor($r('sys.color.font_secondary'))
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Blank()
      Button(action).fontSize(12).fontColor(destructive ? $r('app.color.danger') : $r('app.color.accent'))
        .backgroundColor(destructive ? $r('app.color.danger_surface') : $r('app.color.accent_surface'))
        .borderRadius(15).onClick(onClick)
        .accessibilityText(this.localized(title))
    }.width('100%').height(72)
  }

  private receiveDirectoryLabel(): Resource {
    if (!this.downloadDirectoryReady) return $r('app.string.ui_receive_not_ready')
    return this.downloadDirectoryPublic ? $r('app.string.ui_receive_public') :
      $r('app.string.ui_receive_private')
  }

  @Builder
  private NavigationRow(title: ResourceStr, subtitle: ResourceStr, onClick: () => void) {
    Row() {
      Column({ space: 4 }) {
        Text(title).fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_primary'))
        Text(subtitle).fontSize(11).fontColor($r('sys.color.font_secondary'))
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Blank()
      Text('›').fontSize(24).fontColor($r('sys.color.font_secondary'))
    }.width('100%').height(72).onClick(onClick)
      .accessibilityText(this.localized(title)).accessibilityDescription(this.localized(subtitle))
  }
}
