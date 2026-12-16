import 'package:flutter/material.dart';

import '../../../../core/widgets/liquid_glass_chat/liquid_glass_composer.dart';
import '../providers/prompt_enhancer_provider.dart';

/// The **Improve** action of a composer's + menu, shared by Chat and Code:
/// rewrites what is typed, then waits for the user to keep it or undo it.
class ComposerImprove extends ChangeNotifier {
  ComposerImprove(this.input);

  final TextEditingController input;

  PromptEnhanceState _state = PromptEnhanceState.idle;
  String? _before;
  int _run = 0;
  bool _disposed = false;

  PromptEnhanceState get state => _state;
  bool get isRunning => _state == PromptEnhanceState.enhancing;

  /// Returns false when the rewrite failed. The typed text is left as it was.
  Future<bool> run(
    PromptEnhancerNotifier enhancer, {
    String? fallbackModelId,
  }) async {
    final original = input.text;
    if (isRunning || original.trim().isEmpty) return true;
    final run = ++_run;
    _before ??= original;
    _set(PromptEnhanceState.enhancing);
    try {
      final improved = await enhancer.enhancePrompt(
        original,
        fallbackModelId: fallbackModelId,
      );
      if (_disposed || run != _run) return true;
      _replaceText(improved);
      _set(PromptEnhanceState.reviewing);
      return true;
    } catch (_) {
      if (_disposed || run != _run) return true;
      _set(PromptEnhanceState.idle);
      return false;
    }
  }

  void accept() {
    _before = null;
    _set(PromptEnhanceState.idle);
  }

  void reject() {
    final before = _before;
    if (before != null) _replaceText(before);
    accept();
  }

  /// Forgets any pending rewrite, for example once the message is sent.
  void reset() {
    _run++;
    accept();
  }

  void _replaceText(String text) {
    input.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _set(PromptEnhanceState state) {
    _state = state;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
