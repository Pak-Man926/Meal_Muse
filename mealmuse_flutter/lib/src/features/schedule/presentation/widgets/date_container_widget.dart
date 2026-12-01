import "package:material_ui/material_ui.dart";
import 'package:meal_muse/src/core/constants/spacing.dart';

class DatePickerWidget extends StatelessWidget {
  static const double horizontalPadding = 6.0;
  static const double tileWidth = 65.0;
  static const double itemExtent = tileWidth + (horizontalPadding * 2);

  final String day;
  final int date;
  final bool isActive; // Add this
  final VoidCallback? onTap;
  final ValueChanged<bool>? onFocusChange;
  //final bool isSelected; // Optional callback for tap events

  const DatePickerWidget({
    super.key,
    required this.day,
    required this.date,
    this.isActive = false, // Default to false
    this.onTap,
    this.onFocusChange,
    //this.isSelected = false, // Default to false
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: 10,
      ),
      child: Container(
        height: 120,
        width: tileWidth, // Slightly narrowed for better fit
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          // Toggle background color based on isActive
          color: isActive
              ? theme.colorScheme.primary
              : theme.colorScheme.surfaceContainerLow,
          border: isActive
              ? null
              : Border.all(color: theme.colorScheme.surfaceContainerLowest),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: theme.colorScheme.primary.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ]
              : [],
        ),
        child: InkWell(
          // Use InkWell instead of FilledButton for cleaner styling
          onTap: onTap,
          onFocusChange: onFocusChange,
          borderRadius: BorderRadius.circular(15),
          canRequestFocus: true,
          child: Column(
            mainAxisAlignment: .center,
            children: [
              Text(
                day,
                style: theme.textTheme.bodyLarge!.copyWith(
                  color: isActive ? Colors.white : Colors.grey,
                  fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              Spacing.vertical(10),
              Text(
                date.toString(),
                style: theme.textTheme.headlineMedium!.copyWith(
                  color: isActive ? Colors.white : Colors.black,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
