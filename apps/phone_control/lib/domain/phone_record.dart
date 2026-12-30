import 'phone_screen.dart';
import 'phone_step.dart';

enum PhoneTaskEnd { done, stopped, failed }

class PhoneTaskResult {
  const PhoneTaskResult(this.end, this.text);
  final PhoneTaskEnd end;
  final String text;
}

/// What one line of a task was: words of the model or the user, or something
/// that was done on the phone.
enum PhoneEntryKind {
  said,
  answered,
  asked,
  opened,
  tapped,
  held,
  typed,
  scrolled,
  back,
  home,
}

class PhoneEntry {
  /// Card numbers never get into the history.
  PhoneEntry(this.kind, [String text = '']) : text = hideCardNumbers(text);

  final PhoneEntryKind kind;
  final String text;
}

/// A task the user gave, with everything that was said and done.
class PhoneRecord {
  PhoneRecord({
    required this.at,
    required String task,
    this.entries = const [],
    this.steps = const [],
    this.ending,
    this.result,
  }) : task = hideCardNumbers(task);

  final DateTime at;
  final String task;
  final List<PhoneEntry> entries;

  /// How the task begins every time, to do it again without a model.
  final List<PhoneStep> steps;

  /// Names the screen it ended on, when [steps] are all it took to get there.
  final String? ending;

  /// Null while it runs, or when the app was closed in the middle of it.
  final PhoneTaskResult? result;

  PhoneRecord copyWith({
    List<PhoneEntry>? entries,
    List<PhoneStep>? steps,
    String? ending,
    PhoneTaskResult? result,
  }) =>
      PhoneRecord(
        at: at,
        task: task,
        entries: entries ?? this.entries,
        steps: steps ?? this.steps,
        ending: ending ?? this.ending,
        result: result ?? this.result,
      );

  Map<String, Object?> toJson() => {
        'at': at.millisecondsSinceEpoch,
        'task': task,
        'entries': [
          for (final entry in entries) [entry.kind.name, entry.text],
        ],
        if (steps.isNotEmpty) 'steps': steps,
        if (ending != null) 'ending': ending,
        if (result case final result?)
          'result': [result.end.name, hideCardNumbers(result.text)],
      };

  factory PhoneRecord.fromJson(Map<String, Object?> json) => PhoneRecord(
        at: DateTime.fromMillisecondsSinceEpoch(json['at']! as int),
        task: json['task']! as String,
        entries: [
          for (final entry in (json['entries']! as List).cast<List<Object?>>())
            PhoneEntry(
              PhoneEntryKind.values.byName(entry[0]! as String),
              entry[1]! as String,
            ),
        ],
        steps: [
          for (final step in json['steps'] as List? ?? const [])
            PhoneStep.fromJson(step as Map<String, Object?>),
        ],
        ending: json['ending'] as String?,
        result: switch (json['result']) {
          [final String end, final String text] =>
            PhoneTaskResult(PhoneTaskEnd.values.byName(end), text),
          _ => null,
        },
      );
}
