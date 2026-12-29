import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/di_providers.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/logging/app_logger.dart';
import '../../core/platform/document_picker_channel.dart';
import '../../core/widgets/app_popup_menu.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/reorderable_helpers.dart';
import '../../core/widgets/saved_file_snackbar.dart';
import '../../core/utils/format_utils.dart';
import 'data/sftp_transfer_service.dart';
import '../../data/models/ssh_host.dart';
import 'sftp_text_editor_page.dart';
import 'terminal_session.dart';
import 'widgets/sftp_dialogs.dart';

/// 基于活跃或按需建连 SSH 会话的 SFTP 远程文件浏览与传输页面
///
/// 复用 [TerminalSession] 内的 `SSHClient` 通道；从主机列表直接进入时立即跳转并在页内展示建连进度，
/// 提供目录导航、流式下载导出、流式上传、轻量文本预览以及新建目录、重命名与删除能力。
class SftpBrowserPage extends ConsumerStatefulWidget {
  /// 构造 SFTP 浏览页面
  const SftpBrowserPage({
    super.key,
    required this.host,
    this.initialSession,
    this.connectSession,
    this.initialPath,
  });

  /// 目标 SSH 主机配置
  final SshHost host;

  /// 已建立的活跃 SSH 会话（从终端顶栏进入时直接传入）
  final TerminalSession? initialSession;

  /// 按需建立或重连 SSH 会话的回调（从主机列表直达 SFTP 时传入）
  final Future<TerminalSession> Function()? connectSession;

  /// 可选初始打开目录路径（为空时定位到登录用户主目录）
  final String? initialPath;

  /// 从已有活跃终端会话打开 SFTP 文件管理器
  static Future<void> open(
    BuildContext context,
    TerminalSession session, {
    String? initialPath,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => SftpBrowserPage(
          host: session.host,
          initialSession: session,
          initialPath: initialPath,
        ),
      ),
    );
  }

  /// 从主机列表立即进入 SFTP 页面并在页内异步建立 SSH 连接
  static Future<void> openForHost(
    BuildContext context, {
    required SshHost host,
    required Future<TerminalSession> Function() connectSession,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext _) =>
            SftpBrowserPage(host: host, connectSession: connectSession),
      ),
    );
  }

  @override
  ConsumerState<SftpBrowserPage> createState() => _SftpBrowserPageState();
}

/// SFTP 文件浏览页面状态类
class _SftpBrowserPageState extends ConsumerState<SftpBrowserPage> {
  /// 当前绑定的 SSH 终端会话
  TerminalSession? _session;

  /// 当前远程目录绝对路径
  String _currentPath = '/';

  /// 当前目录条目列表
  List<SftpName> _entries = const <SftpName>[];

  /// 是否正在建立连接或加载目录
  bool _isLoading = true;

  /// 加载阶段的即时状态提示文案
  String _loadingHint = '';

  /// 是否显示以 `.` 开头的隐藏文件
  bool _showHidden = false;

  /// 最近一次加载或操作错误说明
  String _errorMessage = '';

  /// 当前正在执行的上传/下载进度描述（为空表示空闲）
  String _transferLabel = '';

  /// 当前传输进度（`0.0..1.0`，`null` 表示不确定进度）
  double? _transferProgress;

  /// 目录加载请求自增序号，防止慢网络下旧请求覆盖新目录
  int _loadRequestId = 0;

  /// 当前主机的常用快捷目录书签列表
  List<String> _bookmarks = const <String>[];

  @override
  void initState() {
    super.initState();
    _session = widget.initialSession;
    _loadBookmarks();
    _initAndLoad();
  }

  /// 加载当前主机持久化的常用快捷目录书签
  Future<void> _loadBookmarks() async {
    final List<String> saved = await ref
        .read(terminalRepositoryProvider)
        .loadSftpBookmarks(widget.host.id);
    if (mounted) {
      setState(() {
        _bookmarks = saved;
      });
    }
  }

  /// 收藏或取消收藏当前远程目录
  Future<void> _toggleCurrentBookmark() async {
    final List<String> next = List<String>.from(_bookmarks);
    final bool removed;
    if (next.contains(_currentPath)) {
      next.remove(_currentPath);
      removed = true;
    } else {
      next.insert(0, _currentPath);
      removed = false;
    }

    await ref
        .read(terminalRepositoryProvider)
        .saveSftpBookmarks(widget.host.id, next);
    if (mounted) {
      setState(() {
        _bookmarks = next;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            removed
                ? context.l10n.sftpBookmarkRemoved(_currentPath)
                : context.l10n.sftpBookmarkAdded(_currentPath),
          ),
        ),
      );
    }
  }

  /// 弹窗展示当前主机快捷目录书签并支持长按拖拽排序、点击跳转或移除
  Future<void> _openBookmarksSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder: (BuildContext innerContext, StateSetter setSheetState) {
            return SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Row(
                      children: <Widget>[
                        Text(
                          innerContext.l10n.sftpBookmarksTitle,
                          style: Theme.of(innerContext).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () async {
                            Navigator.of(sheetContext).pop();
                            final String? custom =
                                await SftpTextInputDialog.show(
                                  context,
                                  title: context.l10n.sftpJumpPathTitle,
                                  labelText: context.l10n.sftpJumpPathLabel,
                                  initialValue: _currentPath,
                                  confirmLabel:
                                      context.l10n.workbenchNavigateAction,
                                );
                            if (custom != null && custom.isNotEmpty) {
                              await _loadDirectory(custom);
                            }
                          },
                          icon: const Icon(Icons.near_me_outlined, size: 18),
                          label: Text(innerContext.l10n.sftpInputPathButton),
                        ),
                      ],
                    ),
                  ),
                  if (_bookmarks.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(innerContext.l10n.sftpBookmarksEmpty),
                    )
                  else
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight:
                            MediaQuery.of(innerContext).size.height * 0.45,
                      ),
                      child: ReorderableListView.builder(
                        shrinkWrap: true,
                        buildDefaultDragHandles: false,
                        proxyDecorator:
                            (
                              Widget child,
                              int index,
                              Animation<double> animation,
                            ) {
                              return buildAppReorderProxyDecorator(
                                child,
                                index,
                                animation,
                                borderRadius: 12,
                                elevateCard: false,
                              );
                            },
                        onReorderStart: (_) => triggerReorderHaptic(),
                        onReorderItem: (int oldIndex, int newIndex) async {
                          final List<String>? reordered =
                              reorderListItem<String>(
                                _bookmarks,
                                oldIndex,
                                newIndex,
                              );
                          if (reordered == null) {
                            return;
                          }

                          if (mounted) {
                            setState(() {
                              _bookmarks = reordered;
                            });
                          }
                          setSheetState(() {});
                          await ref
                              .read(terminalRepositoryProvider)
                              .saveSftpBookmarks(widget.host.id, reordered);
                        },
                        itemCount: _bookmarks.length,
                        itemBuilder: (BuildContext _, int index) {
                          final String path = _bookmarks[index];
                          return ReorderableDelayedDragStartListener(
                            key: ValueKey<String>('sftp_bm_$path'),
                            index: index,
                            child: ListTile(
                              dense: true,
                              leading: const Icon(
                                Icons.folder_special_outlined,
                              ),
                              title: Text(
                                path,
                                style: const TextStyle(fontFamily: 'monospace'),
                              ),
                              trailing: IconButton(
                                tooltip: innerContext
                                    .l10n
                                    .sftpRemoveBookmarkTooltip,
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () async {
                                  final List<String> next = List<String>.from(
                                    _bookmarks,
                                  )..remove(path);
                                  await ref
                                      .read(terminalRepositoryProvider)
                                      .saveSftpBookmarks(widget.host.id, next);
                                  if (mounted) {
                                    setState(() {
                                      _bookmarks = next;
                                    });
                                  }
                                  if (sheetContext.mounted) {
                                    setSheetState(() {});
                                  }
                                },
                              ),
                              onTap: () {
                                Navigator.of(sheetContext).pop();
                                _loadDirectory(path);
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 8),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// 获取当前可用的已连接会话，未就绪时抛出 [StateError]
  TerminalSession _requireConnectedSession() {
    final TerminalSession? active = _session;
    if (active == null || !active.isConnected) {
      throw StateError(AppL10n.current.terminalSessionNotConnected);
    }

    return active;
  }

  /// 按需建立 SSH 会话、初始化 SFTP 子系统并定位到登录用户主目录
  Future<void> _initAndLoad() async {
    final bool needConnect = _session == null || !_session!.isConnected;
    setState(() {
      _isLoading = true;
      _errorMessage = '';
      _loadingHint = needConnect
          ? AppL10n.current.sftpConnectingTarget(widget.host.connectionSummary)
          : AppL10n.current.sftpOpeningDir;
    });

    try {
      if (needConnect) {
        final Future<TerminalSession> Function()? connector =
            widget.connectSession;
        if (connector == null) {
          throw StateError(AppL10n.current.sftpDisconnectedHint);
        }

        final TerminalSession connected = await connector();
        if (!mounted) {
          return;
        }

        _session = connected;
        if (!connected.isConnected) {
          throw StateError(connected.statusMessage);
        }

        setState(() {
          _loadingHint = AppL10n.current.sftpOpeningDir;
        });
      }

      final TerminalSession session = _requireConnectedSession();
      final String requestedPath = widget.initialPath?.trim() ?? '';
      if (requestedPath.isNotEmpty) {
        await _loadDirectory(requestedPath);
      } else {
        final String homeDir =
            await SftpTransferService.runWithRecovery<String>(
              session,
              (SftpClient sftp) => sftp.absolute('.'),
            );
        await _loadDirectory(homeDir.isNotEmpty ? homeDir : '/');
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = context.l10n.sftpConnectInitFailed('$error');
        });
      }
    }
  }

  /// 加载指定远程目录下的文件与子目录列表（按请求序号丢弃乱序过期结果）
  Future<void> _loadDirectory(String targetPath) async {
    final int requestId = ++_loadRequestId;
    setState(() {
      _isLoading = true;
      _errorMessage = '';
      _loadingHint = AppL10n.current.sftpReadingDir;
    });

    try {
      final TerminalSession session = _requireConnectedSession();
      final List<SftpName> filtered =
          await SftpTransferService.listDirectorySorted(session, targetPath);

      if (mounted && requestId == _loadRequestId) {
        setState(() {
          _currentPath = targetPath;
          _entries = filtered;
          _isLoading = false;
        });
      }
    } catch (error) {
      AppLogger.warn(
        modulePath: 'features/terminal',
        className: '_SftpBrowserPageState',
        methodName: '_loadDirectory',
        message: 'Failed to list remote SFTP directory.',
        params: <String, Object?>{
          'path': targetPath,
          'error': error.toString(),
        },
      );
      if (mounted && requestId == _loadRequestId) {
        setState(() {
          _isLoading = false;
          _errorMessage = context.l10n.sftpReadDirFailed('$error');
        });
      }
    }
  }

  /// 通过原生 SAF 选择手机文件并流式上传至当前远程目录
  Future<void> _handleUploadFile() async {
    if (_transferLabel.isNotEmpty) {
      return;
    }

    PickedCacheFile? picked;
    try {
      picked = await DocumentPickerChannel.pickFileToCache();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.sftpPickFileFailed('$error'))),
        );
      }
      return;
    }

    if (picked == null) {
      return;
    }

    final File localFile = File(picked.path);
    if (!mounted) {
      await _deleteTempFileSafely(localFile);
      return;
    }

    final String remotePath = SftpTransferService.joinPath(
      _currentPath,
      picked.name,
    );
    final int totalSize = picked.size;

    setState(() {
      _transferLabel = context.l10n.sftpUploading(picked!.name);
      _transferProgress = totalSize > 0 ? 0.0 : null;
    });

    try {
      final TerminalSession session = _requireConnectedSession();
      await SftpTransferService.uploadFile(
        session: session,
        localFile: localFile,
        remotePath: remotePath,
        totalSize: totalSize,
        onProgress: (double progress) {
          if (mounted) {
            setState(() {
              _transferProgress = progress;
            });
          }
        },
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.sftpUploaded(picked.name))),
        );
      }
      await _loadDirectory(_currentPath);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.sftpUploadFailed('$error'))),
        );
      }
    } finally {
      await _deleteTempFileSafely(localFile);
      if (mounted) {
        setState(() {
          _transferLabel = '';
          _transferProgress = null;
        });
      }
    }
  }

  /// 安全删除本地临时缓存文件
  Future<void> _deleteTempFileSafely(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // 忽略临时文件清理异常
    }
  }

  /// 流式下载远程文件并保存至默认下载目录 `Download/PiCloud`
  Future<void> _handleDownloadFile(SftpName item) async {
    if (_transferLabel.isNotEmpty) {
      return;
    }

    final String remotePath = SftpTransferService.joinPath(
      _currentPath,
      item.filename,
    );
    final int totalSize = item.attr.size ?? 0;

    setState(() {
      _transferLabel = context.l10n.sftpDownloading(item.filename);
      _transferProgress = totalSize > 0 ? 0.0 : null;
    });

    try {
      final TerminalSession session = _requireConnectedSession();
      final SavedDownloadFile? saved =
          await SftpTransferService.downloadToLocal(
            session: session,
            remotePath: remotePath,
            fileName: item.filename,
            totalSize: totalSize,
            onProgress: (double progress) {
              if (mounted) {
                setState(() {
                  _transferProgress = progress;
                });
              }
            },
          );
      if (saved != null && mounted) {
        showSavedDownloadSnackBar(
          context: context,
          saved: saved,
          shareText: AppL10n.current.sftpDownloadShareText(saved.displayName),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.workbenchDownloadFailed('$error'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _transferLabel = '';
          _transferProgress = null;
        });
      }
    }
  }

  /// 预览轻量远程文本文件（限制 512 KB 以内）
  Future<void> _handlePreviewTextFile(SftpName item) async {
    final int fileSize = item.attr.size ?? 0;
    if (fileSize > SftpTransferService.maxPreviewBytes) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.sftpFileTooLargeToEdit)),
      );
      return;
    }

    final String remotePath = SftpTransferService.joinPath(
      _currentPath,
      item.filename,
    );
    setState(() {
      _transferLabel = context.l10n.sftpReadingFile(item.filename);
      _transferProgress = null;
    });

    try {
      final TerminalSession session = _requireConnectedSession();
      final String content = await SftpTransferService.readTextPreview(
        session: session,
        remotePath: remotePath,
      );
      if (!mounted) {
        return;
      }

      setState(() {
        _transferLabel = '';
      });

      final bool? changed = await SftpTextEditorPage.open(
        context,
        session: session,
        remotePath: remotePath,
        fileName: item.filename,
        initialContent: content,
      );
      if (changed == true && mounted) {
        await _loadDirectory(_currentPath);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.sftpReadFileFailed('$error'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _transferLabel = '';
          _transferProgress = null;
        });
      }
    }
  }

  /// 在当前目录新建子文件夹
  Future<void> _handleCreateFolder() async {
    final String? name = await SftpTextInputDialog.show(
      context,
      title: context.l10n.sftpNewFolderTitle,
      labelText: context.l10n.sftpFolderNameLabel,
      confirmLabel: context.l10n.commonCreate,
    );
    if (name == null || name.isEmpty || !mounted) {
      return;
    }

    try {
      final TerminalSession session = _requireConnectedSession();
      final String target = SftpTransferService.joinPath(_currentPath, name);
      await SftpTransferService.runWithRecovery<void>(
        session,
        (SftpClient sftp) => sftp.mkdir(target),
      );
      await _loadDirectory(_currentPath);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.sftpCreateFolderFailed('$error')),
          ),
        );
      }
    }
  }

  /// 重命名远程文件或文件夹
  Future<void> _handleRename(SftpName item) async {
    final String? newName = await SftpTextInputDialog.show(
      context,
      title: context.l10n.sftpRenameTitle,
      labelText: context.l10n.sftpNewNameLabel,
      initialValue: item.filename,
      confirmLabel: context.l10n.commonSave,
    );
    if (newName == null ||
        newName.isEmpty ||
        newName == item.filename ||
        !mounted) {
      return;
    }

    try {
      final TerminalSession session = _requireConnectedSession();
      await SftpTransferService.runWithRecovery<void>(
        session,
        (SftpClient sftp) => sftp.rename(
          SftpTransferService.joinPath(_currentPath, item.filename),
          SftpTransferService.joinPath(_currentPath, newName),
        ),
      );
      await _loadDirectory(_currentPath);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.sftpRenameFailed('$error'))),
        );
      }
    }
  }

  /// 复制指定条目远程绝对路径至剪贴板
  Future<void> _handleCopyPath(String remotePath) async {
    await Clipboard.setData(ClipboardData(text: remotePath));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.sftpPathCopied(remotePath))),
      );
    }
  }

  /// 修改远程文件或目录 Unix 权限（chmod）
  Future<void> _handleChmod(SftpName item) async {
    final int currentBits = (item.attr.mode?.value ?? 0x1A4) & 0x1FF;
    final int? updatedBits = await SftpChmodDialog.show(
      context,
      fileName: item.filename,
      initialModeBits: currentBits,
    );
    if (updatedBits == null || !mounted) {
      return;
    }

    try {
      final TerminalSession session = _requireConnectedSession();
      final String targetPath = SftpTransferService.joinPath(
        _currentPath,
        item.filename,
      );
      await SftpTransferService.changePermissions(
        session: session,
        remotePath: targetPath,
        modeBits: updatedBits,
      );
      if (mounted) {
        final String octal = updatedBits.toRadixString(8).padLeft(3, '0');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.sftpChmodUpdated(item.filename, octal)),
          ),
        );
      }
      await _loadDirectory(_currentPath);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.sftpChmodFailed('$error'))),
        );
      }
    }
  }

  /// 二次确认后删除远程文件或递归删除目录
  Future<void> _handleDelete(SftpName item) async {
    final bool isDir = item.attr.isDirectory && !item.attr.isSymbolicLink;
    final bool confirmed = await showDestructiveConfirmDialog(
      context: context,
      title: isDir
          ? context.l10n.sftpDeleteDirTitle
          : context.l10n.sftpDeleteFileTitle,
      content: isDir
          ? context.l10n.sftpDeleteDirContent(item.filename)
          : context.l10n.sftpDeleteFileContent(item.filename),
      confirmLabel: context.l10n.sftpConfirmDelete,
    );
    if (!confirmed || !mounted) {
      return;
    }

    setState(() {
      _transferLabel = context.l10n.sftpDeleting(item.filename);
      _transferProgress = null;
    });

    try {
      final TerminalSession session = _requireConnectedSession();
      final String targetPath = SftpTransferService.joinPath(
        _currentPath,
        item.filename,
      );
      final int removed = await SftpTransferService.deleteRecursive(
        session: session,
        remotePath: targetPath,
        isDirectory: isDir,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.sftpDeletedCount(item.filename, removed),
            ),
          ),
        );
      }
      await _loadDirectory(_currentPath);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.sftpDeleteFailed('$error'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _transferLabel = '';
          _transferProgress = null;
        });
      }
    }
  }

  /// 处理条目点击：目录直接进入，符号链接解析目标类型后再决定进入目录或预览文本
  Future<void> _handleEntryTap(SftpName item) async {
    final String targetPath = SftpTransferService.joinPath(
      _currentPath,
      item.filename,
    );
    if (item.attr.isDirectory) {
      await _loadDirectory(targetPath);
      return;
    }

    if (item.attr.isSymbolicLink && _session != null) {
      final bool pointsToDir = await SftpTransferService.isSymlinkDirectory(
        _session!,
        targetPath,
      );
      if (pointsToDir) {
        await _loadDirectory(targetPath);
        return;
      }
    }

    await _handlePreviewTextFile(item);
  }

  @override
  Widget build(BuildContext context) {
    final List<SftpName> visibleEntries = _showHidden
        ? _entries
        : _entries
              .where((SftpName item) => !item.filename.startsWith('.'))
              .toList();

    final bool canGoParent = _currentPath != '/';
    final bool isConnected = _session?.isConnected ?? false;

    return PopScope(
      canPop: !canGoParent,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop && canGoParent) {
          _loadDirectory(SftpTransferService.parentPath(_currentPath));
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: context.l10n.commonBack,
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Text('SFTP - ${widget.host.displayTitle}'),
          actions: <Widget>[
            IconButton(
              tooltip: context.l10n.sftpUploadTooltip,
              icon: const Icon(Icons.upload_file_rounded),
              onPressed: (_transferLabel.isEmpty && isConnected)
                  ? _handleUploadFile
                  : null,
            ),
            IconButton(
              tooltip: context.l10n.sftpNewFolderTitle,
              icon: const Icon(Icons.create_new_folder_outlined, size: 21),
              onPressed: isConnected ? _handleCreateFolder : null,
            ),
            PopupMenuButton<String>(
              iconSize: 22,
              onSelected: (String action) {
                if (action == 'toggle_hidden') {
                  setState(() {
                    _showHidden = !_showHidden;
                  });
                } else if (action == 'refresh') {
                  _loadDirectory(_currentPath);
                } else if (action == 'root') {
                  _loadDirectory('/');
                }
              },
              itemBuilder: (BuildContext menuContext) {
                return <PopupMenuEntry<String>>[
                  buildAppPopupMenuItem<String>(
                    value: 'toggle_hidden',
                    icon: _showHidden
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    label: _showHidden
                        ? menuContext.l10n.sftpHideDotfiles
                        : menuContext.l10n.sftpShowHiddenFiles,
                  ),
                  buildAppPopupMenuItem<String>(
                    value: 'root',
                    icon: Icons.home_outlined,
                    label: menuContext.l10n.sftpJumpRoot,
                  ),
                  buildAppPopupMenuItem<String>(
                    value: 'refresh',
                    icon: Icons.refresh_rounded,
                    label: menuContext.l10n.sftpRefreshDir,
                  ),
                ];
              },
            ),
          ],
        ),
        body: Column(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                border: Border(
                  bottom: BorderSide(
                    color: Theme.of(
                      context,
                    ).colorScheme.outlineVariant.withValues(alpha: 0.4),
                    width: 0.6,
                  ),
                ),
              ),
              child: Row(
                children: <Widget>[
                  IconButton(
                    tooltip: context.l10n.sftpParentDirTooltip,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.arrow_upward_rounded, size: 20),
                    onPressed: canGoParent
                        ? () => _loadDirectory(
                            SftpTransferService.parentPath(_currentPath),
                          )
                        : null,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      reverse: true,
                      child: Text(
                        _currentPath,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: _bookmarks.contains(_currentPath)
                        ? context.l10n.sftpUnbookmarkCurrent
                        : context.l10n.sftpBookmarkCurrent,
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      _bookmarks.contains(_currentPath)
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 20,
                      color: _bookmarks.contains(_currentPath)
                          ? Theme.of(context).colorScheme.primary
                          : null,
                    ),
                    onPressed: _toggleCurrentBookmark,
                  ),
                  IconButton(
                    tooltip: context.l10n.sftpBookmarksTooltip,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.bookmarks_outlined, size: 19),
                    onPressed: _openBookmarksSheet,
                  ),
                  IconButton(
                    tooltip: context.l10n.sftpCopyCurrentPathTooltip,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    onPressed: () => _handleCopyPath(_currentPath),
                  ),
                ],
              ),
            ),
            if (_transferLabel.isNotEmpty)
              Container(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                color: Theme.of(
                  context,
                ).colorScheme.primaryContainer.withValues(alpha: 0.35),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _transferLabel,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(value: _transferProgress),
                  ],
                ),
              ),
            Expanded(
              child: _isLoading
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const CircularProgressIndicator(),
                          const SizedBox(height: 14),
                          Text(
                            _loadingHint,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    )
                  : _errorMessage.isNotEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(_errorMessage, textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            FilledButton.tonal(
                              onPressed: () {
                                if (!isConnected) {
                                  _initAndLoad();
                                } else {
                                  _loadDirectory(_currentPath);
                                }
                              },
                              child: Text(context.l10n.commonRetry),
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () => _loadDirectory(_currentPath),
                      child: visibleEntries.isEmpty
                          ? ListView(
                              children: <Widget>[
                                const SizedBox(height: 96),
                                Center(child: Text(context.l10n.sftpEmptyDir)),
                              ],
                            )
                          : ListView.separated(
                              itemCount: visibleEntries.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1, indent: 56),
                              itemBuilder: (BuildContext context, int index) {
                                final SftpName item = visibleEntries[index];
                                final bool isDir = item.attr.isDirectory;
                                final bool isLink = item.attr.isSymbolicLink;
                                final String modTime =
                                    SftpTransferService.formatModifyTime(
                                      item.attr.modifyTime,
                                    );
                                final String octal =
                                    SftpTransferService.formatOctalMode(
                                      item.attr.mode,
                                    );
                                final String meta = isDir
                                    ? '$octal${modTime.isNotEmpty ? '  $modTime' : ''}'
                                    : '${FormatUtils.formatBytes(item.attr.size)}  $octal'
                                          '${modTime.isNotEmpty ? '  $modTime' : ''}';
                                final String fullPath =
                                    SftpTransferService.joinPath(
                                      _currentPath,
                                      item.filename,
                                    );

                                return ListTile(
                                  dense: true,
                                  leading: Icon(
                                    isDir
                                        ? Icons.folder_rounded
                                        : (isLink
                                              ? Icons.link_rounded
                                              : Icons
                                                    .insert_drive_file_outlined),
                                    color: isDir
                                        ? Theme.of(context).colorScheme.primary
                                        : Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                  ),
                                  title: Text(
                                    item.filename,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: meta.isNotEmpty
                                      ? Text(
                                          meta,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.bodySmall,
                                        )
                                      : null,
                                  onTap: () => _handleEntryTap(item),
                                  trailing: PopupMenuButton<String>(
                                    onSelected: (String action) {
                                      if (action == 'preview') {
                                        _handlePreviewTextFile(item);
                                      } else if (action == 'download') {
                                        _handleDownloadFile(item);
                                      } else if (action == 'copy_path') {
                                        _handleCopyPath(fullPath);
                                      } else if (action == 'chmod') {
                                        _handleChmod(item);
                                      } else if (action == 'rename') {
                                        _handleRename(item);
                                      } else if (action == 'delete') {
                                        _handleDelete(item);
                                      }
                                    },
                                    itemBuilder: (BuildContext menuContext) {
                                      return <PopupMenuEntry<String>>[
                                        if (!isDir) ...<PopupMenuEntry<String>>[
                                          buildAppPopupMenuItem<String>(
                                            value: 'preview',
                                            icon: Icons.edit_note_rounded,
                                            label: menuContext
                                                .l10n
                                                .sftpMenuViewEdit,
                                          ),
                                          buildAppPopupMenuItem<String>(
                                            value: 'download',
                                            icon: Icons.download_rounded,
                                            label: menuContext
                                                .l10n
                                                .sftpMenuDownloadExport,
                                          ),
                                        ],
                                        buildAppPopupMenuItem<String>(
                                          value: 'copy_path',
                                          icon: Icons.copy_rounded,
                                          label:
                                              menuContext.l10n.sftpMenuCopyPath,
                                        ),
                                        buildAppPopupMenuItem<String>(
                                          value: 'chmod',
                                          icon: Icons
                                              .admin_panel_settings_outlined,
                                          label: menuContext.l10n.sftpMenuChmod,
                                        ),
                                        buildAppPopupMenuItem<String>(
                                          value: 'rename',
                                          icon: Icons.drive_file_rename_outline,
                                          label:
                                              menuContext.l10n.sftpRenameTitle,
                                        ),
                                        const PopupMenuDivider(),
                                        buildAppPopupMenuItem<String>(
                                          value: 'delete',
                                          icon: Icons.delete_outline_rounded,
                                          label: menuContext.l10n.commonDelete,
                                          destructive: true,
                                        ),
                                      ];
                                    },
                                  ),
                                );
                              },
                            ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
