import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../design_system/design_system.dart';
import '../../domain/models/tool_call_record.dart';

/// Something the model prepared: an email, a text, an automation or a project.
/// Editable until the user accepts it, then a record of what really happened.
/// Nothing is sent or created from here without a tap, and drafts are only ever
/// opened, never sent.
class DraftCard extends StatefulWidget {
  const DraftCard({
    super.key,
    required this.record,
    required this.leading,
    this.onConfirmStep,
  });

  final ToolCallRecord record;

  /// The icon of the app that receives the draft.
  final Widget leading;

  final void Function(
    String callId,
    bool approved, {
    Map<String, dynamic>? editedArgs,
  })? onConfirmStep;

  static const _tools = {
    'draft_email',
    'draft_sms',
    'send_sms',
    'create_automation',
    'create_project',
  };

  /// A cancelled draft has no card: the trace already says it was cancelled.
  static bool handles(ToolCallRecord record) =>
      _tools.contains(record.toolName) &&
      record.status != ToolCallStatus.cancelled &&
      record.status != ToolCallStatus.blocked;

  @override
  State<DraftCard> createState() => _DraftCardState();
}

class _DraftCardState extends State<DraftCard>
    with AutomaticKeepAliveClientMixin {
  /// Edits live in this state, so keep it while the chat scrolls.
  @override
  bool get wantKeepAlive => _editable;

  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _number = RegExp(r'^\+?[0-9 ()\-]{3,20}$');

  late final _name = TextEditingController(text: _arg('name'));
  late final _url = TextEditingController(text: _withScheme(_arg('url')));
  late final _instruction = TextEditingController(text: _arg('instruction'));
  late final _notes = TextEditingController(text: _arg('notes'));
  late String _schedule = switch (_arg('schedule')) {
    'hourly' => 'hourly',
    'daily' => 'daily',
    _ => '6h',
  };
  late final _to = TextEditingController(text: _arg(_toKey));
  late final _subject = TextEditingController(text: _arg('subject'));
  late final _body = TextEditingController(text: _arg('body'));
  bool _copied = false;

  static String _withScheme(String url) =>
      url.isEmpty || url.contains('://') ? url : 'https://$url';

  bool get _isAutomation => widget.record.toolName == 'create_automation';
  bool get _isProject => widget.record.toolName == 'create_project';
  bool get _isSetup => _isAutomation || _isProject;
  bool get _watchesNotes => _arg('source') == 'notes';
  bool get _isEmail => widget.record.toolName == 'draft_email';
  String get _toKey => _isEmail ? 'recipient' : 'number';
  String _arg(String key) => widget.record.arguments[key]?.toString() ?? '';

  bool get _editable =>
      widget.onConfirmStep != null &&
      widget.record.status == ToolCallStatus.awaitingConfirmation;

  bool get _valid {
    if (_isProject) return _name.text.trim().isNotEmpty;
    if (_isAutomation) {
      final uri = Uri.tryParse(_url.text.trim());
      final urlOk = uri != null &&
          (uri.scheme == 'https' || uri.scheme == 'http') &&
          uri.host.contains('.');
      return _name.text.trim().isNotEmpty && (_watchesNotes || urlOk);
    }
    final to = _to.text.trim();
    final recipientOk = _isEmail
        ? _email.hasMatch(to)
        : _number.hasMatch(to) && RegExp(r'[0-9]').allMatches(to).length >= 3;
    return recipientOk && _body.text.trim().isNotEmpty;
  }

  @override
  void didUpdateWidget(DraftCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    updateKeepAlive();
  }

  @override
  void dispose() {
    _to.dispose();
    _subject.dispose();
    _body.dispose();
    _name.dispose();
    _url.dispose();
    _instruction.dispose();
    _notes.dispose();
    super.dispose();
  }

  String get _appName =>
      widget.record.appName ?? (_isEmail ? 'email app' : 'Messages');

  String get _title => _isAutomation
      ? 'Automation'
      : _isProject
          ? 'Project'
          : _isEmail
              ? 'Email'
              : 'Message';

  String get _actionLabel => _isSetup
      ? 'Create'
      : widget.record.toolName == 'send_sms'
          ? 'Send SMS'
          : 'Open in $_appName';

  static const _schedules = {
    'hourly': 'every hour',
    '6h': 'every 6 hours',
    'daily': 'daily',
  };

  /// Null while there is nothing truthful to report yet.
  String? get _outcome {
    switch (widget.record.status) {
      case ToolCallStatus.success:
        if (_isAutomation) return 'Created · checks ${_schedules[_schedule]}';
        if (_isProject) return 'Created';
        if (widget.record.toolName != 'send_sms') {
          return 'Opened in $_appName · not sent';
        }
        return _reportsSent ? 'Sent' : 'Not sent';
      case ToolCallStatus.failed:
        if (_isSetup) return widget.record.error ?? 'Not created';
        return 'Not sent';
      default:
        return null;
    }
  }

  Map<String, dynamic> get _result {
    try {
      final result = jsonDecode(widget.record.rawOutput ?? '');
      return result is Map ? Map<String, dynamic>.from(result) : const {};
    } on FormatException {
      return const {};
    }
  }

  bool get _reportsSent => _result['sent'] == true;

  /// Where the created thing lives, once it exists.
  String? get _route {
    if (widget.record.status != ToolCallStatus.success) return null;
    if (_isAutomation) return '/automations';
    final id = _result['id'];
    return _isProject && id != null ? '/projects/$id' : null;
  }

  Future<void> _copy() async {
    HapticFeedback.lightImpact();
    final text = _editable
        ? (to: _to.text, subject: _subject.text, body: _body.text)
        : (to: _arg(_toKey), subject: _arg('subject'), body: _arg('body'));
    await Clipboard.setData(ClipboardData(
      text: _isEmail
          ? 'To: ${text.to}\nSubject: ${text.subject}\n\n${text.body}'
          : text.body,
    ));
    if (mounted) setState(() => _copied = true);
  }

  void _confirm() {
    HapticFeedback.mediumImpact();
    widget.onConfirmStep!(
      widget.record.id,
      true,
      editedArgs: {
        ...widget.record.arguments,
        if (_isAutomation) ...{
          'name': _name.text.trim(),
          if (!_watchesNotes) 'url': _url.text.trim(),
          'instruction': _instruction.text.trim(),
          'schedule': _schedule,
        } else if (_isProject) ...{
          'name': _name.text.trim(),
          'notes': _notes.text.trim(),
        } else ...{
          _toKey: _to.text.trim(),
          if (_isEmail) 'subject': _subject.text,
          'body': _body.text,
        },
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final outcome = _outcome;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: GlassPanel(
          radius: 22,
          density: GlassDensity.regular,
          shadow: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    widget.leading,
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (!_isSetup)
                      AppIconButton(
                        icon: _copied
                            ? AppIcons.checkRounded
                            : AppIcons.copyRounded,
                        tooltip: _copied ? 'Copied' : 'Copy',
                        size: 18,
                        color: colors.onSurfaceVariant,
                        onPressed: _copy,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                if (_editable) ..._fields() else ..._preview(theme, muted),
                if (_editable) ...[
                  const SizedBox(height: 14),
                  ListenableBuilder(
                    listenable: Listenable.merge([_to, _body, _name, _url]),
                    builder: (context, _) => Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Opacity(
                          opacity: _valid ? 1 : 0.4,
                          child: PocketActionButton(
                            label: _actionLabel,
                            onPressed: _valid ? _confirm : null,
                          ),
                        ),
                        PocketActionButton(
                          label: 'Cancel',
                          variant: PocketButtonVariant.secondary,
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            widget.onConfirmStep!(widget.record.id, false);
                          },
                        ),
                      ],
                    ),
                  ),
                ] else if (outcome != null) ...[
                  const SizedBox(height: 10),
                  Text(outcome, style: muted),
                  if (_route != null) ...[
                    const SizedBox(height: 10),
                    PocketActionButton(
                      label: 'Open',
                      variant: PocketButtonVariant.secondary,
                      onPressed: () => context.push(_route!),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _fields() {
    if (_isProject) {
      return [
        PocketMinimalField(label: 'Name', controller: _name, maxLines: 1),
        const SizedBox(height: 10),
        PocketMinimalField(
          label: 'Notes',
          controller: _notes,
          minLines: 2,
          maxLines: 8,
        ),
      ];
    }
    if (_isAutomation) {
      return [
        PocketMinimalField(label: 'Name', controller: _name, maxLines: 1),
        if (!_watchesNotes) ...[
          const SizedBox(height: 10),
          PocketMinimalField(
            label: _arg('source') == 'feed' ? 'Feed' : 'Page',
            controller: _url,
            hintText: 'https://',
            keyboardType: TextInputType.url,
            maxLines: 1,
          ),
        ],
        const SizedBox(height: 10),
        PocketMinimalField(
          label: 'What to report',
          controller: _instruction,
          maxLines: 4,
        ),
        const SizedBox(height: 12),
        PocketGlassSegmentedControl<String>(
          selected: _schedule,
          onChanged: (value) => setState(() => _schedule = value),
          options: const [
            PocketSegmentOption(value: 'hourly', label: '1h'),
            PocketSegmentOption(value: '6h', label: '6h'),
            PocketSegmentOption(value: 'daily', label: 'Daily'),
          ],
        ),
      ];
    }
    return [
      PocketMinimalField(label: 'To', controller: _to, maxLines: 1),
      if (_isEmail) ...[
        const SizedBox(height: 10),
        PocketMinimalField(
          label: 'Subject',
          controller: _subject,
          maxLines: 2,
        ),
      ],
      const SizedBox(height: 10),
      PocketMinimalField(
        label: 'Message',
        controller: _body,
        minLines: 2,
        maxLines: 10,
      ),
    ];
  }

  List<Widget> _preview(ThemeData theme, TextStyle? muted) {
    if (_isSetup) {
      final detail = _isProject ? _arg('notes') : _arg('url');
      return [
        Text(_arg('name'), style: theme.textTheme.titleMedium),
        if (detail.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(detail, style: muted),
        ],
      ];
    }
    return [
      Text('To ${_arg(_toKey)}', style: muted),
      if (_isEmail && _arg('subject').isNotEmpty) ...[
        const SizedBox(height: 6),
        Text(
          _arg('subject'),
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
      const SizedBox(height: 6),
      SelectableText(_arg('body'), style: theme.textTheme.bodyMedium),
    ];
  }
}
