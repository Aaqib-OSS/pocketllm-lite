import 'package:flutter/widgets.dart';

/// Builds again when the keyboard opens or closes, not on every frame of its
/// movement the way reading `MediaQuery.viewInsets` does.
class KeyboardOpenBuilder extends StatefulWidget {
  const KeyboardOpenBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, bool open) builder;

  @override
  State<KeyboardOpenBuilder> createState() => _KeyboardOpenBuilderState();
}

class _KeyboardOpenBuilderState extends State<KeyboardOpenBuilder>
    with WidgetsBindingObserver {
  bool _open = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _open = View.of(context).viewInsets.bottom > 0;
  }

  @override
  void didChangeMetrics() {
    final open = View.of(context).viewInsets.bottom > 0;
    if (open != _open) setState(() => _open = open);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _open);
}
