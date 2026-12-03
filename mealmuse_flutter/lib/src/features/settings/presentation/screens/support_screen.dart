import "package:material_ui/material_ui.dart";
import "package:meal_muse/src/core/constants/spacing.dart";
import "package:meal_muse/src/core/shared/widgets/button_widget.dart";

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Text("Support", style: Theme.of(context).textTheme.titleLarge),
      ),
      body: Padding(
        padding: const EdgeInsets.all(15.0),
        child: Column(
          mainAxisAlignment: .start,
          crossAxisAlignment: .start,
          children: [
            //Coffee container
            Row(
              mainAxisAlignment: .center,
              crossAxisAlignment: .center,
              children: [
                Container(
                  padding: const EdgeInsets.all(12.0),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurfaceVariant.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.coffee_rounded,
                    size: 100,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
            const Spacing.vertical(20),
            Row(
              mainAxisAlignment: .center,
              crossAxisAlignment: .center,
              children: [
                Text("Enjoying Meal Muse?", style: theme.textTheme.titleLarge),
              ],
            ),
            const Spacing.vertical(10),
            Column(
              mainAxisAlignment: .start,
              crossAxisAlignment: .start,
              children: [
                Text(
                  "Meal Muse is free and ad-free. If it has earned a spot on your home screen, a small tip keeps it growing — new features, fixes and faster updates. Every tip genuinely helps. Thank you! ❤️",
                  style: theme.textTheme.bodyLarge!.copyWith(
                    fontSize: 14,
                    // fontWeight: FontWeight.w600,
                    fontFamily: "Sans-Serif",
                  ),
                  textAlign: .justify,
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                  softWrap: true,
                ),
                const Spacing.vertical(15),
                CustomButton.primary(
                  text: "Buy me a coffee",
                  icon: Icons.coffee_rounded,
                  onPressed: () {},
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
