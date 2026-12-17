import "package:logger/logger.dart";
import "package:material_ui/material_ui.dart";
import "package:meal_muse/src/core/constants/spacing.dart";
import "package:meal_muse/src/features/app_update/domain/app_update_model.dart";
import "package:meal_muse/src/features/app_update/presentation/providers/app_update_provider.dart";
import "package:url_launcher/url_launcher.dart";

final _logger = Logger();

/// Presents [UpdatePromptBottomSheet] as a modal bottom sheet.
///
/// - When `isForced` is false (optional update), the sheet can be dismissed via
///   drag, scrim tap, back button, or the "Maybe Later" action.
/// - When `isForced` is true, dragging, scrim tap, and back navigation are blocked.
Future<void> showUpdatePromptBottomSheet(
  BuildContext context, {
  required AppUpdate appUpdate,
  required bool isForced,
  String currentVersion = '',
  VoidCallback? onUpdate,
  VoidCallback? onLater,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    isDismissible: !isForced,
    enableDrag: !isForced,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: isForced ? 0.65 : 0.45),
    builder: (sheetContext) {
      return PopScope(
        canPop: !isForced,
        child: UpdatePromptBottomSheet(
          appUpdate: appUpdate,
          isForced: isForced,
          currentVersion: currentVersion,
          onUpdate: onUpdate,
          onLater: isForced
              ? null
              : () {
                  Navigator.of(sheetContext).pop();
                  onLater?.call();
                },
        ),
      );
    },
  );
}

/// Reusable bottom-sheet content for both optional and forced app updates.
///
/// Consumes [AppUpdate] directly and matches Meal Muse's Saffron light & dark themes.
class UpdatePromptBottomSheet extends StatelessWidget {
  final AppUpdate appUpdate;
  final bool isForced;
  final String currentVersion;

  /// Optional custom handler for "Update Now".
  /// When omitted, tapping "Update Now" opens `appUpdate.storeUrl` externally if set.
  final VoidCallback? onUpdate;

  /// Handler for dismissing an optional update. Ignored when [isForced] is true.
  final VoidCallback? onLater;

  const UpdatePromptBottomSheet({
    super.key,
    required this.appUpdate,
    required this.isForced,
    this.currentVersion = '',
    this.onUpdate,
    this.onLater,
  });

  Future<void> _handleUpdatePressed() async {
    if (onUpdate != null) {
      onUpdate!();
      return;
    }

    final rawUrl = appUpdate.storeUrl?.trim() ?? '';
    if (rawUrl.isEmpty) {
      _logger.w("UpdatePromptBottomSheet: No store_url provided.");
      return;
    }

    final uri = Uri.tryParse(rawUrl);
    if (uri == null) {
      _logger.e("UpdatePromptBottomSheet: Invalid store_url '$rawUrl'.");
      return;
    }

    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        _logger.e("UpdatePromptBottomSheet: Could not launch $rawUrl");
      }
    } catch (e, stackTrace) {
      _logger.e(
        "UpdatePromptBottomSheet: Failed launching $rawUrl",
        error: e,
        stackTrace: stackTrace,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final releaseNotes = appUpdate.parsedReleaseNotes;
    final normalizedCurrent =
        normalizeSemVer(currentVersion) ?? currentVersion.trim();
    final normalizedLatest = appUpdate.normalizedLatestVersion;

    final sheetBackground = isDark
        ? colorScheme.surfaceContainerLow
        : colorScheme.surface;
    final notesBackground = isDark
        ? colorScheme.surfaceContainerHigh
        : colorScheme.surfaceContainer;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: sheetBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(
            color: colorScheme.outlineVariant.withValues(
              alpha: isDark ? 0.55 : 0.9,
            ),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.12),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drag handle (only for dismissible optional updates)
              if (!isForced) ...[
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.3,
                      ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const Spacing.vertical(18),
              ] else
                const Spacing.vertical(10),

              // Header badge + status tag
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      isForced
                          ? Icons.system_security_update_warning_rounded
                          : Icons.system_update_rounded,
                      color: colorScheme.primary,
                      size: 28,
                    ),
                  ),
                  const Spacing.horizontal(14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.primary.withValues(
                              alpha: isForced ? 0.16 : 0.1,
                            ),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            isForced ? "REQUIRED UPDATE" : "NEW VERSION",
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: colorScheme.primary,
                            ),
                          ),
                        ),
                        const Spacing.vertical(4),
                        Text(
                          isForced ? "Update Required" : "Update Available",
                          style: theme.textTheme.titleLarge,
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const Spacing.vertical(14),

              // Version transition pill (e.g. v1.0.2 -> v1.1.0, or v1.1.0 if current is empty)
              if (normalizedLatest.isNotEmpty) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: notesBackground,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: colorScheme.outlineVariant.withValues(
                          alpha: 0.5,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (normalizedCurrent.isNotEmpty) ...[
                          Text(
                            "v$normalizedCurrent",
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              size: 14,
                              color: colorScheme.primary,
                            ),
                          ),
                        ],
                        Text(
                          "v$normalizedLatest",
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacing.vertical(14),
              ],

              // Prompt message from API (or fallback)
              Text(
                appUpdate.effectiveMessage(isForced: isForced),
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontSize: 15,
                  height: 1.45,
                  color: colorScheme.onSurface.withValues(alpha: 0.9),
                ),
              ),

              // Release notes preview (only shown when configured in backend)
              if (releaseNotes.isNotEmpty) ...[
                const Spacing.vertical(16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: notesBackground,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 16,
                            color: colorScheme.primary,
                          ),
                          const Spacing.horizontal(6),
                          Text(
                            "What's New",
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                      const Spacing.vertical(10),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 160),
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (var i = 0; i < releaseNotes.length; i++) ...[
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (releaseNotes.length > 1)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          top: 7,
                                          right: 10,
                                        ),
                                        child: Container(
                                          width: 6,
                                          height: 6,
                                          decoration: BoxDecoration(
                                            color: colorScheme.primary,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ),
                                    Expanded(
                                      child: Text(
                                        releaseNotes[i],
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                              fontSize: 13.5,
                                              height: 1.45,
                                              color: colorScheme.onSurface
                                                  .withValues(alpha: 0.85),
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (i < releaseNotes.length - 1)
                                  const Spacing.vertical(6),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const Spacing.vertical(22),

              // Primary CTA — always visible in both optional & forced states
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _handleUpdatePressed,
                  icon: const Icon(
                    Icons.download_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                  label: Text(
                    "Update Now",
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colorScheme.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                ),
              ),

              // Secondary CTA (optional) or reassurance copy (forced)
              if (!isForced) ...[
                const Spacing.vertical(8),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: TextButton(
                    onPressed: onLater,
                    style: TextButton.styleFrom(
                      foregroundColor: colorScheme.onSurfaceVariant,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                      ),
                    ),
                    child: Text(
                      "Maybe Later",
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ] else ...[
                const Spacing.vertical(12),
                Text(
                  "Your saved recipes and meal schedules will stay safe.",
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(fontSize: 12.5),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Non-dismissible maintenance bottom sheet displayed when the backend sets
/// `maintenance_mode: true` in `GET /api/app-config`.
class MaintenanceBottomSheet extends StatelessWidget {
  final AppUpdate appUpdate;
  final VoidCallback onRetry;

  const MaintenanceBottomSheet({
    super.key,
    required this.appUpdate,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final sheetBackground = isDark
        ? colorScheme.surfaceContainerLow
        : colorScheme.surface;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: sheetBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(
            color: colorScheme.outlineVariant.withValues(
              alpha: isDark ? 0.55 : 0.9,
            ),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.12),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.construction_rounded,
                      color: colorScheme.primary,
                      size: 28,
                    ),
                  ),
                  const Spacing.horizontal(14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            "MAINTENANCE",
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: colorScheme.primary,
                            ),
                          ),
                        ),
                        const Spacing.vertical(4),
                        Text(
                          "We'll Be Right Back",
                          style: theme.textTheme.titleLarge,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Spacing.vertical(14),
              Text(
                appUpdate.effectiveMaintenanceMessage,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontSize: 15,
                  height: 1.45,
                  color: colorScheme.onSurface.withValues(alpha: 0.9),
                ),
              ),
              const Spacing.vertical(22),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(
                    Icons.refresh_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                  label: Text(
                    "Try Again",
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colorScheme.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
