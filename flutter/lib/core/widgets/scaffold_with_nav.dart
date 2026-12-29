import 'package:fintrack/features/expenses/presentation/add_expense_sheet.dart';
import 'package:fintrack/features/income/presentation/add_income_sheet.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class ScaffoldWithNav extends StatelessWidget {
  const ScaffoldWithNav({
    required this.navigationShell,
    super.key,
  });

  final StatefulNavigationShell navigationShell;

  static const _tabs = [
    _NavTab(label: 'Home', icon: Icons.home_outlined, activeIcon: Icons.home),
    _NavTab(
      label: 'Transactions',
      icon: Icons.swap_vert_outlined,
      activeIcon: Icons.swap_vert,
    ),
    // Recurring used to sit here. It is a record of money out, so it moved into
    // Transactions; the destination this app was missing was the forward-looking
    // one — where the month is headed and what you can change about it.
    _NavTab(
      label: 'Plan',
      icon: Icons.flag_outlined,
      activeIcon: Icons.flag,
    ),
    _NavTab(label: 'More', icon: Icons.menu_outlined, activeIcon: Icons.menu),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddSheet(context),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
        icon: const Icon(Icons.add),
        label: const Text('Add'),
        elevation: 2,
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        destinations: [
          for (final tab in _tabs)
            NavigationDestination(
              icon: Icon(tab.icon),
              selectedIcon: Icon(tab.activeIcon),
              label: tab.label,
            ),
        ],
      ),
    );
  }

  /// Asks which direction first, rather than assuming an expense.
  ///
  /// Recording income used to mean navigating to its own tab and finding a
  /// separate button, so the two halves of the book were reachable in very
  /// different numbers of taps.
  Future<void> _showAddSheet(BuildContext context) async {
    final direction = await showModalBottomSheet<_AddDirection>(
      context: context,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: CircleAvatar(
                backgroundColor: Theme.of(context)
                    .colorScheme
                    .error
                    .withValues(alpha: 0.12),
                child: Icon(
                  Icons.north_east,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
              title: const Text('Money out'),
              subtitle: const Text('An expense from a bucket'),
              onTap: () => Navigator.of(context).pop(_AddDirection.out),
            ),
            ListTile(
              leading: CircleAvatar(
                backgroundColor: Theme.of(context)
                    .colorScheme
                    .primary
                    .withValues(alpha: 0.12),
                child: Icon(
                  Icons.south_west,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              title: const Text('Money in'),
              subtitle: const Text('A paycheque or other income'),
              onTap: () => Navigator.of(context).pop(_AddDirection.moneyIn),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (direction == null || !context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => direction == _AddDirection.out
          ? const AddExpenseSheet()
          : const AddIncomeSheet(),
    );
  }
}

enum _AddDirection { moneyIn, out }

class _NavTab {
  const _NavTab({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
}
