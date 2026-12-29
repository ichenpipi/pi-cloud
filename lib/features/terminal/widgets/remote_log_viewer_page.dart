import 'dart:async';
import 'dart:convert';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';

/// 远程容器与 Systemd 服务日志查看页面（可选实时流式跟踪）
class RemoteLogViewerPage extends StatefulWidget {
  /// 构造远程日志查看页
  const RemoteLogViewerPage({
    super.key,
    required this.title,
    required this.fetchSnapshot,
    this.openLiveStream,
  });

  /// 页面标题
  final String title;

  /// 拉取最近 N 行快照日志回调
  final Future<String> Function(int tailLines) fetchSnapshot;

  /// 可选开启实时流式日志回调
  final Future<SSHSession> Function()? openLiveStream;

  /// 打开远程日志查看页
  static Future<void> open(
    BuildContext context, {
    required String title,
    required Future<String> Function(int tailLines) fetchSnapshot,
    Future<SSHSession> Function()? openLiveStream,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => RemoteLogViewerPage(
          title: title,
          fetchSnapshot: fetchSnapshot,
          openLiveStream: openLiveStream,
        ),
      ),
    );
  }

  @override
  State<RemoteLogViewerPage> createState() => _RemoteLogViewerPageState();
}

/// 远程日志查看页状态类
class _RemoteLogViewerPageState extends State<RemoteLogViewerPage> {
  /// 滚动控制器
  final ScrollController _scrollController = ScrollController();

  /// 日志文本行缓存
  List<String> _lines = <String>[];

  /// 过滤关键字
  String _keyword = '';

  /// 快照行数
  int _tailLines = 150;

  /// 是否正在加载
  bool _loading = true;

  /// 错误消息
  String _error = '';

  /// 是否正在实时跟踪
  bool _streaming = false;

  /// 实时流式会话递增序号，用于识别异步建连完成时是否已被取消或切走
  int _streamSeq = 0;

  /// 活跃实时日志 SSH 会话
  SSHSession? _liveProc;

  /// 实时日志标准输出订阅
  StreamSubscription<String>? _outSub;

  /// 实时日志标准错误订阅
  StreamSubscription<String>? _errSub;

  /// 标准输出跨分包未换行残片缓存
  String _stdoutCarry = '';

  /// 标准错误跨分包未换行残片缓存
  String _stderrCarry = '';

  /// 是否自动跟随滚动到日志底部（用户手动上滑历史时暂停）
  bool _autoScroll = true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScrollChange);
    _loadSnapshot();
  }

  /// 监听用户滚动位置：远离底部时暂停自动滚底，回到底部时恢复跟随
  void _handleScrollChange() {
    if (!_scrollController.hasClients) {
      return;
    }

    final ScrollPosition pos = _scrollController.position;
    final double distanceToBottom = pos.maxScrollExtent - pos.pixels;
    if (_autoScroll && distanceToBottom > 60) {
      setState(() {
        _autoScroll = false;
      });
    } else if (!_autoScroll && distanceToBottom <= 32) {
      setState(() {
        _autoScroll = true;
      });
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScrollChange);
    unawaited(_stopStream());
    _scrollController.dispose();
    super.dispose();
  }

  /// 拉取最近快照日志
  Future<void> _loadSnapshot() async {
    // 停止可能仍在运行或建连中的实时流，避免与快照结果交错
    await _stopStream();
    if (!mounted) {
      return;
    }

    setState(() {
      _loading = true;
      _error = '';
      _autoScroll = true;
    });

    try {
      final String raw = await widget.fetchSnapshot(_tailLines);
      if (mounted) {
        setState(() {
          _lines = const LineSplitter().convert(raw);
          _loading = false;
        });
        _scrollToBottom();
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _loading = false;
        });
      }
    }
  }

  /// 消费单个流分块并保留未遇到换行符的末尾残片，避免跨网络包断行
  void _appendStreamChunk(String chunk, {required bool isStderr}) {
    if (!mounted || chunk.isEmpty) {
      return;
    }

    final String combined = (isStderr ? _stderrCarry : _stdoutCarry) + chunk;
    final List<String> segments = combined.split('\n');
    final String remainder = segments.removeLast();
    if (isStderr) {
      _stderrCarry = remainder;
    } else {
      _stdoutCarry = remainder;
    }

    final List<String> completeLines = segments
        .map(
          (String line) =>
              line.endsWith('\r') ? line.substring(0, line.length - 1) : line,
        )
        .toList();
    if (completeLines.isEmpty) {
      return;
    }

    setState(() {
      _lines.addAll(completeLines);
      if (_lines.length > 2000) {
        _lines.removeRange(0, _lines.length - 2000);
      }
    });
    if (_autoScroll) {
      _scrollToBottom();
    }
  }

  /// 在流结束时把尚未换行的残片补写入日志列表
  void _flushStreamCarries() {
    if (!mounted) {
      return;
    }

    final List<String> tail = <String>[];
    if (_stdoutCarry.isNotEmpty) {
      tail.add(_stdoutCarry);
      _stdoutCarry = '';
    }

    if (_stderrCarry.isNotEmpty) {
      tail.add(_stderrCarry);
      _stderrCarry = '';
    }

    if (tail.isEmpty) {
      return;
    }

    setState(() {
      _lines.addAll(tail);
      if (_lines.length > 2000) {
        _lines.removeRange(0, _lines.length - 2000);
      }
    });
    if (_autoScroll) {
      _scrollToBottom();
    }
  }

  /// 开启实时流式日志跟踪
  Future<void> _startStream() async {
    final Future<SSHSession> Function()? opener = widget.openLiveStream;
    if (opener == null || _streaming) {
      return;
    }

    // 记录本次流启动序号，供异步建连返回后核对是否已被停止或销毁
    final int seq = ++_streamSeq;
    _stdoutCarry = '';
    _stderrCarry = '';
    setState(() {
      _streaming = true;
      _error = '';
      _lines = <String>[];
      _autoScroll = true;
    });

    try {
      final SSHSession proc = await opener();

      // 若等待建连期间页面已销毁、用户已停止流或切换为新请求，则立即释放通道防止远端进程泄漏
      if (!mounted || !_streaming || seq != _streamSeq) {
        try {
          proc.close();
        } catch (_) {
          // 忽略取消建连时的关闭异常
        }
        return;
      }

      _liveProc = proc;

      // 绑定标准输出与标准错误流，实时拼接完整日志行
      _outSub = const Utf8Decoder(allowMalformed: true)
          .bind(proc.stdout)
          .listen((String chunk) => _appendStreamChunk(chunk, isStderr: false));
      _errSub = const Utf8Decoder(allowMalformed: true)
          .bind(proc.stderr)
          .listen((String chunk) => _appendStreamChunk(chunk, isStderr: true));

      // 监听远端通道自然结束，刷新末行残片并复位流状态
      unawaited(
        proc.done.then((_) {
          if (mounted && _liveProc == proc && seq == _streamSeq) {
            _flushStreamCarries();
            setState(() {
              _streaming = false;
            });
          }
        }),
      );
    } catch (error) {
      if (mounted && seq == _streamSeq) {
        setState(() {
          _streaming = false;
          _error = context.l10n.opsStreamStartFailed('$error');
        });
      }
    }
  }

  /// 停止实时流式日志并关闭通道
  Future<void> _stopStream() async {
    // 递增序号使任何在途的异步建连在返回后自动关闭并退出
    _streamSeq += 1;
    await _outSub?.cancel();
    await _errSub?.cancel();
    _outSub = null;
    _errSub = null;
    _stdoutCarry = '';
    _stderrCarry = '';
    try {
      _liveProc?.close();
    } catch (_) {
      // 忽略关闭异常
    }
    _liveProc = null;
    if (mounted && _streaming) {
      setState(() {
        _streaming = false;
      });
    }
  }

  /// 自动滚动到底部查看最新日志
  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final String lowerKey = _keyword.trim().toLowerCase();
    final List<String> visible = lowerKey.isEmpty
        ? _lines
        : _lines
              .where((String line) => line.toLowerCase().contains(lowerKey))
              .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: <Widget>[
          if (widget.openLiveStream != null)
            IconButton(
              tooltip: _streaming
                  ? context.l10n.opsStopStreamTooltip
                  : context.l10n.opsStartStreamTooltip,
              icon: Icon(
                _streaming
                    ? Icons.pause_circle_outline_rounded
                    : Icons.play_circle_outline_rounded,
                color: _streaming ? AppTheme.statusOnline : null,
              ),
              onPressed: _streaming ? _stopStream : _startStream,
            ),
          IconButton(
            tooltip: context.l10n.opsCopyCurrentLogsTooltip,
            icon: const Icon(Icons.copy_all_rounded),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: visible.join('\n')));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      context.l10n.opsCopiedLogLines(visible.length),
                    ),
                  ),
                );
              }
            },
          ),
          IconButton(
            tooltip: context.l10n.opsRefreshSnapshotTooltip,
            icon: const Icon(Icons.refresh_rounded, size: 23),
            onPressed: _loadSnapshot,
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: context.l10n.opsFilterLogsHint,
                      prefixIcon: const Icon(Icons.search_rounded, size: 18),
                      isDense: true,
                    ),
                    onChanged: (String v) => setState(() => _keyword = v),
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButton<int>(
                  value: _tailLines,
                  underline: const SizedBox.shrink(),
                  items: <DropdownMenuItem<int>>[
                    DropdownMenuItem<int>(
                      value: 100,
                      child: Text(context.l10n.opsTailLines(100)),
                    ),
                    DropdownMenuItem<int>(
                      value: 150,
                      child: Text(context.l10n.opsTailLines(150)),
                    ),
                    DropdownMenuItem<int>(
                      value: 500,
                      child: Text(context.l10n.opsTailLines(500)),
                    ),
                  ],
                  onChanged: (int? val) {
                    if (val != null) {
                      setState(() {
                        _tailLines = val;
                      });
                      _loadSnapshot();
                    }
                  },
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error.isNotEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _error,
                        style: const TextStyle(color: AppTheme.statusError),
                      ),
                    ),
                  )
                : Container(
                    color: const Color(0xFF0D1117),
                    child: visible.isEmpty
                        ? Center(
                            child: Text(
                              context.l10n.opsNoLogOutput,
                              style: const TextStyle(color: Color(0xFF8B949E)),
                            ),
                          )
                        : Stack(
                            children: <Widget>[
                              ListView.builder(
                                controller: _scrollController,
                                padding: const EdgeInsets.all(10),
                                itemCount: visible.length,
                                itemBuilder: (BuildContext _, int index) {
                                  return SelectableText(
                                    visible[index],
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 11.5,
                                      height: 1.4,
                                      color: Color(0xFFE6EDF3),
                                    ),
                                  );
                                },
                              ),
                              if (!_autoScroll)
                                Positioned(
                                  right: 12,
                                  bottom: 12,
                                  child: FilledButton.tonalIcon(
                                    onPressed: () {
                                      setState(() {
                                        _autoScroll = true;
                                      });
                                      _scrollToBottom();
                                    },
                                    style: FilledButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.arrow_downward_rounded,
                                      size: 16,
                                    ),
                                    label: Text(
                                      context.l10n.opsLogJumpToBottom,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}
