import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/utils/diagnostic_error_formatter.dart';
import '../../../core/utils/network_input_validators.dart';
import '../../../core/widgets/saved_target_picker_sheet.dart';
import '../../../data/network/online_tool_urls.dart';
import '../services/tcping_service.dart';
import '../widgets/tool_common_widgets.dart';

/// 独立子页：TCPing 本机端口连通与延迟测速
class TcpingToolPage extends ConsumerStatefulWidget {
  /// 构造 TCPing 子页
  const TcpingToolPage({super.key});

  @override
  ConsumerState<TcpingToolPage> createState() => _TcpingToolPageState();
}

/// TCPing 子页状态类
class _TcpingToolPageState extends ConsumerState<TcpingToolPage> {
  /// 目标主机输入框
  final TextEditingController _hostController = TextEditingController();

  /// 目标端口输入框
  final TextEditingController _portController = TextEditingController(
    text: '443',
  );

  /// 探测次数
  int _count = 4;

  /// 是否正在执行探测
  bool _running = false;

  /// 当前探测任务取消令牌
  TcpingCancellationToken? _cancelToken;

  /// 实时探测样本
  List<TcpingSample> _samples = <TcpingSample>[];

  /// 汇总结果
  TcpingSummary? _summary;

  /// 错误提示
  String _error = '';

  @override
  void dispose() {
    _cancelToken?.cancel();
    _hostController.dispose();
    _portController.dispose();
    super.dispose();
  }

  /// 中止当前正在进行的 TCPing 探测
  void _stopTcping() {
    _cancelToken?.cancel();
    if (mounted) {
      setState(() {
        _running = false;
      });
    }
  }

  /// 执行连续 TCPing 端口连通与延迟探测
  Future<void> _runTcping() async {
    if (_running) {
      return;
    }

    final String host = _hostController.text.trim();
    if (!NetworkInputValidators.isValidHostOrIp(host) ||
        !NetworkInputValidators.isValidPort(_portController.text)) {
      setState(() {
        _error = context.l10n.toolsInvalidHostPort;
      });
      return;
    }

    final int port = int.parse(_portController.text.trim());

    final TcpingCancellationToken token = TcpingCancellationToken();
    _cancelToken = token;

    setState(() {
      _running = true;
      _error = '';
      _samples = <TcpingSample>[];
      _summary = null;
    });

    try {
      final TcpingSummary summary = await TcpingService.runTcping(
        host: host,
        port: port,
        count: _count,
        cancellationToken: token,
        onSample: (TcpingSample sample) {
          if (mounted && !token.isCancelled) {
            setState(() {
              _samples = <TcpingSample>[..._samples, sample];
            });
          }
        },
      );
      if (mounted && identical(_cancelToken, token)) {
        setState(() {
          _summary = summary.samples.isNotEmpty ? summary : null;
          _running = false;
        });
      }
    } catch (error) {
      if (mounted && identical(_cancelToken, token)) {
        setState(() {
          _error = DiagnosticErrorFormatter.format(error);
          _running = false;
        });
      }
    } finally {
      if (identical(_cancelToken, token)) {
        _cancelToken = null;
      }
    }
  }

  /// 带入当前主机与端口在工作台打开全球测通页面
  void _openGlobalTcpPing() {
    final int? port = int.tryParse(_portController.text.trim());
    final String url = OnlineToolUrls.buildTcpPingPeUrl(
      host: _hostController.text,
      port: port,
    );
    openOnlineToolInWorkbench(
      context,
      ref,
      title: context.l10n.toolsTabTcpPingPe,
      homeUrl: OnlineToolUrls.tcpPingPeHomeUrl,
      initialUrl: url,
      targetUrlBuilder: (String host, int targetPort) =>
          OnlineToolUrls.buildTcpPingPeUrl(host: host, port: targetPort),
      navigateOnReuse: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final TcpingSummary? summary = _summary;

    return Scaffold(
      appBar: AppBar(title: const Text('TCPing')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _hostController,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          inputFormatters:
                              NetworkInputValidators.hostFormatters(),
                          decoration: InputDecoration(
                            labelText: context.l10n.toolsTargetHostLabel,
                            hintText: 'example.com',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 1,
                        child: TextField(
                          controller: _portController,
                          keyboardType: TextInputType.number,
                          inputFormatters:
                              NetworkInputValidators.portFormatters(),
                          decoration: InputDecoration(
                            labelText: context.l10n.commonPort,
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      OutlinedButton.icon(
                        onPressed: () {
                          showSavedNetworkTargetPicker(
                            context,
                            ref,
                            onSelected: (String host, int port) {
                              _hostController.text = host;
                              _portController.text = '$port';
                            },
                          );
                        },
                        icon: const Icon(
                          Icons.bookmark_border_rounded,
                          size: 18,
                        ),
                        label: Text(context.l10n.toolsPickTargetButton),
                      ),
                      OutlinedButton.icon(
                        onPressed: _openGlobalTcpPing,
                        icon: const Icon(
                          Icons.travel_explore_rounded,
                          size: 18,
                        ),
                        label: Text(context.l10n.toolsOpenTcpPingPeAction),
                      ),
                      DropdownButton<int>(
                        value: _count,
                        underline: const SizedBox.shrink(),
                        items: <DropdownMenuItem<int>>[
                          DropdownMenuItem<int>(
                            value: 4,
                            child: Text(context.l10n.toolsCountTimes(4)),
                          ),
                          DropdownMenuItem<int>(
                            value: 6,
                            child: Text(context.l10n.toolsCountTimes(6)),
                          ),
                          DropdownMenuItem<int>(
                            value: 10,
                            child: Text(context.l10n.toolsCountTimes(10)),
                          ),
                        ],
                        onChanged: _running
                            ? null
                            : (int? value) {
                                if (value != null) {
                                  setState(() {
                                    _count = value;
                                  });
                                }
                              },
                      ),
                      if (_running)
                        FilledButton.tonalIcon(
                          onPressed: _stopTcping,
                          icon: const Icon(Icons.stop_rounded, size: 18),
                          label: Text(context.l10n.commonStop),
                        )
                      else
                        FilledButton.icon(
                          onPressed: _runTcping,
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: Text(context.l10n.toolsStartButton),
                        ),
                    ],
                  ),
                  if (_error.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 10),
                    Text(
                      _error,
                      style: const TextStyle(color: AppTheme.statusError),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (summary != null) ...<Widget>[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      context.l10n.toolsTcpingSummaryTitle(
                        summary.host,
                        summary.port,
                      ),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ToolKeyValueLine(
                      label: context.l10n.toolsSuccessRateLabel,
                      value:
                          '${summary.successCount}/${summary.samples.length}'
                          '${context.l10n.toolsPacketLossSuffix(summary.lossPercent.toStringAsFixed(0))}',
                    ),
                    ToolKeyValueLine(
                      label: context.l10n.toolsLatencyDistLabel,
                      value: summary.avgLatencyMs == null
                          ? context.l10n.toolsAllFailed
                          : context.l10n.toolsLatencyMinAvgMax(
                              summary.minLatencyMs ?? 0,
                              summary.avgLatencyMs!.toStringAsFixed(1),
                              summary.maxLatencyMs ?? 0,
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (_samples.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: <Widget>[
                  for (int i = 0; i < _samples.length; i += 1) ...<Widget>[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      dense: true,
                      leading: Icon(
                        _samples[i].success
                            ? Icons.check_circle_outline_rounded
                            : Icons.error_outline_rounded,
                        color: _samples[i].success
                            ? AppTheme.statusOnline
                            : AppTheme.statusError,
                        size: 20,
                      ),
                      title: Text(
                        context.l10n.toolsTcpHandshakeSeq(_samples[i].sequence),
                      ),
                      subtitle: _samples[i].success
                          ? null
                          : Text(
                              _samples[i].errorMessage,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                      trailing: Text(
                        _samples[i].success
                            ? '${_samples[i].latencyMs} ms'
                            : context.l10n.toolsFailed,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w600,
                          color: _samples[i].success
                              ? AppTheme.statusOnline
                              : AppTheme.statusError,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
