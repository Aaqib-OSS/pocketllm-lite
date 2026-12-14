import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/design_system/pocket_design_system.dart';
import '../../../../design_system/design_system.dart';
import '../../domain/models/tool_call_record.dart';

/// An email or text message the model wrote: editable until the user hands it
/// off, then a record of what really happened. Nothing is sent from here
/// without a tap, and drafts are only ever opened, never sent.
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

  static const _tools = {'draft_email', 'draft_sms', 'send_sms'};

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

  late final _to = TextEditingController(text: _arg(_toKey));
  late final _subject = TextEditingController(text: _arg('subject'));
  late final _body = TextEditingController(text: _arg('body'));
  bool _copied = false;

  bool get _isEmail => widget.record.toolName == 'draft_email';
  String get _toKey => _isEmail ? 'recipient' : 'number';
  String _arg(String key) => widget.record.arguments[key]?.toString() ?? '';

  bool get _editable =>
      widget.onConfirmStep != null &&
      widget.record.status == ToolCallStatus.awaitingConfirmation;

  bool get _valid {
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
    super.dispose();
  }

  String get _appName =>
      widget.record.appName ?? (_isEmail ? 'email app' : 'Messages');

  String get _actionLabel =>
      widget.record.toolName == 'send_sms' ? 'Send SMS' : 'Open in $_appName';

  /// Null while there is nothing truthful to report yet.
  String? get _outcome {
    switch (widget.record.status) {
      case ToolCallStatus.success:
        if (widget.record.toolName != 'send_sms') {
          return 'Opened in $_appName · not sent';
        }
        return _reportsSent ? 'Sent' : 'Not sent';
      case ToolCallStatus.failed:
        return 'Not sent';
      default:
        return null;
    }
  }

  bool get _reportsSent {
    try {
      final result = jsonDecode(widget.record.rawOutput ?? '');
      return result is Map && result['sent'] == true;
    } on FormatException {
      return false;
    }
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
        _toKey: _to.text.trim(),
        if (_isEmail) 'subject': _subject.text,
        'body': _body.text,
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
                        _isEmail ? 'Email' : 'Message',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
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
                    listenable: Listenable.merge([_to, _body]),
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
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _fields() => [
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

  List<Widget> _preview(ThemeData theme, TextStyle? muted) => [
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
