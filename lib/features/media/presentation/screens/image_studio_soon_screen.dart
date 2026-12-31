import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/widgets/m3_empty_state.dart';
import '../../../../design_system/components/app_page.dart';
import '../../../../l10n/app_localizations.dart';

/// Stands in for Image Studio in a build that cannot make pictures.
class ImageStudioSoonScreen extends StatelessWidget {
  const ImageStudioSoonScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AppPage(
      title: 'Image Studio',
      body: CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: M3EmptyState(
              icon: LucideIcons.imagePlus,
              title: l10n.imageStudioSoonTitle,
              description: l10n.imageStudioSoonBody,
            ),
          ),
        ],
      ),
    );
  }
}
