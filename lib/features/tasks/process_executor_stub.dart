import 'task_runner.dart';

/// Web has no processes: deny honestly instead of pretending to run.
class ProcessSandboxExecutor extends DenyingExecutor {
  ProcessSandboxExecutor({
    String? workingDirectory,
    Duration? killGrace,
    int? maxOutputChars,
    Map<String, String> extraEnvironment = const {},
  });
}

class FileWorkspace implements TaskWorkspace {
  FileWorkspace(String root);
  @override
  Future<String?> readFile(String path) async => null;
  @override
  Future<bool> writeFile(String path, String content) async => false;
}
