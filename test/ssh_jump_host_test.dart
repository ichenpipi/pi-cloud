import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/data/models/ssh_host.dart';
import 'package:pi_cloud_app/features/terminal/data/ssh_client_connector.dart';

SshHost _makeHost(String id, {String? jumpHostId}) {
  return SshHost(
    id: id,
    name: 'Host $id',
    badge: 'SSH',
    colorValue: 0xFF0F766E,
    host: '10.0.0.1',
    port: 22,
    username: 'ops',
    jumpHostId: jumpHostId,
  );
}

void main() {
  group('SshClientConnector.resolveJumpChain 跳板链解析与防环校验', () {
    test('直连与 1–3 跳有效链路按外到内顺序解析', () {
      final SshHost h1 = _makeHost('h1');
      final SshHost h2 = _makeHost('h2', jumpHostId: 'h1');
      final SshHost h3 = _makeHost('h3', jumpHostId: 'h2');
      final SshHost h4 = _makeHost('h4', jumpHostId: 'h3');
      final List<SshHost> all = <SshHost>[h1, h2, h3, h4];

      expect(
        SshClientConnector.resolveJumpChain(target: h1, allHosts: all)
            .map((SshHost h) => h.id)
            .toList(),
        <String>['h1'],
      );
      expect(
        SshClientConnector.resolveJumpChain(target: h2, allHosts: all)
            .map((SshHost h) => h.id)
            .toList(),
        <String>['h1', 'h2'],
      );
      expect(
        SshClientConnector.resolveJumpChain(target: h4, allHosts: all)
            .map((SshHost h) => h.id)
            .toList(),
        <String>['h1', 'h2', 'h3', 'h4'],
      );
    });

    test('检测到自引用或跨节点环路时抛出 cycleDetected 异常', () {
      final SshHost selfLoop = _makeHost('self', jumpHostId: 'self');
      expect(
        () => SshClientConnector.resolveJumpChain(
          target: selfLoop,
          allHosts: <SshHost>[selfLoop],
        ),
        throwsA(
          isA<SshJumpChainException>().having(
            (SshJumpChainException e) => e.code,
            'code',
            SshJumpChainErrorCode.cycleDetected,
          ),
        ),
      );

      final SshHost a = _makeHost('a', jumpHostId: 'b');
      final SshHost b = _makeHost('b', jumpHostId: 'a');
      expect(
        () => SshClientConnector.resolveJumpChain(
          target: a,
          allHosts: <SshHost>[a, b],
        ),
        throwsA(
          isA<SshJumpChainException>().having(
            (SshJumpChainException e) => e.code,
            'code',
            SshJumpChainErrorCode.cycleDetected,
          ),
        ),
      );
    });

    test('跳板层级超过 3 跳上限时抛出 maxHopsExceeded 异常', () {
      final SshHost h1 = _makeHost('h1');
      final SshHost h2 = _makeHost('h2', jumpHostId: 'h1');
      final SshHost h3 = _makeHost('h3', jumpHostId: 'h2');
      final SshHost h4 = _makeHost('h4', jumpHostId: 'h3');
      final SshHost h5 = _makeHost('h5', jumpHostId: 'h4');
      final List<SshHost> all = <SshHost>[h1, h2, h3, h4, h5];

      expect(
        () => SshClientConnector.resolveJumpChain(target: h5, allHosts: all),
        throwsA(
          isA<SshJumpChainException>().having(
            (SshJumpChainException e) => e.code,
            'code',
            SshJumpChainErrorCode.maxHopsExceeded,
          ),
        ),
      );
    });

    test('上游跳板主机缺失时抛出 missingJumpHost 异常', () {
      final SshHost orphan = _makeHost('target', jumpHostId: 'deleted_host');
      expect(
        () => SshClientConnector.resolveJumpChain(
          target: orphan,
          allHosts: <SshHost>[orphan],
        ),
        throwsA(
          isA<SshJumpChainException>().having(
            (SshJumpChainException e) => e.code,
            'code',
            SshJumpChainErrorCode.missingJumpHost,
          ),
        ),
      );
    });
  });

  group('SshClientConnector.canUseAsJumpHost 表单候选过滤', () {
    test('自动排除自身、会形成环路的下游主机及超 3 跳候选', () {
      final SshHost h1 = _makeHost('h1');
      final SshHost h2 = _makeHost('h2', jumpHostId: 'h1');
      final SshHost h3 = _makeHost('h3', jumpHostId: 'h2');
      final SshHost h4 = _makeHost('h4', jumpHostId: 'h3');
      final List<SshHost> all = <SshHost>[h1, h2, h3, h4];

      // 编辑 h1 时，自身与依赖 h1 的 h2/h3/h4 均不可作为 h1 的跳板
      expect(
        SshClientConnector.canUseAsJumpHost(
          editingHostId: 'h1',
          candidate: h1,
          allHosts: all,
        ),
        isFalse,
      );
      expect(
        SshClientConnector.canUseAsJumpHost(
          editingHostId: 'h1',
          candidate: h2,
          allHosts: all,
        ),
        isFalse,
      );

      // 新建主机时，h3（2 跳）作为跳板总计 3 跳合法；h4（3 跳）作为跳板会达 4 跳被拦截
      expect(
        SshClientConnector.canUseAsJumpHost(
          editingHostId: null,
          candidate: h3,
          allHosts: all,
        ),
        isTrue,
      );
      expect(
        SshClientConnector.canUseAsJumpHost(
          editingHostId: null,
          candidate: h4,
          allHosts: all,
        ),
        isFalse,
      );
    });
  });
}
