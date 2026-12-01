import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_riverpod/legacy.dart";
import "package:go_router/go_router.dart";
import "package:logger/logger.dart";
import "package:meal_muse/src/core/constants/constants.dart";
import "package:meal_muse/src/core/constants/spacing.dart";
import "package:meal_muse/src/features/schedule/data/get_schedule_repository.dart";
import "package:meal_muse/src/features/schedule/presentation/widgets/date_container_widget.dart";
import "package:meal_muse/src/core/shared/widgets/meal_card_widget.dart";
import 'package:meal_muse/src/core/shared/widgets/container_widget.dart';
import 'package:intl/intl.dart';
import "package:meal_muse/src/features/schedule/presentation/widgets/empty_schedule_view_widget.dart";

final logger = Logger();
final weekdayProvider = StateProvider<String>((ref) {
  DateTime today = DateTime.now();
  String fullName = DateFormat("EEEE").format(today).toLowerCase();
  return fullName;
});

class ScheduleScreen extends ConsumerStatefulWidget {
  const ScheduleScreen({super.key});

  @override
  ConsumerState<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends ConsumerState<ScheduleScreen> {
  final ScrollController _dayScrollController = ScrollController();

  static const List<String> _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const List<String> _weekdayNames = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scrollToSelectedDay(ref.read(weekdayProvider), animate: false);
    });
  }

  @override
  void dispose() {
    _dayScrollController.dispose();
    super.dispose();
  }

  List<DateTime> _currentWeekDates(DateTime today) {
    final daysSinceSunday = today.weekday % 7;
    return List.generate(
      7,
      (index) => DateTime(
        today.year,
        today.month,
        today.day - daysSinceSunday + index,
      ),
    );
  }

  void _scrollToSelectedDay(String selectedDay, {bool animate = true}) {
    if (!_dayScrollController.hasClients) return;

    final weekDates = _currentWeekDates(DateTime.now());
    final selectedIndex = weekDates.indexWhere(
      (date) =>
          DateFormat("EEEE").format(date).toLowerCase() ==
          selectedDay.toLowerCase(),
    );
    if (selectedIndex == -1) return;

    final position = _dayScrollController.position;
    final viewportWidth = position.viewportDimension;
    final itemCenter = (selectedIndex + 0.5) * DatePickerWidget.itemExtent;
    final targetOffset = (itemCenter - (viewportWidth / 2)).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );

    if ((position.pixels - targetOffset).abs() < 1.0) return;

    if (animate) {
      _dayScrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    } else {
      _dayScrollController.jumpTo(targetOffset);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedWeekDay = ref.watch(weekdayProvider);
    final recipeScheduleState = ref.watch(getScheduleProvider(selectedWeekDay));
    final theme = Theme.of(context);

    ref.listen<String>(weekdayProvider, (previous, next) {
      if (previous != next) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _scrollToSelectedDay(next, animate: true);
        });
      }
    });

    final DateTime today = DateTime.now();
    final String currentMonth = _monthNames[today.month - 1];
    final String currentDay = DateFormat("EEE").format(today);
    final List<DateTime> weekDates = _currentWeekDates(today);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          return await ref.refresh(getScheduleProvider(selectedWeekDay).future);
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 180.0,
              elevation: 0,
              title: Text("Meal Schedule", style: theme.textTheme.titleLarge),
              centerTitle: true,
              flexibleSpace: FlexibleSpaceBar(
                background: Padding(
                  padding: const EdgeInsets.only(
                    top: kToolbarHeight + 20,
                    left: 10,
                    right: 10,
                    //bottom: 20,
                  ),
                  child: Column(
                    crossAxisAlignment: .start,
                    children: [
                      SizedBox(
                        height: 100,
                        child: ListView.builder(
                          //TODO: Ensure the tiles run from monday to sunday and change with dates but the schedule remains unless changed.
                          controller: _dayScrollController,
                          scrollDirection: Axis.horizontal,
                          itemExtent: DatePickerWidget.itemExtent,
                          itemCount: weekDates.length,
                          // Inside your ScheduleScreen ListView.builder
                          itemBuilder: (context, index) {
                            final DateTime targetDate = weekDates[index];

                            final String shortDayName =
                                _weekdayNames[targetDate.weekday - 1];
                            final String fullDayName = DateFormat(
                              "EEEE",
                            ).format(targetDate).toLowerCase();

                            return DatePickerWidget(
                              day: shortDayName,
                              date: targetDate.day,
                              isActive: selectedWeekDay == fullDayName,
                              onFocusChange: (hasFocus) {
                                if (hasFocus) {
                                  _scrollToSelectedDay(
                                    fullDayName,
                                    animate: true,
                                  );
                                }
                              },
                              onTap: () {
                                if (selectedWeekDay == fullDayName) {
                                  _scrollToSelectedDay(
                                    fullDayName,
                                    animate: true,
                                  );
                                } else {
                                  // Update the state with the full lowercase day name for the API
                                  ref.read(weekdayProvider.notifier).state =
                                      fullDayName;
                                }

                                logger.i("Date tapped: $fullDayName");
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ), // End of the appBar
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(left: 10.0, right: 10),
                child: Row(
                  mainAxisAlignment: .spaceBetween,
                  children: [
                    Text(
                      "$currentDay, $currentMonth ${today.day}",
                      style: theme.textTheme.headlineMedium,
                    ),
                    ContainerWidget.extended(
                      label:
                          "${recipeScheduleState.value?.length ?? 0} Meals Planned",
                      backgroundColor: theme.colorScheme.primary.withValues(
                        alpha: 0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            recipeScheduleState.when(
              loading: () => const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, stack) {
                logger.e(
                  "Error fetching schedule",
                  error: error,
                  stackTrace: stack,
                );
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32.0),
                      child: Column(
                        mainAxisAlignment: .center,
                        mainAxisSize: .min,
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 44,
                            color: theme.colorScheme.error,
                          ),
                          const Spacing.vertical(12),
                          Text(
                            "Error fetching schedule.",
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
              data: (scheduleData) {
                if (scheduleData.isEmpty) {
                  return const SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyScheduleView(),
                  );
                }
                return SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 10.0),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate(
                      scheduleData.map((scheduleItem) {
                        final imagePath = scheduleItem.recipe.images.isNotEmpty
                            ? scheduleItem.recipe.images.first
                            : '';
                        final fullImageUrl = imagePath.isNotEmpty
                            ? "$imageBaseUrl$imagePath"
                            : "https://via.placeholder.com/400";
                        return Column(
                          children: [
                            const Spacing.vertical(10),
                            MealCardWidget(
                              id: scheduleItem.recipeId,
                              mealType: scheduleItem.mealType,
                              meal: scheduleItem.recipe.name,
                              prepTime: scheduleItem.recipe.totalTime,
                              composition: 0,
                              imageAddress: fullImageUrl,
                              onTap: () {
                                context.push(
                                  "/recipes/${scheduleItem.recipeId}",
                                );
                              },
                            ),
                            const Spacing.vertical(20),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
