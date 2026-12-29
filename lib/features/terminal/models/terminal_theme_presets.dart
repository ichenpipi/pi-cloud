import 'package:material_ui/material_ui.dart';
import 'package:xterm3/xterm.dart';

import '../../../l10n/generated/app_localizations.dart';

/// 终端配色预设定义
class TerminalThemePreset {
  /// 构造终端配色预设
  const TerminalThemePreset({
    required this.id,
    required this.isLight,
    required this.theme,
  });

  /// 预设唯一标识
  final String id;

  /// 是否为浅色背景主题
  final bool isLight;

  /// 对应的 xterm 配色主题对象
  final TerminalTheme theme;

  /// 获取当前语言下的配色展示名称
  String localizedName(AppLocalizations l10n) {
    if (id == 'obsidian') {
      return l10n.terminalThemeObsidian;
    }
    if (id == 'slate_blue') {
      return l10n.terminalThemeSlateBlue;
    }
    if (id == 'deep_ocean') {
      return l10n.terminalThemeDeepOcean;
    }
    if (id == 'warm_earth') {
      return l10n.terminalThemeWarmEarth;
    }
    if (id == 'clean_light') {
      return l10n.terminalThemeCleanLight;
    }

    return id;
  }
}

/// 终端内置配色方案注册表
final class TerminalThemePresets {
  /// 禁止实例化
  TerminalThemePresets._();

  /// 全部可选的终端配色方案列表
  static const List<TerminalThemePreset> all = <TerminalThemePreset>[
    TerminalThemePreset(
      id: 'obsidian',
      isLight: false,
      theme: TerminalTheme(
        cursor: Color(0xFF58A6FF),
        selection: Color(0x55388BFD),
        foreground: Color(0xFFE6EDF3),
        background: Color(0xFF0D1117),
        black: Color(0xFF21262D),
        red: Color(0xFFFF7B72),
        green: Color(0xFF3FB950),
        yellow: Color(0xFFD29922),
        blue: Color(0xFF58A6FF),
        magenta: Color(0xFFBC8CFF),
        cyan: Color(0xFF39C5CF),
        white: Color(0xFFB1BAC4),
        brightBlack: Color(0xFF6E7681),
        brightRed: Color(0xFFFFA198),
        brightGreen: Color(0xFF56D364),
        brightYellow: Color(0xFFE3B341),
        brightBlue: Color(0xFF79C0FF),
        brightMagenta: Color(0xFFD2A8FF),
        brightCyan: Color(0xFF56D4DD),
        brightWhite: Color(0xFFF0F6FC),
        searchHitBackground: Color(0x88E3B341),
        searchHitBackgroundCurrent: Color(0xCCF0883E),
        searchHitForeground: Color(0xFF0D1117),
      ),
    ),
    TerminalThemePreset(
      id: 'slate_blue',
      isLight: false,
      theme: TerminalTheme(
        cursor: Color(0xFF88C0D0),
        selection: Color(0x5588C0D0),
        foreground: Color(0xFFE5E9F0),
        background: Color(0xFF1F2633),
        black: Color(0xFF2E3440),
        red: Color(0xFFBF616A),
        green: Color(0xFFA3BE8C),
        yellow: Color(0xFFEBCB8B),
        blue: Color(0xFF81A1C1),
        magenta: Color(0xFFB48EAD),
        cyan: Color(0xFF88C0D0),
        white: Color(0xFFD8DEE9),
        brightBlack: Color(0xFF4C566A),
        brightRed: Color(0xFFD08770),
        brightGreen: Color(0xFFB8D4A0),
        brightYellow: Color(0xFFF2D9A2),
        brightBlue: Color(0xFF94B5D4),
        brightMagenta: Color(0xFFC5A3BE),
        brightCyan: Color(0xFF8FBCBB),
        brightWhite: Color(0xFFECEFF4),
        searchHitBackground: Color(0x88EBCB8B),
        searchHitBackgroundCurrent: Color(0xCCD08770),
        searchHitForeground: Color(0xFF1F2633),
      ),
    ),
    TerminalThemePreset(
      id: 'deep_ocean',
      isLight: false,
      theme: TerminalTheme(
        cursor: Color(0xFF2AA198),
        selection: Color(0x552AA198),
        foreground: Color(0xFFB7C9CC),
        background: Color(0xFF00242E),
        black: Color(0xFF073642),
        red: Color(0xFFDC322F),
        green: Color(0xFF859900),
        yellow: Color(0xFFB58900),
        blue: Color(0xFF268BD2),
        magenta: Color(0xFFD33682),
        cyan: Color(0xFF2AA198),
        white: Color(0xFFEEE8D5),
        brightBlack: Color(0xFF586E75),
        brightRed: Color(0xFFCB4B16),
        brightGreen: Color(0xFF9FB426),
        brightYellow: Color(0xFFD9A626),
        brightBlue: Color(0xFF4CA5E6),
        brightMagenta: Color(0xFF6C71C4),
        brightCyan: Color(0xFF4AC2B8),
        brightWhite: Color(0xFFFDF6E3),
        searchHitBackground: Color(0x88B58900),
        searchHitBackgroundCurrent: Color(0xCCCB4B16),
        searchHitForeground: Color(0xFF00242E),
      ),
    ),
    TerminalThemePreset(
      id: 'warm_earth',
      isLight: false,
      theme: TerminalTheme(
        cursor: Color(0xFFFABD2F),
        selection: Color(0x55D79921),
        foreground: Color(0xFFEBDBB2),
        background: Color(0xFF1D2021),
        black: Color(0xFF282828),
        red: Color(0xFFCC241D),
        green: Color(0xFF98971A),
        yellow: Color(0xFFD79921),
        blue: Color(0xFF458588),
        magenta: Color(0xFFB16286),
        cyan: Color(0xFF689D6A),
        white: Color(0xFFA89984),
        brightBlack: Color(0xFF7C6F64),
        brightRed: Color(0xFFFB4934),
        brightGreen: Color(0xFFB8BB26),
        brightYellow: Color(0xFFFABD2F),
        brightBlue: Color(0xFF83A598),
        brightMagenta: Color(0xFFD3869B),
        brightCyan: Color(0xFF8EC07C),
        brightWhite: Color(0xFFFBF1C7),
        searchHitBackground: Color(0x88FABD2F),
        searchHitBackgroundCurrent: Color(0xCCFE8019),
        searchHitForeground: Color(0xFF1D2021),
      ),
    ),
    TerminalThemePreset(
      id: 'clean_light',
      isLight: true,
      theme: TerminalTheme(
        cursor: Color(0xFF0F766E),
        selection: Color(0x440F766E),
        foreground: Color(0xFF1F2937),
        background: Color(0xFFF8FAFC),
        black: Color(0xFF1E293B),
        red: Color(0xFFDC2626),
        green: Color(0xFF15803D),
        yellow: Color(0xFFB45309),
        blue: Color(0xFF1D4ED8),
        magenta: Color(0xFF7E22CE),
        cyan: Color(0xFF0E7490),
        white: Color(0xFF64748B),
        brightBlack: Color(0xFF475569),
        brightRed: Color(0xFFEF4444),
        brightGreen: Color(0xFF16A34A),
        brightYellow: Color(0xFFD97706),
        brightBlue: Color(0xFF2563EB),
        brightMagenta: Color(0xFF9333EA),
        brightCyan: Color(0xFF0891B2),
        brightWhite: Color(0xFF0F172A),
        searchHitBackground: Color(0x88FDE047),
        searchHitBackgroundCurrent: Color(0xCCF59E0B),
        searchHitForeground: Color(0xFF0F172A),
      ),
    ),
  ];

  /// 按预设标识查找终端配色，未命中时回退至默认深色方案
  static TerminalThemePreset resolve(String id) {
    for (final TerminalThemePreset preset in all) {
      if (preset.id == id) {
        return preset;
      }
    }

    return all.first;
  }
}
