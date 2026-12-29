import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/di_providers.dart';
import '../../core/logging/app_logger.dart';
import '../../core/utils/id_generator.dart';
import '../../core/widgets/reorderable_helpers.dart';
import '../../data/models/registered_domain.dart';
import '../../data/repositories/domain_repository.dart';
import '../../data/network/rdap_models.dart';
import '../../data/network/rdap_whois_service.dart';

/// 批量更新已登记域名信息的执行汇总结果
class DomainBatchRefreshResult {
  /// 构造批量域名更新汇总结果
  const DomainBatchRefreshResult({
    required this.total,
    required this.succeeded,
    required this.failed,
  });

  /// 本次参与更新的域名总数
  final int total;

  /// 查询并更新成功的域名数量
  final int succeeded;

  /// 查询失败的域名数量
  final int failed;
}

/// 正在执行 RDAP/WHOIS 信息刷新的域名 ID 集合控制器
///
/// 供顶栏「更新全部」按钮与域名卡片单条菜单共享刷新状态，避免重复并发查询。
class DomainsRefreshingIdsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    return const <String>{};
  }

  /// 标记一个或多个域名进入刷新状态
  void markAll(Iterable<String> domainIds) {
    final Set<String> next = Set<String>.from(state)..addAll(domainIds);
    if (next.length != state.length) {
      state = Set<String>.unmodifiable(next);
    }
  }

  /// 移除指定域名的刷新状态标记
  void unmark(String domainId) {
    if (!state.contains(domainId)) {
      return;
    }

    final Set<String> next = Set<String>.from(state)..remove(domainId);
    state = Set<String>.unmodifiable(next);
  }
}

/// 已登记域名资产状态控制器
///
/// 负责独立维护域名资产的增删改排、批量导入及按需 RDAP 元信息刷新。
class DomainsNotifier extends AsyncNotifier<List<RegisteredDomain>> {
  /// 串行化持久化写入队列，防止并发更新时互相覆盖本地文件
  Future<void> _mutationQueue = Future<void>.value();

  /// 正在执行中的单条域名 RDAP/WHOIS 刷新任务映射（按 `domainId` 去重复用）
  final Map<String, Future<RegisteredDomain>> _inFlightRefreshes =
      <String, Future<RegisteredDomain>>{};

  @override
  Future<List<RegisteredDomain>> build() async {
    final DomainRepository repo = ref.read(domainRepositoryProvider);
    return repo.loadDomains();
  }

  /// 将涉及读写提交的变更操作排入串行队列执行
  Future<T> _enqueueMutation<T>(Future<T> Function() action) {
    final Future<T> task = _mutationQueue.then((_) => action());
    _mutationQueue = task.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return task;
  }

  /// 新增单条域名记录（已存在相同规范化域名时返回 `false`）
  Future<bool> addDomain({
    required String domain,
    String note = '',
    String registrar = '',
    String dnsProvider = '',
    DateTime? expiresAt,
  }) async {
    final String normalized = RegisteredDomain.normalizeDomain(domain);
    if (!RegisteredDomain.isValidDomain(normalized)) {
      return false;
    }

    return _enqueueMutation<bool>(() async {
      final List<RegisteredDomain> current = await future;
      final bool exists = current.any(
        (RegisteredDomain item) => item.domain == normalized,
      );
      if (exists) {
        return false;
      }

      final RegisteredDomain created = RegisteredDomain(
        id: IdGenerator.uuidV4(),
        domain: normalized,
        order: current.length,
        note: note.trim(),
        registrar: registrar.trim(),
        dnsProvider: dnsProvider.trim(),
        expiresAt: expiresAt,
      );

      await _commit(<RegisteredDomain>[...current, created]);
      return true;
    });
  }

  /// 更新已有域名条目（与其他条目重名时返回 `false`）
  Future<bool> updateDomain(RegisteredDomain updated) async {
    final String normalized = RegisteredDomain.normalizeDomain(updated.domain);
    if (!RegisteredDomain.isValidDomain(normalized)) {
      return false;
    }

    return _enqueueMutation<bool>(() async {
      final List<RegisteredDomain> current = await future;
      final bool conflict = current.any(
        (RegisteredDomain item) =>
            item.id != updated.id && item.domain == normalized,
      );
      if (conflict) {
        return false;
      }

      final List<RegisteredDomain> next = current.map((RegisteredDomain item) {
        if (item.id == updated.id) {
          return updated.copyWith(
            domain: normalized,
            note: updated.note.trim(),
            registrar: updated.registrar.trim(),
            dnsProvider: updated.dnsProvider.trim(),
          );
        }

        return item;
      }).toList();

      await _commit(next);
      return true;
    });
  }

  /// 删除指定域名条目并重排剩余序号
  Future<void> deleteDomain(String domainId) {
    return _enqueueMutation<void>(() async {
      final List<RegisteredDomain> current = await future;
      final List<RegisteredDomain> remaining = current
          .where((RegisteredDomain item) => item.id != domainId)
          .toList();
      if (remaining.length == current.length) {
        return;
      }

      await _commit(_reindex(remaining));
    });
  }

  /// 按拖拽起止下标重排已登记域名顺序并串行落盘
  Future<void> reorderDomains(int oldIndex, int newIndex) {
    return _enqueueMutation<void>(() async {
      final List<RegisteredDomain> current = await future;
      final List<RegisteredDomain>? reordered =
          reorderListItem<RegisteredDomain>(current, oldIndex, newIndex);
      if (reordered == null) {
        return;
      }

      await _commit(reordered);
    });
  }

  /// 批量登记多个候选域名（自动规范化、去重并跳过已存在项），返回实际新增数量
  Future<int> addDomainsBatch(List<String> rawDomains) {
    return _enqueueMutation<int>(() async {
      final List<RegisteredDomain> current = await future;
      final Set<String> existing = current
          .map((RegisteredDomain item) => item.domain)
          .toSet();
      final List<RegisteredDomain> next = List<RegisteredDomain>.from(current);
      int addedCount = 0;

      for (int i = 0; i < rawDomains.length; i += 1) {
        final String normalized = RegisteredDomain.normalizeDomain(
          rawDomains[i],
        );
        if (!RegisteredDomain.isValidDomain(normalized) ||
            existing.contains(normalized)) {
          continue;
        }

        next.add(
          RegisteredDomain(
            id: IdGenerator.uuidV4(),
            domain: normalized,
            order: next.length,
          ),
        );
        existing.add(normalized);
        addedCount += 1;
      }

      if (addedCount > 0) {
        await _commit(next);
      }

      return addedCount;
    });
  }

  /// 按需通过 RDAP/WHOIS 查询并刷新指定域名的注册商、DNS 服务商与到期时间
  ///
  /// 仅覆盖查询返回的非空字段，保留用户手动填写且查询未返回的既有信息；
  /// 若该域名已在刷新中则复用在途任务，避免并发重入导致刷新标记被提前清除。
  Future<RegisteredDomain> refreshFromRdap(String domainId) async {
    final Future<RegisteredDomain>? existingTask = _inFlightRefreshes[domainId];
    if (existingTask != null) {
      return existingTask;
    }

    final List<RegisteredDomain> current = await future;
    RegisteredDomain? target;
    for (final RegisteredDomain item in current) {
      if (item.id == domainId) {
        target = item;
        break;
      }
    }

    if (target == null) {
      throw StateError('Domain entry not found: $domainId');
    }

    // 二次检查避免等待 initial future 期间已有并发任务入表
    final Future<RegisteredDomain>? concurrentTask =
        _inFlightRefreshes[domainId];
    if (concurrentTask != null) {
      return concurrentTask;
    }

    final DomainsRefreshingIdsNotifier refreshingNotifier = ref.read(
      domainsRefreshingIdsProvider.notifier,
    );
    refreshingNotifier.markAll(<String>[domainId]);
    final Future<RegisteredDomain> task = _lookupAndApplySingle(target);
    _inFlightRefreshes[domainId] = task;

    try {
      return await task;
    } finally {
      if (identical(_inFlightRefreshes[domainId], task)) {
        _inFlightRefreshes.remove(domainId);
      }
      if (ref.mounted) {
        refreshingNotifier.unmark(domainId);
      }
    }
  }

  /// 批量通过 RDAP/WHOIS 刷新当前全部未处于刷新状态的已登记域名
  ///
  /// 通过 [maxConcurrency] 限制并发查询路数以降低触发上游限流的风险，
  /// 每完成一条即串行回写持久化，单条失败不中断其余域名更新。
  Future<DomainBatchRefreshResult> refreshAllFromRdap({
    int maxConcurrency = 3,
  }) async {
    final List<RegisteredDomain> current = await future;
    final Set<String> activeIds = ref.read(domainsRefreshingIdsProvider);
    final List<RegisteredDomain> targets = current
        .where(
          (RegisteredDomain item) =>
              !activeIds.contains(item.id) &&
              !_inFlightRefreshes.containsKey(item.id),
        )
        .toList();
    if (targets.isEmpty) {
      return const DomainBatchRefreshResult(total: 0, succeeded: 0, failed: 0);
    }

    final DomainsRefreshingIdsNotifier refreshingNotifier = ref.read(
      domainsRefreshingIdsProvider.notifier,
    );
    refreshingNotifier.markAll(
      targets.map((RegisteredDomain item) => item.id),
    );

    final int effectiveConcurrency = maxConcurrency < 1 ? 1 : maxConcurrency;
    final int workerCount = targets.length < effectiveConcurrency
        ? targets.length
        : effectiveConcurrency;
    int nextIndex = 0;
    int succeeded = 0;
    int failed = 0;

    Future<void> runWorker() async {
      while (nextIndex < targets.length) {
        final RegisteredDomain target = targets[nextIndex];
        nextIndex += 1;

        final Future<RegisteredDomain> task = _lookupAndApplySingle(target);
        _inFlightRefreshes[target.id] = task;
        try {
          await task;
          succeeded += 1;
        } catch (error) {
          failed += 1;
          AppLogger.warn(
            modulePath: 'features/domains',
            className: 'DomainsNotifier',
            methodName: 'refreshAllFromRdap',
            message: 'Failed to refresh domain metadata during batch update.',
            params: <String, Object?>{
              'domain': target.domain,
              'error': error.toString(),
            },
          );
        } finally {
          if (identical(_inFlightRefreshes[target.id], task)) {
            _inFlightRefreshes.remove(target.id);
          }
          if (ref.mounted) {
            refreshingNotifier.unmark(target.id);
          }
        }
      }
    }

    await Future.wait<void>(
      List<Future<void>>.generate(workerCount, (_) => runWorker()),
    );

    return DomainBatchRefreshResult(
      total: targets.length,
      succeeded: succeeded,
      failed: failed,
    );
  }

  /// 执行单条域名的 RDAP/WHOIS 查询，并在串行队列中将结果合并写回最新列表
  Future<RegisteredDomain> _lookupAndApplySingle(
    RegisteredDomain target,
  ) async {
    final RdapLookupResult lookup = await RdapWhoisService.lookupRdap(
      rawInput: target.domain,
    );
    final String inferredDns = RegisteredDomain.inferDnsProviderFromNameservers(
      lookup.nameservers,
    );

    return _enqueueMutation<RegisteredDomain>(() async {
      final List<RegisteredDomain> latest = await future;
      RegisteredDomain? updatedEntry;
      final List<RegisteredDomain> next = latest.map((RegisteredDomain item) {
        if (item.id == target.id) {
          final RegisteredDomain merged = item.copyWith(
            registrar: lookup.registrar.isNotEmpty
                ? lookup.registrar
                : item.registrar,
            dnsProvider: inferredDns.isNotEmpty
                ? inferredDns
                : item.dnsProvider,
            expiresAt: lookup.expiresAt ?? item.expiresAt,
          );
          updatedEntry = merged;
          return merged;
        }

        return item;
      }).toList();

      if (updatedEntry != null) {
        await _commit(next);
        return updatedEntry!;
      }

      return target;
    });
  }

  /// 持久化最新列表并同步内存状态
  Future<void> _commit(List<RegisteredDomain> next) async {
    final List<RegisteredDomain> reindexed = _reindex(next);
    await ref.read(domainRepositoryProvider).saveDomains(reindexed);
    state = AsyncData<List<RegisteredDomain>>(reindexed);
  }

  /// 重新连续编号展示顺序
  List<RegisteredDomain> _reindex(List<RegisteredDomain> input) {
    return <RegisteredDomain>[
      for (int i = 0; i < input.length; i += 1) input[i].copyWith(order: i),
    ];
  }
}

/// 当前正在刷新元信息的域名 ID 集合 Provider
final NotifierProvider<DomainsRefreshingIdsNotifier, Set<String>>
domainsRefreshingIdsProvider =
    NotifierProvider<DomainsRefreshingIdsNotifier, Set<String>>(
      DomainsRefreshingIdsNotifier.new,
    );

/// 已登记域名资产列表 Provider
final AsyncNotifierProvider<DomainsNotifier, List<RegisteredDomain>>
domainsProvider = AsyncNotifierProvider<DomainsNotifier, List<RegisteredDomain>>(
  DomainsNotifier.new,
);
