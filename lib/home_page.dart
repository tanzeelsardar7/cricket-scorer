import 'package:flutter/material.dart';
import 'lists_pages.dart';
import 'setup_pages.dart';
import 'store.dart';
import 'teams_page.dart';
import 'ui.dart';

class _Item {
  final String label;
  final IconData icon;
  const _Item(this.label, this.icon);
}

const _items = [
  _Item('Start Match', Icons.sports_cricket),
  _Item('Resume Match', Icons.play_circle_outline),
  _Item('Tournaments', Icons.emoji_events_outlined),
  _Item('Add Team', Icons.group_add_outlined),
  _Item('Match History', Icons.history),
  _Item('Player Stats', Icons.bar_chart_rounded),
];

Widget _pageFor(String l) {
  switch (l) {
    case 'Start Match':
      return const StartMatchPage();
    case 'Resume Match':
      return const ResumePage();
    case 'Tournaments':
      return const TournamentsPage();
    case 'Add Team':
      return const TeamsPage();
    case 'Match History':
      return const HistoryPage();
    case 'Settings':
      return const SettingsPage();
    default:
      return const StatsPage();
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cricket Scorer', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: const [ThemeButton()],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Row(children: [
                  Icon(Icons.sports_cricket, color: cs.primary, size: 28),
                  const SizedBox(width: 12),
                  const Text('Cricket Scorer',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                ]),
              ),
              const Divider(),
              for (final m in _items)
                ListTile(
                  leading: Icon(m.icon),
                  title: Text(m.label),
                  onTap: () {
                    Navigator.pop(context);
                    go(context, _pageFor(m.label));
                  },
                ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: const Text('Settings'),
                onTap: () {
                  Navigator.pop(context);
                  go(context, _pageFor('Settings'));
                },
              ),
            ],
          ),
        ),
      ),
      body: LayoutBuilder(builder: (context, box) {
        final cols = box.maxWidth >= 900 ? 4 : (box.maxWidth >= 600 ? 3 : 2);
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                GridView.count(
                  crossAxisCount: cols,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  childAspectRatio: 1.15,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (final m in _items) _Tile(m, () => go(context, _pageFor(m.label))),
                  ],
                ),
                const SizedBox(height: 26),
                Text('In Progress Matches',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                ListenableBuilder(
                  listenable: Store.i,
                  builder: (context, _) {
                    final live = Store.i.matches.where((m) => !m.finished).toList().reversed.toList();
                    if (live.isEmpty) {
                      return Container(
                        padding: const EdgeInsets.symmetric(vertical: 30),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHighest.withOpacity(0.5),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(children: [
                          Icon(Icons.sports_cricket_outlined, size: 34, color: cs.outline),
                          const SizedBox(height: 8),
                          Text('No matches in progress', style: TextStyle(color: cs.outline)),
                        ]),
                      );
                    }
                    return Column(children: [
                      for (final m in live.take(5))
                        MatchCard(m: m, onTap: () => openMatch(context, m)),
                    ]);
                  },
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}

class _Tile extends StatelessWidget {
  final _Item item;
  final VoidCallback onTap;
  const _Tile(this.item, this.onTap);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: cs.primary.withOpacity(0.14), shape: BoxShape.circle),
              child: Icon(item.icon, color: cs.primary, size: 24),
            ),
            const SizedBox(height: 12),
            Text(item.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          ],
        ),
      ),
    );
  }
}
