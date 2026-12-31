import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

import '../../design_system/design_system.dart';
import '../../l10n/app_localizations.dart';
import '../../services/network_policy_service.dart';

/// Pictures in a text someone else wrote. Loading one tells its host this
/// phone's address, so nothing loads until the user taps, and then only from
/// that host and only while this page is open.
class TapToLoadPictures extends StatefulWidget {
  const TapToLoadPictures({
    super.key,
    required this.purpose,
    required this.builder,
  });

  final ConnectionPurpose purpose;
  final Widget Function(MarkdownSizedImageBuilder pictures) builder;

  @override
  State<TapToLoadPictures> createState() => _TapToLoadPicturesState();
}

class _TapToLoadPicturesState extends State<TapToLoadPictures> {
  final _allowed = ValueNotifier<Set<String>>(const {});

  /// The first picture of each host; only that one carries the button.
  final _first = <String, Uri>{};

  @override
  void dispose() {
    _allowed.dispose();
    super.dispose();
  }

  void _allow(String host) {
    final result = NetworkPolicyService().evaluateConnection(
      uri: Uri.https(host),
      purpose: widget.purpose,
      trigger: 'page_pictures',
      infoSent: 'Picture addresses on this page',
    );
    if (result.allowed) {
      _allowed.value = {..._allowed.value, host};
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result.reason ?? '')));
    }
  }

  Widget _picture(MarkdownImageConfig config) {
    final uri = config.uri;
    if (uri.scheme != 'https' || uri.host.isEmpty) {
      return const SizedBox.shrink();
    }
    final host = uri.host;
    final isFirst = _first.putIfAbsent(host, () => uri) == uri;
    return ValueListenableBuilder(
      valueListenable: _allowed,
      builder: (context, allowed, _) {
        if (allowed.contains(host)) {
          return Image.network(
            '$uri',
            width: config.width,
            height: config.height,
            semanticLabel: config.alt,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          );
        }
        if (!isFirst) return const SizedBox.shrink();
        return Semantics(
          container: true,
          button: true,
          child: InkWell(
            borderRadius: AppRadii.fullAll,
            onTap: () => _allow(host),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: AppInfoChip(
                icon: AppIcons.image,
                label: AppLocalizations.of(context).picturesLoadFrom(host),
                maxWidth: 320,
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => widget.builder(_picture);
}
