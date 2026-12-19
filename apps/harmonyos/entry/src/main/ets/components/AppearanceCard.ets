// 统一外观卡片：文字与箭头打开原生菜单，主题和语言独立保存，只有展开菜单呈现沉浸光感。
import { common } from '@kit.AbilityKit';
import { uiMaterial } from '@kit.ArkUI';
import { AppearanceSettings } from '../common/AppearanceSettings';
interface AppearanceChoice {
  value: string;
  label: ResourceStr;
}

function appearanceMenuOptions(): MenuOptions {
  const options: MenuOptions = { placement: Placement.Bottom };
  try {
    if (uiMaterial.isImmersiveMaterialSupported()) {
      options.systemMaterial = new uiMaterial.ImmersiveMaterial({ style: uiMaterial.ImmersiveStyle.THICK });
    }
  } catch (_) {}
  return options;
}

function themeOptions(): AppearanceChoice[] {
  return [
    { value: 'system', label: $r('app.string.appearance_system') },
    { value: 'light', label: $r('app.string.appearance_light') },
    { value: 'dark', label: $r('app.string.appearance_dark') }
  ];
}

function languageOptions(): AppearanceChoice[] {
  return [
    { value: 'default', label: $r('app.string.appearance_system') },
    { value: 'zh-Hans', label: '简体中文' },
    { value: 'en', label: 'English' }
  ];
}

@ComponentV2
export struct AppearanceCard {
  @Param initialTheme: string = 'system';
  @Event onThemeChanged: (mode: string) => void = (_mode: string) => {};
  @Local theme: string = 'system';
  @Local language: string = 'default';
  @Local busy: boolean = false;
  aboutToAppear(): void {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      this.theme = AppearanceSettings.read(ctx, 'appearance_theme', this.initialTheme);
      this.language = AppearanceSettings.read(ctx, 'appearance_language', 'default');
    } catch (_) { this.feedback('无法读取外观设置 / Unable to read appearance settings'); }
  }
  private feedback(message: string): void {
    try { this.getUIContext().getPromptAction().showToast({ message: message }); } catch (_) {}
  }
  private async choose(key: string, value: string): Promise<void> {
    if (this.busy) return;
    this.busy = true;
    try {
      await AppearanceSettings.save(this.getUIContext().getHostContext() as common.UIAbilityContext, key, value);
      if (key === 'appearance_theme') { this.theme = value; this.onThemeChanged(value); }
      else { this.language = value; if (value === 'default') this.feedback('跟随系统将在重启后完整生效 / Restart to fully follow system language'); }
    } catch (_) { this.feedback('外观设置未能生效 / Unable to apply appearance settings'); }
    finally { this.busy = false; }
  }
  private selectedLabel(options: AppearanceChoice[], selected: string): ResourceStr {
    return options.find((option: AppearanceChoice) => option.value === selected)?.label ?? options[0].label;
  }

  private accessibilityLabel(label: ResourceStr): string {
    if (typeof label === 'string') return label;
    try { return this.getUIContext().getHostContext()!.resourceManager.getStringSync(label.id); }
    catch (_) { return ''; }
  }

  @Builder
  private ChoiceMenu(options: AppearanceChoice[], key: string) {
    Menu() {
      ForEach(options, (item: AppearanceChoice) => {
        MenuItem({ content: item.label })
          .selected(item.value === (key === 'appearance_theme' ? this.theme : this.language))
          .selectIcon(true)
          .onClick(() => { void this.choose(key, item.value); })
      }, (item: AppearanceChoice): string => item.value)
    }
  }

  @Builder
  private ChoiceRow(title: Resource, options: AppearanceChoice[], selected: string, key: string) {
    Row() {
      Text(title).fontSize(16).fontColor($r('sys.color.font_primary')).layoutWeight(1)
      Row({ space: 6 }) {
        Text(this.selectedLabel(options, selected)).fontSize(14).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.accent_strong')).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        SymbolGlyph($r('sys.symbol.arrowtriangle_down_fill')).fontSize(8)
          .fontColor([$r('app.color.accent_strong')]).renderingStrategy(SymbolRenderingStrategy.SINGLE)
      }
      // 保留 44vp 可点高度，触发区不绘制胶囊、边框或材质底。
      .height(44).padding({ left: 8, right: 8 }).enabled(!this.busy)
      .bindMenu(this.ChoiceMenu(options, key), appearanceMenuOptions())
      .accessibilityGroup(true).accessibilityRole(AccessibilityRoleType.BUTTON)
      .accessibilityText(this.accessibilityLabel(title) + ': ' + this.accessibilityLabel(this.selectedLabel(options, selected)))
    }.height(56).width('100%').padding({ left: 16, right: 8 })
  }

  build() {
    Column() {
      Text($r('app.string.appearance_section')).fontSize(13).fontColor($r('sys.color.font_secondary'))
        .width('100%').margin({ bottom: 8 })
      Column() {
        this.ChoiceRow($r('app.string.appearance_theme'), themeOptions(), this.theme, 'appearance_theme')
        Divider().color($r('sys.color.comp_divider')).margin({ left: 16, right: 16 })
        this.ChoiceRow($r('app.string.appearance_language'), languageOptions(), this.language, 'appearance_language')
      }.width('100%').backgroundColor($r('sys.color.comp_background_primary')).borderRadius(18)
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}
