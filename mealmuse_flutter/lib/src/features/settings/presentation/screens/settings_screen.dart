import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:logger/logger.dart";
import "package:meal_muse/src/core/constants/spacing.dart";
import "package:meal_muse/src/core/themes/providers/theme_provider.dart";
import "package:meal_muse/src/features/settings/presentation/provider/settings_provider.dart";
import "package:meal_muse/src/features/settings/presentation/widgets/item_checkbox_widget.dart";
import "package:meal_muse/src/features/settings/presentation/widgets/item_switch_widget.dart";
import "package:meal_muse/src/features/settings/presentation/widgets/sliding_switch_widget.dart";
import 'package:meal_muse/src/core/shared/widgets/button_widget.dart';
import "package:url_launcher/url_launcher.dart";

final class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeModeState = ref.watch(themeProvider);
    //final measurementState = ref.read(measurementProvider.notifier).state;
    final theme = Theme.of(context);
    final logger = Logger();

    final String privacyPolicyUrl = "https://www.mealmuseapp.online/privacy";

    Future<void> _launchUrl(String urlString) async {
      final Uri url = Uri.parse(urlString);
      final logger = Logger();

      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        logger.e("Could not launch $urlString");
        throw 'Could not launch $urlString';
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text("Settings", style: theme.textTheme.titleLarge),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(10.0),
          child: Column(
            crossAxisAlignment: .start,
            children: [
              //Text("Units of measurement", style: AppTextStyles.sectionHeader),
              Text("Units of measurement"),
              Spacing.vertical(10),
              Container(
                height: 45,
                width: double.infinity,
                padding: const EdgeInsets.all(4.0),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: theme.colorScheme.onSurface.withOpacity(0.1),
                  ),
                ),
                child: Consumer(
                  builder: (context, ref, child) {
                    final isMetric = ref.watch(measurementProvider);
                    return Row(
                      children: [
                        SlidingSwitchWidget(
                          label: "Metric (g,ml)",
                          isSelected: isMetric == true,
                          onTap: () =>
                              ref.read(measurementProvider.notifier).state =
                                  true,
                        ),
                        Spacing.vertical(10),
                        SlidingSwitchWidget(
                          label: "Imperial (oz, lb)",
                          isSelected: isMetric == false,
                          onTap: () =>
                              ref.read(measurementProvider.notifier).state =
                                  false,
                        ),
                      ],
                    );
                  },
                ),
              ),
              Spacing.vertical(20),
              Text(
                "Dietary Restrictions",
                style: theme.textTheme.headlineMedium,
              ),
              Spacing.vertical(10),
              Consumer(
                builder: (context, ref, child) {
                  final selectedRestrictions = ref.watch(dietaryProvider);

                  Widget buildDietTile(String title) {
                    return ItemCheckBoxWidget(
                      title: title,
                      value: selectedRestrictions.contains(title) == true,
                      onChanged: (value) {
                        ref
                            .read(dietaryProvider.notifier)
                            .toggleRestriction(title);
                      },
                    );
                  }

                  return Column(
                    children: [
                      buildDietTile("Vegetarian"),
                      Divider(thickness: 0.1),
                      buildDietTile("Vegan"),
                      Divider(thickness: 0.1),
                      buildDietTile("Gluten-Free"),
                      Divider(thickness: 0.1),
                      buildDietTile("Dairy-Free"),
                      Divider(thickness: 0.1),
                    ],
                  );
                },
              ),
              Spacing.vertical(20),
              Text("App Theme", style: theme.textTheme.headlineMedium),
              Spacing.vertical(10),
              Consumer(
                builder: (context, ref, child) {
                  return ItemSwitchWidget(
                    title: themeModeState == ThemeMode.dark
                        ? "Dark Mode"
                        : "Light Mode",
                    icon: Icon(
                      themeModeState == ThemeMode.dark
                          ? Icons.dark_mode_outlined
                          : Icons.light_mode_outlined,
                    ),
                    value: themeModeState == ThemeMode.dark,
                    onChanged: (value) =>
                        ref.read(themeProvider.notifier).changeTheme(value),
                  );
                },
              ),
              Spacing.vertical(20),
              Text("Notifications", style: theme.textTheme.headlineMedium),
              Spacing.vertical(10),
              Consumer(
                builder: (context, ref, child) {
                  final allowNotifications = ref.watch(notificationsProvider);
                  return ItemSwitchWidget(
                    title: "Push Notifications",
                    value: allowNotifications,
                    onChanged: (newvalue) {
                      // Placeholder for notification toggle logic
                      ref.read(notificationsProvider.notifier).state = newvalue;
                    },
                  );
                },
              ),
              Divider(thickness: 0.1),
              Consumer(
                builder: (context, ref, child) {
                  final allowRecommendations = ref.watch(
                    recipeRecommendationsProvider,
                  );
                  return ItemSwitchWidget(
                    title: "Recipe Recommendations",
                    value: allowRecommendations,
                    onChanged: (newvalue) {
                      // Placeholder for notification toggle logic
                      ref.read(recipeRecommendationsProvider.notifier).state =
                          newvalue;
                    },
                  );
                },
              ),
              Spacing.vertical(20),
              Text("Support", style: theme.textTheme.headlineMedium),
              Spacing.vertical(10),
              ListTile(
                leading: Icon(
                  Icons.help,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                title: Text(
                  "About the Developer & Help Center",
                  style: theme.textTheme.bodyLarge,
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                onTap: () => context.push("/contacts"),
              ),
              Divider(thickness: 0.1),
              ListTile(
                leading: Icon(
                  Icons.info,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                title: Text("About App", style: theme.textTheme.bodyLarge),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                onTap: () => context.push("/about"),
              ),
              Divider(thickness: 0.1),
              ListTile(
                leading: Icon(
                  Icons.policy_rounded,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                title: Text("Privacy Policy", style: theme.textTheme.bodyLarge),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                onTap: () {
                  _launchUrl(privacyPolicyUrl);
                },
              ),
              Divider(thickness: 0.1),
              ListTile(
                leading: Icon(
                  Icons.coffee_rounded,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                title: Text(
                  "Support the App",
                  style: theme.textTheme.bodyLarge,
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                onTap: () {
                  // Handle Support link tap
                  context.push("/support");
                },
              ),
              Spacing.vertical(40),
              CustomButton.primary(
                text: 'Save',
                onPressed: () {
                  final isMetric = ref.read(measurementProvider);
                  final dietList = ref.read(dietaryProvider);
                  final allowNotifications = ref.read(notificationsProvider);
                  final allowRecommendations = ref.read(
                    recipeRecommendationsProvider,
                  );

                  logger.i(
                    "Settings Saved: isMetric=$isMetric, dietaryRestrictions=$dietList, allowNotifications=$allowNotifications, allowRecommendations=$allowRecommendations",
                  );
                  context.pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
