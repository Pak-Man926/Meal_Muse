import 'package:material_ui/material_ui.dart';
import 'package:meal_muse/src/core/constants/spacing.dart';

class EmptySavedRecipesView extends StatelessWidget {
  const EmptySavedRecipesView(
    {
      super.key,
    }
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.bookmark_outline_rounded,
                size: 40,
                color: theme.colorScheme.primary,
              ),
            ),
            const Spacing.vertical(16),
            Text(
              "No saved recipes yet",
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineMedium?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
            const Spacing.vertical(8),
            Text(
              "Recipes you favorite will appear here for quick access.",
              textAlign: TextAlign.center,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}