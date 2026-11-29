/// Kind of a line in the setup mini terminal.
enum SetupLogKind { info, command, stdout, stderr, success, error }

/// Run status of the setup process.
enum SetupRunStatus { idle, running, completed, failed, cancelled }

class SetupLogLine {
  final DateTime time;
  final SetupLogKind kind;
  final String text;

  const SetupLogLine(this.time, this.kind, this.text);

  String get timeLabel {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(time.hour)}:${two(time.minute)}:${two(time.second)}';
  }

  @override
  String toString() => '[$timeLabel] $text';
}
