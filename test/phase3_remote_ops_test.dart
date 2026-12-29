import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/features/terminal/data/remote_docker_service.dart';
import 'package:pi_cloud_app/features/terminal/data/remote_schedules_service.dart';
import 'package:pi_cloud_app/features/terminal/data/remote_ssh_exec.dart';
import 'package:pi_cloud_app/features/terminal/data/remote_system_service.dart';
import 'package:pi_cloud_app/features/terminal/data/remote_systemd_service.dart';
import 'package:pi_cloud_app/features/terminal/models/remote_ops_models.dart';

void main() {
  group('RemoteOps 模块命令转义、提权与解析', () {
    test('shellQuote 应安全转义单引号与特殊元字符', () {
      expect(RemoteSshExec.shellQuote('nginx'), "'nginx'");
      expect(
        RemoteSshExec.shellQuote("a'b; rm -rf /"),
        "'a'\\''b; rm -rf /'",
      );
      expect(RemoteSystemdService.normalizeServiceUnit('nginx'), 'nginx.service');
      expect(
        RemoteSystemdService.normalizeServiceUnit('docker.service'),
        'docker.service',
      );
    });

    test('sudo 提权命令不应将环境变量置于 sh 之前且用户 Crontab 命令不含用户名注入', () {
      final String sudoPorts = RemoteSshExec.buildEffectiveCommand(
        RemoteSystemService.listListeningPortsCommand,
        useSudo: true,
      );
      expect(sudoPorts, startsWith('sudo -n sh -c \'LC_ALL=C; export LC_ALL;'));
      expect(sudoPorts.contains('sudo -n LC_ALL=C'), isFalse);

      final String sudoTimers = RemoteSshExec.buildEffectiveCommand(
        RemoteSchedulesService.timersCommand,
        useSudo: true,
      );
      expect(sudoTimers, startsWith('sudo -n sh -c \'LC_ALL=C; export LC_ALL;'));
      expect(sudoTimers.contains('sudo -n LC_ALL=C'), isFalse);

      final String sudoScan = RemoteSshExec.buildEffectiveCommand(
        RemoteSystemService.buildScanTopDirectoriesCommand('/var/log'),
        useSudo: true,
      );
      expect(sudoScan, startsWith('sudo -n sh -c \'LC_ALL=C; export LC_ALL;'));
      expect(sudoScan.contains('sudo -n LC_ALL=C'), isFalse);

      // 用户 Crontab 远端命令应为固定常量，不含任何用户名拼接
      final String userCronCmd = RemoteSchedulesService.buildUserCronCommand();
      expect(
        userCronCmd,
        'sh -c \'LC_ALL=C; export LC_ALL; crontab -l 2>/dev/null || true\'',
      );

      // 本地分节头拼装应对含 Shell 注入载荷和换行符的用户名保持安全隔离
      const String maliciousUser = "ops'; rm -rf /; \$(id)\nfake";
      final String assembled = RemoteSchedulesService.assembleUserCronSection(
        maliciousUser,
        '0 4 * * * /usr/local/bin/backup.sh\n',
      );
      final List<CronJobEntry> parsed =
          RemoteSchedulesService.parseCrontabSectionsOutput(assembled);
      expect(parsed.length, 1);
      expect(parsed.first.source, "ops'; rm -rf /; \$(id)fake");
      expect(parsed.first.schedule, '0 4 * * *');
      expect(parsed.first.command, '/usr/local/bin/backup.sh');
    });

    test('正确解析 docker ps 与 docker stats JSON 行输出', () {
      const String psOutput = '''
{"ID":"abc123","Names":"authelia","Image":"authelia/authelia:latest","State":"running","Status":"Up 12 days","Ports":"127.0.0.1:9091->9091/tcp"}
{"ID":"def456","Names":"backup-job","Image":"alpine:3.20","State":"exited","Status":"Exited (0) 2 hours ago","Ports":""}
''';
      final List<DockerContainerInfo> containers =
          RemoteDockerService.parseDockerPsJsonLines(psOutput);
      expect(containers.length, 2);
      expect(containers[0].name, 'authelia');
      expect(containers[0].isRunning, isTrue);
      expect(containers[1].name, 'backup-job');
      expect(containers[1].isRunning, isFalse);

      const String statsOutput = '''
{"Name":"authelia","CPUPerc":"0.45%","MemUsage":"38.5MiB / 2GiB"}
''';
      final Map<String, DockerContainerStats> stats =
          RemoteDockerService.parseDockerStatsJsonLines(statsOutput);
      expect(stats['authelia']?.cpuPercent, '0.45%');
      expect(stats['authelia']?.memoryUsage, '38.5MiB / 2GiB');
    });

    test('正确解析 systemctl show 与 list-units 输出', () {
      const String showOutput = '''
Id=nginx.service
ActiveState=active
SubState=running
UnitFileState=enabled
Description=A high performance web server
MemoryCurrent=12582912

Id=redis.service
ActiveState=failed
SubState=failed
UnitFileState=enabled
Description=Redis Server
MemoryCurrent=18446744073709551615
''';
      final List<SystemdUnitInfo> units =
          RemoteSystemdService.parseSystemdShowOutput(showOutput);
      expect(units.length, 2);
      expect(units[0].shortName, 'nginx');
      expect(units[0].isActive, isTrue);
      expect(units[0].memoryBytes, 12582912);
      expect(units[1].shortName, 'redis');
      expect(units[1].isFailed, isTrue);
      expect(units[1].memoryBytes, isNull);

      const String listOutput = '''
nginx.service loaded active running A high performance web server
docker.service loaded active running Docker Application Container Engine
''';
      final List<DiscoveredSystemdUnit> discovered =
          RemoteSystemdService.parseSystemdListUnitsOutput(listOutput);
      expect(discovered.length, 2);
      expect(discovered.first.unitName, 'nginx');
      expect(discovered.last.unitName, 'docker');
    });

    test('正确解析系统概览分节输出与 /proc/meminfo 内存占用', () {
      const String overviewOutput = '''
===OS===
PRETTY_NAME="Debian GNU/Linux 12 (bookworm)"
===KERNEL===
6.1.0-28-amd64
===UPTIME===
1234567.89 2469135.78
===LOAD===
0.42 0.38 0.35 1/180 12345
===NPROC===
4
===MEMINFO===
MemTotal:        8192000 kB
MemFree:         1024000 kB
MemAvailable:    5120000 kB
SwapTotal:       2048000 kB
SwapFree:        1536000 kB
''';
      final SystemOverviewSnapshot info =
          RemoteSystemService.parseSystemOverviewOutput(overviewOutput);
      expect(info.osName, 'Debian GNU/Linux 12 (bookworm)');
      expect(info.kernelRelease, '6.1.0-28-amd64');
      expect(info.uptimeSeconds, 1234567);
      expect(info.loadAvg1, closeTo(0.42, 0.001));
      expect(info.loadAvg5, closeTo(0.38, 0.001));
      expect(info.loadAvg15, closeTo(0.35, 0.001));
      expect(info.cpuCores, 4);
      expect(info.memTotalBytes, 8192000 * 1024);
      expect(info.memUsedBytes, 3072000 * 1024);
      expect(info.hasSwap, isTrue);
      expect(info.swapUsedBytes, 512000 * 1024);
    });

    test('正确解析 df -P -k 与 du 目录占用并区分虚拟挂载', () {
      const String dfOutput = '''
Filesystem     1024-blocks      Used Available Capacity Mounted on
tmpfs              1017604      1236   1016368       1% /run
/dev/sdb1        104857600  94371840  10485760      90% /mnt/data backup
/dev/vda1         41152812  18432000  20623664      48% /
''';
      final List<DiskUsageInfo> disks = RemoteSystemService.parseDfOutput(
        dfOutput,
      );
      expect(disks.length, 3);
      expect(disks[0].mountPoint, '/');
      expect(disks[0].isVirtual, isFalse);
      expect(disks[1].mountPoint, '/mnt/data backup');
      expect(disks[1].usePercent, 90);
      expect(disks[2].mountPoint, '/run');
      expect(disks[2].isVirtual, isTrue);

      const String duOutput = '''
12000000	/
8500000	/var
2400000	/usr
100000	/etc
''';
      final List<DirectoryUsageEntry> dirs = RemoteSystemService.parseDuOutput(
        duOutput,
        rootPath: '/',
      );
      expect(dirs.length, 3);
      expect(dirs.first.path, '/var');
      expect(dirs.first.sizeBytes, 8500000 * 1024);
    });

    test('兼容解析 ss -H -tulpn 与 netstat -tulpn 监听端口', () {
      const String ssOutput = '''
udp   UNCONN 0      0            127.0.0.53%lo:53           0.0.0.0:*    users:(("systemd-resolve",pid=612,fd=14))
tcp   LISTEN 0      4096         0.0.0.0:443                0.0.0.0:*    users:(("caddy",pid=1142,fd=7))
tcp   LISTEN 0      511          127.0.0.1:9091             0.0.0.0:*    users:(("authelia",pid=2031,fd=9))
tcp   LISTEN 0      4096         [::]:22                    [::]:*       users:(("sshd",pid=891,fd=4))
''';
      final List<ListeningPortInfo> ssPorts =
          RemoteSystemService.parseListeningPortsOutput(ssOutput);
      expect(ssPorts.length, 4);
      expect(ssPorts[0].port, 22);
      expect(ssPorts[0].protocol, 'tcp6');
      expect(ssPorts[0].isPublicExposed, isTrue);
      expect(ssPorts[0].processName, 'sshd');
      expect(ssPorts[0].pid, 891);
      expect(ssPorts[1].port, 53);
      expect(ssPorts[1].localAddress, '127.0.0.53');
      expect(ssPorts[1].isLoopbackOnly, isTrue);
      expect(ssPorts[2].port, 443);
      expect(ssPorts[2].isPublicExposed, isTrue);
      expect(ssPorts[3].port, 9091);
      expect(ssPorts[3].isLoopbackOnly, isTrue);

      const String netstatOutput = '''
Active Internet connections (only servers)
Proto Recv-Q Send-Q Local Address           Foreign Address         State       PID/Program name
tcp        0      0 0.0.0.0:80              0.0.0.0:*               LISTEN      512/nginx:
tcp6       0      0 :::443                  :::*                    LISTEN      512/nginx:
''';
      final List<ListeningPortInfo> nsPorts =
          RemoteSystemService.parseListeningPortsOutput(netstatOutput);
      expect(nsPorts.length, 2);
      expect(nsPorts[0].port, 80);
      expect(nsPorts[0].processName, 'nginx');
      expect(nsPorts[0].pid, 512);
      expect(nsPorts[1].port, 443);
      expect(nsPorts[1].protocol, 'tcp6');
    });

    test('正确解析 ps 进程输出与命令行短名', () {
      const String psOutput = '''
    1 root      0.0  0.1  12340 /sbin/init splash
  891 root      1.2  0.5  40960 /usr/sbin/sshd -D
 2031 authelia 15.6  4.2 262144 /usr/bin/authelia --config /etc/authelia/config.yml
   42 root      0.0  0.0      0 [kworker/u8:1]
''';
      final List<ProcessInfo> procs = RemoteSystemService.parsePsOutput(
        psOutput,
      );
      expect(procs.length, 4);
      expect(procs[1].pid, 891);
      expect(procs[1].command, 'sshd');
      expect(procs[2].cpuPercent, closeTo(15.6, 0.01));
      expect(procs[2].rssBytes, 262144 * 1024);
      expect(
        procs[2].args,
        '/usr/bin/authelia --config /etc/authelia/config.yml',
      );
      expect(procs[3].command, '[kworker/u8:1]');
    });

    test('兼容解析 Systemd Timers 的 JSON 与纯文本表格输出', () {
      final DateTime fixedNow = DateTime.utc(2026, 12, 8, 10, 0, 0);
      final int nextUsec = fixedNow
          .add(const Duration(hours: 2, minutes: 30))
          .microsecondsSinceEpoch;
      final int lastUsec = fixedNow
          .subtract(const Duration(hours: 5, minutes: 15))
          .microsecondsSinceEpoch;

      final String jsonOutput = '''
[
  {
    "next": $nextUsec,
    "left": null,
    "last": $lastUsec,
    "passed": null,
    "unit": "certbot.timer",
    "activates": "certbot.service"
  },
  {
    "next": null,
    "left": null,
    "last": null,
    "passed": null,
    "unit": "idle-backup.timer",
    "activates": "idle-backup.service"
  }
]
''';

      final List<SystemdTimerInfo> fromJson =
          RemoteSchedulesService.parseSystemdTimersOutput(
            jsonOutput,
            nowOverride: fixedNow,
          );
      expect(fromJson.length, 2);
      expect(fromJson[0].shortName, 'certbot');
      expect(fromJson[0].activates, 'certbot.service');
      expect(fromJson[0].isScheduled, isTrue);
      expect(fromJson[0].leftText, '2h 30m left');
      expect(fromJson[0].passedText, '5h 15m ago');
      expect(fromJson[1].shortName, 'idle-backup');
      expect(fromJson[1].isScheduled, isFalse);

      const String textOutput = '''
Tue 2026-12-08 12:00:00 UTC  2h 0min left  Tue 2026-12-08 00:00:00 UTC  10h ago  apt-daily.timer  apt-daily.service
-  -  -  -  disabled-job.timer  disabled-job.service
''';
      final List<SystemdTimerInfo> fromText =
          RemoteSchedulesService.parseSystemdTimersOutput(textOutput);
      expect(fromText.length, 2);
      expect(fromText[0].unit, 'apt-daily.timer');
      expect(fromText[0].activatesShortName, 'apt-daily');
      expect(fromText[0].isScheduled, isTrue);
      expect(fromText[0].leftText, '2h 0min left');
      expect(fromText[1].unit, 'disabled-job.timer');
      expect(fromText[1].isScheduled, isFalse);
    });

    test('正确解析用户级与系统级 Crontab 分节（含 @ 宏与环境变量过滤）', () {
      const String cronOutput = '''
===CRON_SECTION:ubuntu|0===
# m h dom mon dow command
SHELL=/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/sbin:/bin:/usr/sbin:/usr/bin
0 3 * * * /home/ubuntu/backup.sh --quiet
@reboot /usr/local/bin/start-agent

===CRON_SECTION:/etc/crontab|1===
17 * * * * root cd / && run-parts --report /etc/cron.hourly
@daily www-data /usr/bin/php /var/www/artisan schedule:run
''';
      final List<CronJobEntry> jobs =
          RemoteSchedulesService.parseCrontabSectionsOutput(cronOutput);
      expect(jobs.length, 4);

      expect(jobs[0].source, 'ubuntu');
      expect(jobs[0].schedule, '0 3 * * *');
      expect(jobs[0].user, isEmpty);
      expect(jobs[0].command, '/home/ubuntu/backup.sh --quiet');

      expect(jobs[1].schedule, '@reboot');
      expect(jobs[1].command, '/usr/local/bin/start-agent');

      expect(jobs[2].source, '/etc/crontab');
      expect(jobs[2].schedule, '17 * * * *');
      expect(jobs[2].user, 'root');
      expect(jobs[2].command, 'cd / && run-parts --report /etc/cron.hourly');

      expect(jobs[3].schedule, '@daily');
      expect(jobs[3].user, 'www-data');
      expect(jobs[3].command, '/usr/bin/php /var/www/artisan schedule:run');
    });
  });
}
