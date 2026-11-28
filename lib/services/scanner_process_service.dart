import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import '../models/ipc_event.dart';
import 'cli_command_builder.dart';
import 'ipc_stream_parser.dart';

class ScannerProcessService {
  ScannerProcessService({
    String? projectRoot,
    this.pythonExecutable = 'python',
  }) : projectRoot = projectRoot ?? _resolveProjectRoot();

  static String _resolveProjectRoot() {
    final String currentPath = Directory.current.path;
    if (File(p.join(currentPath, 'scripts', 'scan_cli.py')).existsSync()) {
      return currentPath;
    }
    Directory candidate = File(Platform.resolvedExecutable).parent;
    for (int depth = 0; depth < 7; depth++) {
      if (File(p.join(candidate.path, 'scripts', 'scan_cli.py')).existsSync()) {
        return candidate.path;
      }
      final Directory parent = candidate.parent;
      if (parent.path == candidate.path) {
        break;
      }
      candidate = parent;
    }
    return currentPath;
  }

  final String projectRoot;
  final String pythonExecutable;

  Process? _activeProcess;
  StreamController<String>? _outputStreamController;

  bool get isRunning => _activeProcess != null;

  /// Execute a CLI command plan asynchronously with live output streaming.
  Stream<String> execute(
    CliCommandPlan plan, {
    void Function(IpcEvent)? onIpcEvent,
  }) {
    if (isRunning) {
      throw StateError('A scanner backend subprocess is already running.');
    }

    _outputStreamController = StreamController<String>.broadcast();
    final String fullScriptPath = p.join(projectRoot, plan.scriptRelativePath);

    final List<String> commandArgs = [fullScriptPath, ...plan.arguments];
    if (kDebugMode) {
      debugPrint('[Subprocess Launch] $pythonExecutable ${commandArgs.join(' ')}');
    }

    Process.start(
      pythonExecutable,
      commandArgs,
      workingDirectory: projectRoot,
      runInShell: true,
    ).then((Process process) {
      _activeProcess = process;

      // Handle standard output
      process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
        (String line) {
          final IpcEvent? event = IpcStreamParser.tryParseJsonLine(line);
          if (event != null && onIpcEvent != null) {
            onIpcEvent(event);
          }
          _outputStreamController?.add(line);
        },
        onError: (dynamic error) {
          _outputStreamController?.addError(error);
        },
      );

      // Handle standard error
      process.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
        (String line) {
          _outputStreamController?.add('[stderr] $line');
        },
        onError: (dynamic error) {
          _outputStreamController?.addError(error);
        },
      );

      // Handle process completion
      process.exitCode.then((int exitCode) {
        if (kDebugMode) {
          debugPrint('[Subprocess Exit] code: $exitCode');
        }
        _outputStreamController?.add('[exit] Process completed with code $exitCode');
        _activeProcess = null;
        _outputStreamController?.close();
      });
    }).catchError((dynamic error) {
      _outputStreamController?.addError(error);
      _activeProcess = null;
      _outputStreamController?.close();
    });

    return _outputStreamController!.stream;
  }

  /// Send a line to the subprocess standard input (e.g., confirming step).
  void sendStdinLine(String line) {
    if (_activeProcess != null) {
      if (kDebugMode) {
        debugPrint('[Subprocess stdin] sending: $line');
      }
      _activeProcess!.stdin.writeln(line);
      _activeProcess!.stdin.flush();
    }
  }

  /// Cancel or terminate the active process and send an immediate abort to the hardware scanner.
  Future<void> cancelActiveProcess({
    String? esclHost,
    int? esclPort,
  }) async {
    final int? processId = _activeProcess?.pid;
    if (processId != null) {
      if (kDebugMode) {
        debugPrint('[Subprocess Terminate] Force-killing PID $processId process tree');
      }
      if (Platform.isWindows) {
        try {
          Process.runSync('taskkill', <String>['/F', '/T', '/PID', '$processId']);
        } catch (killException) {
          debugPrint('[Subprocess Terminate] taskkill failed: $killException');
        }
      }
      try {
        _activeProcess?.kill(ProcessSignal.sigkill);
      } catch (killException) {
        debugPrint('[Subprocess Terminate] kill failed: $killException');
      }
      _activeProcess = null;
      _outputStreamController?.add('[aborted] Subprocess manually terminated.');
      _outputStreamController?.close();
    }

    // Immediately abort any active eSCL scan jobs on the wireless scanner hardware
    final String targetHost = esclHost ?? '192.168.1.150';
    final int targetPort = esclPort ?? 8080;
    await abortEsclScanJobs(host: targetHost, port: targetPort);
  }

  /// Query scanner status and send HTTP DELETE to any active or pending eSCL scan jobs.
  static Future<void> abortEsclScanJobs({
    String host = '192.168.1.150',
    int port = 8080,
  }) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(milliseconds: 1500);
    try {
      final Uri statusUri = Uri.parse('http://$host:$port/eSCL/ScannerStatus');
      final HttpClientRequest request = await client.getUrl(statusUri);
      final HttpClientResponse response = await request.close().timeout(
        const Duration(milliseconds: 1500),
      );
      if (response.statusCode == 200) {
        final String statusXml = await response.transform(utf8.decoder).join();
        final RegExp jobUriRegex = RegExp(r'<pwg:JobUri>(.*?)</pwg:JobUri>');
        final Iterable<Match> matches = jobUriRegex.allMatches(statusXml);
        for (final Match match in matches) {
          final String? jobPath = match.group(1);
          if (jobPath != null && jobPath.trim().isNotEmpty) {
            final String cleanPath = jobPath.trim();
            final Uri deleteUri = cleanPath.startsWith('http')
                ? Uri.parse(cleanPath)
                : Uri.parse('http://$host:$port$cleanPath');
            try {
              final HttpClientRequest deleteRequest = await client.deleteUrl(deleteUri);
              final HttpClientResponse deleteResponse = await deleteRequest.close().timeout(
                const Duration(milliseconds: 1500),
              );
              await deleteResponse.drain<void>();
              if (kDebugMode) {
                debugPrint('[Hardware Abort] Sent DELETE $deleteUri -> ${deleteResponse.statusCode}');
              }
            } catch (deleteError) {
              if (kDebugMode) {
                debugPrint('[Hardware Abort] Failed to DELETE $deleteUri: $deleteError');
              }
            }
          }
        }
      }
    } catch (queryError) {
      if (kDebugMode) {
        debugPrint('[Hardware Abort] Failed to query ScannerStatus: $queryError');
      }
    } finally {
      client.close(force: true);
    }
  }

  /// Run hardware diagnostics via scripts/diagnostics_cli.py --json.
  Future<Map<String, dynamic>> runDiagnostics({
    String ip = '192.168.1.150',
    int port = 8080,
    double timeout = 6.0,
  }) async {
    final String diagnosticsScript = p.join(projectRoot, 'scripts', 'diagnostics_cli.py');
    final List<String> args = [
      diagnosticsScript,
      '--ip',
      ip,
      '--port',
      '$port',
      '--timeout',
      '$timeout',
      '--json',
    ];

    try {
      final ProcessResult result = await Process.run(
        pythonExecutable,
        args,
        workingDirectory: projectRoot,
        runInShell: true,
      );

      if (result.exitCode == 0 && result.stdout is String) {
        final String output = (result.stdout as String).trim();
        final dynamic decoded = jsonDecode(output);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      }
      return <String, dynamic>{
        'success': false,
        'message': result.stderr.toString().isNotEmpty
            ? result.stderr.toString()
            : 'Diagnostics failed with code ${result.exitCode}',
      };
    } catch (exception) {
      return <String, dynamic>{
        'success': false,
        'message': exception.toString(),
      };
    }
  }
}
