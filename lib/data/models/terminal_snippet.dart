import '../../core/l10n/app_l10n.dart';
import '../../core/utils/id_generator.dart';
import '../../l10n/generated/app_localizations.dart';
import 'json_field_reader.dart';

/// 指令模板占位符变量定义
class SnippetVariable {
  /// 构造模板变量定义
  const SnippetVariable({required this.name, this.defaultValue = ''});

  /// 变量名称（如 `容器名`、`行数`）
  final String name;

  /// 可选默认值（来自 `{{变量名:默认值}}`）
  final String defaultValue;
}

/// 终端常用指令模型
///
/// 支持 `{{变量名}}` 与 `{{变量名:默认值}}` 模板语法，在执行前可弹窗填空。
class TerminalSnippet {
  /// 构造常用指令
  const TerminalSnippet({
    required this.id,
    required this.title,
    required this.command,
    this.autoExecute = true,
  });

  /// 从 JSON 映射表反序列化常用指令
  factory TerminalSnippet.fromJson(Map<String, dynamic> json) {
    return TerminalSnippet(
      id: JsonFieldReader.requireString(
        json,
        'id',
        modelName: 'TerminalSnippet',
      ),
      title: JsonFieldReader.requireString(
        json,
        'title',
        modelName: 'TerminalSnippet',
      ),
      command: JsonFieldReader.requireString(
        json,
        'command',
        modelName: 'TerminalSnippet',
      ),
      autoExecute: JsonFieldReader.optionalBool(
        json,
        'autoExecute',
        fallback: true,
      ),
    );
  }

  /// 匹配 `{{name}}` 或 `{{name:default}}` 模板占位符的正则表达式
  static final RegExp _variablePattern = RegExp(r'\{\{([^{}:]+?)(?::([^{}]*))?\}\}');

  /// 指令唯一标识
  final String id;

  /// 展示标题
  final String title;

  /// 命令内容（可包含模板占位符）
  final String command;

  /// 点击时是否自动追加换行立即执行
  final bool autoExecute;

  /// 提取当前指令中声明的全部唯一模板变量
  List<SnippetVariable> get variables => extractVariables(command);

  /// 当前指令是否包含模板变量
  bool get hasVariables => variables.isNotEmpty;

  /// 从指令模板文本中提取去重保序的变量列表
  static List<SnippetVariable> extractVariables(String template) {
    final List<SnippetVariable> result = <SnippetVariable>[];
    final Set<String> seenNames = <String>{};

    for (final RegExpMatch match in _variablePattern.allMatches(template)) {
      final String rawName = (match.group(1) ?? '').trim();
      if (rawName.isEmpty || seenNames.contains(rawName)) {
        continue;
      }

      seenNames.add(rawName);
      final String defaultValue = (match.group(2) ?? '').trim();
      result.add(SnippetVariable(name: rawName, defaultValue: defaultValue));
    }

    return result;
  }

  /// 使用用户填写的参数表渲染最终可执行命令
  static String renderCommand(String template, Map<String, String> values) {
    return template.replaceAllMapped(_variablePattern, (Match match) {
      final String rawName = (match.group(1) ?? '').trim();
      final String fallback = (match.group(2) ?? '').trim();
      final String? provided = values[rawName];
      if (provided != null) {
        return provided;
      }

      return fallback;
    });
  }

  /// 序列化为 JSON 映射表
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'command': command,
      'autoExecute': autoExecute,
    };
  }

  /// 返回修改指定字段后的副本
  TerminalSnippet copyWith({
    String? title,
    String? command,
    bool? autoExecute,
  }) {
    return TerminalSnippet(
      id: id,
      title: title ?? this.title,
      command: command ?? this.command,
      autoExecute: autoExecute ?? this.autoExecute,
    );
  }

  /// 首次初始化时提供的默认常用运维指令（按当前应用语言生成）
  static List<TerminalSnippet> defaultPresets([AppLocalizations? l10n]) {
    final AppLocalizations strings = l10n ?? AppL10n.current;
    return <TerminalSnippet>[
      TerminalSnippet(
        id: IdGenerator.uuidV4(),
        title: strings.snippetPresetDockerPs,
        command: 'docker ps --format "table {{.Names}}\\t{{.Status}}\\t{{.Ports}}"',
      ),
      TerminalSnippet(
        id: IdGenerator.uuidV4(),
        title: strings.snippetPresetDockerLogs,
        command: strings.snippetPresetDockerLogsCmd,
      ),
      TerminalSnippet(
        id: IdGenerator.uuidV4(),
        title: strings.snippetPresetSystemdLogs,
        command: strings.snippetPresetSystemdLogsCmd,
      ),
      TerminalSnippet(
        id: IdGenerator.uuidV4(),
        title: strings.snippetPresetDisk,
        command: 'df -h',
      ),
      TerminalSnippet(
        id: IdGenerator.uuidV4(),
        title: strings.snippetPresetMemory,
        command: 'free -h && uptime',
      ),
      TerminalSnippet(
        id: IdGenerator.uuidV4(),
        title: strings.snippetPresetPorts,
        command: 'ss -tulpn',
      ),
      TerminalSnippet(
        id: IdGenerator.uuidV4(),
        title: strings.snippetPresetJournal,
        command: 'journalctl -n 50 --no-pager',
      ),
      TerminalSnippet(
        id: IdGenerator.uuidV4(),
        title: strings.snippetPresetNginxTest,
        command: 'nginx -t',
      ),
    ];
  }
}
