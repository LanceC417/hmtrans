// 外观偏好各自持久化，应用失败向调用者抛出，避免界面假成功。
import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { i18n } from '@kit.LocalizationKit';
export class AppearanceSettings {
  static read(ctx: common.UIAbilityContext, key: string, fallback: string): string {
    const stored = preferences.getPreferencesSync(ctx, { name: 'appearance_settings' }).getSync(key, fallback);
    if (typeof stored !== 'string') return fallback;
    const allowed = key === 'appearance_theme' ? ['system', 'light', 'dark'] : ['default', 'zh-Hans', 'en'];
    return allowed.indexOf(stored) >= 0 ? stored : fallback;
  }
  static async save(ctx: common.UIAbilityContext, key: string, value: string): Promise<void> {
    const allowed = key === 'appearance_theme' ? ['system', 'light', 'dark'] : ['default', 'zh-Hans', 'en'];
    if ((key !== 'appearance_theme' && key !== 'appearance_language') || allowed.indexOf(value) < 0) {
      throw new Error('Invalid appearance preference');
    }
    const prefs = preferences.getPreferencesSync(ctx, { name: 'appearance_settings' });
    const previous = prefs.getSync(key, key === 'appearance_theme' ? 'system' : 'default');
    prefs.putSync(key, value);
    try { await prefs.flush(); }
    catch (_) { prefs.putSync(key, previous); throw new Error('Appearance preference persistence failed'); }
    if (key === 'appearance_theme') {
      ctx.getApplicationContext().setColorMode(value === 'light' ? ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT :
        value === 'dark' ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK : ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } else { i18n.System.setAppPreferredLanguage(value); }
  }
  static restore(ctx: common.UIAbilityContext): void {
    try {
      const theme = AppearanceSettings.read(ctx, 'appearance_theme', '');
      if (theme !== '') ctx.getApplicationContext().setColorMode(theme === 'light' ? ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT :
        theme === 'dark' ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK : ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
      i18n.System.setAppPreferredLanguage(AppearanceSettings.read(ctx, 'appearance_language', 'default'));
    } catch (err) { console.error('Appearance restore failed: ' + String(err)); }
  }
}
